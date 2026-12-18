import AppKit
import Combine
import SwiftUI

/// State for the small expression prompt that appears after choosing a slot
/// containing a bare `{calc}` placeholder.
final class CalculatorInputModel: ObservableObject {
    @Published var expression: String = ""
    var onSubmit: ((String) -> Void)?

    var trimmedExpression: String {
        expression.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var result: String? {
        guard !trimmedExpression.isEmpty else { return nil }
        return DynamicText.calculate(trimmedExpression)
    }

    func submit() {
        guard result != nil, !trimmedExpression.isEmpty else {
            NSSound.beep()
            return
        }
        onSubmit?(trimmedExpression)
    }
}

final class CalculatorPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Shows a floating expression field after the slot panel closes, then hands
/// the expression back so the slot's text can be rendered and pasted.
final class CalculatorPromptController {
    private var panel: CalculatorPanel?
    private var model: CalculatorInputModel?
    private var keyMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var onSubmit: ((String) -> Void)?
    private var onCancel: (() -> Void)?

    var isShowing: Bool { panel != nil }

    func show(
        center: NSPoint,
        onSubmit: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        close()
        self.onSubmit = onSubmit
        self.onCancel = onCancel

        let model = CalculatorInputModel()
        model.onSubmit = { [weak self] expression in
            self?.finish(expression)
        }
        self.model = model

        let hosting = NSHostingView(rootView: CalculatorPromptView(model: model))
        hosting.layoutSubtreeIfNeeded()
        let size = NSSize(width: 380, height: max(hosting.fittingSize.height, 112))

        let panel = CalculatorPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = hosting

        let visible = (NSScreen.screens.first { $0.frame.contains(center) }
            ?? NSScreen.main
            ?? NSScreen.screens.first)?.visibleFrame
        var origin = NSPoint(
            x: round(center.x - size.width / 2),
            y: round(center.y - size.height / 2)
        )
        if let visible {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: false)
        self.panel = panel

        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        focusTextField(attemptsRemaining: 3)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel else { return event }
            switch event.keyCode {
            case 53: // Esc
                self.cancel()
                return nil
            case 36, 76: // Return, Enter
                self.model?.submit()
                return nil
            default:
                return event
            }
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Clicking another app dismisses the prompt without reopening the
            // slot panel.
            self?.finishSilently()
        }
    }

    func close() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        panel?.orderOut(nil)
        panel = nil
        model = nil
        onSubmit = nil
        onCancel = nil
    }

    private func finish(_ expression: String) {
        let handler = onSubmit
        close()
        handler?(expression)
    }

    private func cancel() {
        let handler = onCancel
        close()
        handler?()
    }

    private func finishSilently() {
        close()
    }

    /// The SwiftUI text field may not be in the AppKit hierarchy on the first
    /// run-loop turn, so try a few times before giving up on programmatic
    /// focus. The field's own focus behavior still applies if this misses.
    private func focusTextField(attemptsRemaining: Int) {
        guard attemptsRemaining > 0, let panel else { return }
        if let field = Self.firstEditableTextField(in: panel.contentView) {
            panel.makeFirstResponder(field)
            if panel.firstResponder === field || panel.firstResponder is NSTextView { return }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.focusTextField(attemptsRemaining: attemptsRemaining - 1)
        }
    }

    private static func firstEditableTextField(in view: NSView?) -> NSTextField? {
        guard let view else { return nil }
        if let field = view as? NSTextField, field.isEditable { return field }
        for subview in view.subviews {
            if let found = firstEditableTextField(in: subview) { return found }
        }
        return nil
    }
}

private struct CalculatorPromptView: View {
    @ObservedObject var model: CalculatorInputModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "plus.forwardslash.minus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(L("计算器"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(L("Return 填入 · Esc 取消"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            TextField(L("输入算式，例如 (1200 + 300) * 0.8"), text: $model.expression)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 16, design: .monospaced))
                .onSubmit { model.submit() }

            HStack(spacing: 6) {
                if let result = model.result {
                    Text("= \(result)")
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .textSelection(.enabled)
                } else if model.trimmedExpression.isEmpty {
                    Text(L("支持 + - * / ^、括号和百分号 %"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    Text(L("表达式无效"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.red)
                }
                Spacer()
            }
        }
        .padding(14)
        .frame(width: 380, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}
