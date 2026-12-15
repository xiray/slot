import AppKit
import QuartzCore
import SwiftUI

final class PanelWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PanelController: NSObject {
    private let model: AppModel
    private let window: PanelWindow

    private(set) var isShown = false
    private var animationGeneration = 0
    private var previousApp: NSRunningApplication?

    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    init(model: AppModel) {
        self.model = model
        let window = PanelWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        self.window = window
        super.init()

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.isFloatingPanel = true
        window.becomesKeyOnlyIfNeeded = false
        window.hidesOnDeactivate = false
        window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.isReleasedWhenClosed = false

        let rootView = PanelView(
            model: model,
            onSelect: { [weak self] index in self?.activate(index: index) },
            onHover: { [weak self] index in self?.hover(index: index) },
            onDismiss: { [weak self] in self?.hide() }
        )
        window.contentView = NSHostingView(rootView: rootView)
    }

    // MARK: - Show / hide

    func toggle() {
        if isShown {
            hide()
        } else {
            show()
        }
    }

    func show() {
        guard !isShown else { return }
        guard !model.isRecordingShortcut else { return }

        let target = currentTargetApp()
        previousApp = target
        let preset = model.presetForApp(target?.bundleIdentifier)
        model.activePreset = preset

        let geometry = LayoutEngine.geometry(for: model.settings)
        model.selectedIndex = geometry.defaultSelectedIndex()

        let size = PanelMetrics.windowSize(for: geometry)
        let screen = screenForMouse()
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let origin = NSPoint(
            x: round(visible.midX - size.width / 2),
            y: round(visible.midY - size.height / 2)
        )
        window.setFrame(NSRect(origin: origin, size: size), display: false)
        if let contentView = window.contentView {
            contentView.layoutSubtreeIfNeeded()
            contentView.wantsLayer = true
            if let layer = contentView.layer {
                layer.removeAllAnimations()
                layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                layer.position = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
                layer.transform = CATransform3DIdentity
            }
        }

        isShown = true
        animationGeneration += 1
        let generation = animationGeneration

        window.alphaValue = 0
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let layer = window.contentView?.layer {
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 0.86
            scale.toValue = 1.0
            scale.duration = 0.24
            scale.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.add(scale, forKey: "slotShowScale")
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1
        }

        installMonitors()
        _ = generation
    }

    func hide(completion: (() -> Void)? = nil) {
        guard isShown else {
            completion?()
            return
        }
        isShown = false
        animationGeneration += 1
        let generation = animationGeneration

        removeMonitors()

        if let layer = window.contentView?.layer {
            layer.removeAllAnimations()
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = 0.90
            scale.duration = 0.15
            scale.timingFunction = CAMediaTimingFunction(name: .easeIn)
            scale.fillMode = .forwards
            scale.isRemovedOnCompletion = false
            layer.add(scale, forKey: "slotHideScale")
            layer.transform = CATransform3DMakeScale(0.90, 0.90, 1)
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().alphaValue = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) { [weak self] in
            guard let self, self.animationGeneration == generation else { return }
            self.window.orderOut(nil)
            self.window.alphaValue = 1
            self.window.contentView?.layer?.removeAllAnimations()
            self.window.contentView?.layer?.transform = CATransform3DIdentity
            completion?()
        }
    }

    // MARK: - Selection

    private func hover(index: Int) {
        guard isShown else { return }
        if model.selectedIndex != index {
            model.selectedIndex = index
        }
    }

    private func activateSelected() {
        guard model.selectedIndex >= 0 else {
            hide()
            return
        }
        activate(index: model.selectedIndex)
    }

