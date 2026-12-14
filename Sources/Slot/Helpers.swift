import AppKit
import SwiftUI

// MARK: - Icon rendering

struct SlotIconView: View {
    let icon: String
    let size: CGFloat
    let color: Color

    var body: some View {
        let trimmed = icon.trimmingCharacters(in: .whitespacesAndNewlines)
        Group {
            if trimmed.isEmpty {
                Image(systemName: "circle")
                    .font(.system(size: size * 0.8, weight: .semibold))
            } else if isEmoji(trimmed) {
                Text(trimmed)
                    .font(.system(size: size * 0.92))
            } else {
                Image(systemName: trimmed)
                    .font(.system(size: size * 0.86, weight: .semibold))
            }
        }
        .foregroundStyle(color)
        .frame(width: size * 1.3, height: size * 1.3)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    private func isEmoji(_ value: String) -> Bool {
        value.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value > 0x1F000 }
    }
}

// MARK: - Keycap

struct KeycapView: View {
    let text: String
    var fontSize: CGFloat = 14
    /// Pass a color when the keycap sits on a forced-dark background (e.g. onboarding).
    var tint: Color? = nil

    var body: some View {
        let foreground: Color = tint ?? .primary
        let fill: Color = tint != nil ? Color.white.opacity(0.10) : Color.primary.opacity(0.06)
        let stroke: Color = tint != nil ? Color.white.opacity(0.20) : Color.primary.opacity(0.16)
        Text(text)
            .font(.system(size: fontSize, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, text.count > 2 ? 10 : 8)
            .frame(minWidth: fontSize * 2.0, minHeight: fontSize * 2.0)
            .background(
                RoundedRectangle(cornerRadius: fontSize * 0.42, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: fontSize * 0.42, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}

struct ShortcutKeycaps: View {
    let shortcut: Shortcut
    var fontSize: CGFloat = 14
    var tint: Color? = nil

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(shortcut.parts.enumerated()), id: \.offset) { _, part in
                KeycapView(text: part, fontSize: fontSize, tint: tint)
            }
        }
    }
}

// MARK: - Toast

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.82))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
            .fixedSize()
    }
}

final class Toast {
    static let shared = Toast()

    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    func show(_ text: String, duration: TimeInterval = 1.6) {
        hideWorkItem?.cancel()
        let hosting = NSHostingView(rootView: ToastView(text: text))
        let fitting = hosting.fittingSize
        let size = NSSize(width: max(fitting.width + 8, 120), height: max(fitting.height + 8, 40))

        let panel = self.panel ?? {
            let p = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .floating
            p.ignoresMouseEvents = true
            p.hidesOnDeactivate = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            self.panel = p
            return p
        }()

        panel.contentView = hosting
        panel.setFrame(NSRect(origin: panel.frame.origin, size: size), display: false)

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first
        if let visible = screen?.visibleFrame {
            let x = round(visible.midX - size.width / 2)
            let y = round(visible.minY + 130)
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self, weak panel] in
            guard let self, let panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.orderOut(nil)
                self.panel = nil
            })
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }
}

// MARK: - App helpers

func appIconImage(forBundleID bundleID: String?) -> NSImage? {
    guard let bundleID, !bundleID.isEmpty else { return nil }
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
        return NSWorkspace.shared.icon(forFile: url.path)
    }
    return nil
}

extension Array {
    subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