    private func activate(index: Int) {
        guard isShown else { return }
        let geometry = LayoutEngine.geometry(for: model.settings)
        guard geometry.centers.indices.contains(index) else { return }
        let preset = model.activePreset ?? model.globalPreset
        guard index < preset.slots.count else { return }
        let text = preset.slots[index].text
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            hide {
                Toast.shared.show(L("这个格子还没有设置文字"))
            }
            return
        }
        let target = previousApp
        hide { [weak self] in
            guard let self else { return }
            self.model.refreshPermissions()
            PasteService.paste(
                text: text,
                target: target,
                trusted: self.model.accessibilityTrusted,
                restoreClipboard: self.model.settings.restoreClipboard
            )
        }
    }

    private func moveSelection(angleDegrees: Double) {
        let geometry = LayoutEngine.geometry(for: model.settings)
        guard !geometry.centers.isEmpty else { return }
        guard geometry.centers.count > 1 else {
            model.selectedIndex = 0
            return
        }
        guard geometry.centers.indices.contains(model.selectedIndex) else {
            model.selectedIndex = 0
            return
        }
        let current = geometry.centers[model.selectedIndex]
        let targetAngle = angleDegrees * Double.pi / 180.0
        var bestIndex = model.selectedIndex
        var bestScore = Double.greatestFiniteMagnitude

        for (index, point) in geometry.centers.enumerated() where index != model.selectedIndex {
            let dx = Double(point.x - current.x)
            let dy = Double(point.y - current.y)
            let distance = hypot(dx, dy)
            guard distance > 0.001 else { continue }
            var difference = abs(atan2(dy, dx) - targetAngle).truncatingRemainder(dividingBy: 2 * Double.pi)
            if difference > Double.pi { difference = 2 * Double.pi - difference }
            guard difference < Double.pi * 0.85 else { continue }
            let score = difference * 1000 + distance * 0.01
            if score < bestScore {
                bestScore = score
                bestIndex = index
            }
        }

        if bestIndex != model.selectedIndex {
            model.selectedIndex = bestIndex
        }
    }

    // MARK: - Keyboard

    private func handleKey(_ event: NSEvent) -> Bool {
        let modifiersAllowed = panelModifiersAllowed(event)

        switch event.keyCode {
        case 53: // Esc
            hide()
            return true
        case 36, 76, 49: // Return, Enter, Space
            guard modifiersAllowed else { return false }
            activateSelected()
            return true
        case 123: // Left
            guard modifiersAllowed else { return false }
            moveSelection(angleDegrees: 180)
            return true
        case 124: // Right
            guard modifiersAllowed else { return false }
            moveSelection(angleDegrees: 0)
            return true
        case 125: // Down
            guard modifiersAllowed else { return false }
            moveSelection(angleDegrees: 90)
            return true
        case 126: // Up
            guard modifiersAllowed else { return false }
            moveSelection(angleDegrees: -90)
            return true
        default:
            guard modifiersAllowed else { return false }
            guard let key = Self.digitKey(for: event.keyCode) else { return false }
            let geometry = LayoutEngine.geometry(for: model.settings)
            if let index = geometry.numberKeys.firstIndex(where: { $0 == key }) {
                activate(index: index)
                return true
            }
            return false
        }
    }

    private func panelModifiersAllowed(_ event: NSEvent) -> Bool {
        let flags = Shortcut.cgFlags(from: event.modifierFlags)
        return flags.isSubset(of: model.settings.shortcut.flagValue)
    }

    private static let digitKeyCodes: [UInt16: String] = [
        // Top row
        29: "0", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9",
        // Numeric keypad
        82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6", 89: "7", 91: "8", 92: "9"
    ]

    private static func digitKey(for keyCode: UInt16) -> String? {
        digitKeyCodes[keyCode]
    }

    // MARK: - Monitors & helpers

    private func installMonitors() {
        removeMonitors()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, self.isShown else { return event }
            if self.handleKey(event) {
                return nil
            }
            return event
        }

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async {
                self?.hide()
            }
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hide()
        }
    }

    private func removeMonitors() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
    }

    private func currentTargetApp() -> NSRunningApplication? {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if let frontmost, frontmost.bundleIdentifier != Bundle.main.bundleIdentifier {
            return frontmost
        }
        if let last = model.lastExternalApp, last.bundleIdentifier != Bundle.main.bundleIdentifier {
            return last
        }
        return nil
    }

    private func screenForMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
            return screen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }
}
