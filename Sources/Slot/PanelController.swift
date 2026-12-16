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
    /// Bottom-left origin of the root panel's screen frame. The window grows
    /// around this frame in whichever direction the expanded folder needs, while
    /// the root grid stays at the same screen position.
    private var baseOrigin: NSPoint = .zero
    /// Visible screen area captured when the panel opened, used to keep the
    /// folder card beside its folder and fully on-screen.
    private var panelVisibleFrame: NSRect = .zero
    /// A stationary pointer can receive another SwiftUI hover callback when the
    /// popup appears under it. Suppress those callbacks after a key press until
    /// the pointer actually moves, so keyboard focus is not stolen back.
    private var hoverSuppressionLocation: NSPoint?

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
            onHover: { [weak self] index in self?.hoverRoot(index: index) },
            onSelectFolderItem: { [weak self] folderIndex, itemIndex in
                self?.activateFolderItem(folderIndex: folderIndex, itemIndex: itemIndex)
            },
            onHoverFolderItem: { [weak self] folderIndex, itemIndex in
                self?.hoverFolderItem(folderIndex: folderIndex, itemIndex: itemIndex)
            },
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
        model.expandedFolderIndex = nil
        model.selectedFolderItemIndex = nil
        hoverSuppressionLocation = nil

        let size = PanelMetrics.windowSize(for: geometry)
        let screen = screenForMouse()
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        panelVisibleFrame = visible
        let origin = NSPoint(
            x: round(visible.midX - size.width / 2),
            y: round(visible.midY - size.height / 2)
        )
        baseOrigin = origin
        model.panelRootOrigin = .zero
        model.folderPopupOrigin = .zero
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

        if let layer = window.contentView?.layer {
            layer.removeAllAnimations()
            // Start from the animation's first frame before the window is
            // ordered front, so no full-opacity frame can flash.
            setLayerContentState(scale: PanelMotion.showScale, opacity: 0)
        }
        window.alphaValue = 1
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let layer = window.contentView?.layer {
            setLayerContentState(scale: 1, opacity: 1)
            addPanelAnimation(
                scaleFrom: PanelMotion.showScale,
                scaleTo: 1,
                opacityFrom: 0,
                opacityTo: 1,
                duration: PanelMotion.showDuration,
                timing: PanelMotion.showTiming,
                fillForwards: false
            )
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
            setLayerContentState(scale: PanelMotion.hideScale, opacity: 0)
            addPanelAnimation(
                scaleFrom: 1,
                scaleTo: PanelMotion.hideScale,
                opacityFrom: 1,
                opacityTo: 0,
                duration: PanelMotion.hideDuration,
                timing: PanelMotion.hideTiming,
                fillForwards: true
            )
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + PanelMotion.hideDuration + 0.02) { [weak self] in
            guard let self, self.animationGeneration == generation else { return }
            self.window.orderOut(nil)
            self.window.alphaValue = 1
            if let layer = self.window.contentView?.layer {
                layer.removeAllAnimations()
                layer.transform = CATransform3DIdentity
                layer.opacity = 1
            }
            self.model.expandedFolderIndex = nil
            self.model.selectedFolderItemIndex = nil
            self.model.panelRootOrigin = .zero
            self.model.folderPopupOrigin = .zero
            completion?()
        }
    }

    // MARK: - Panel motion

    /// Gentle open/close motion. The scale range is deliberately small and the
    /// duration long enough that the panel settles into view instead of
    /// popping in. Both properties animate together with the same curve so
    /// the fade never finishes noticeably before the scale.
    private enum PanelMotion {
        static let showDuration: CFTimeInterval = 0.38
        static let showScale: CGFloat = 0.965
        static let hideDuration: CFTimeInterval = 0.26
        static let hideScale: CGFloat = 0.975
        /// easeOutQuad: a soft start and a long deceleration, so the panel
        /// never snaps into place.
        static let showTiming = CAMediaTimingFunction(controlPoints: 0.25, 0.46, 0.45, 0.94)
        /// easeInQuad: lingers briefly before fading away instead of vanishing.
        static let hideTiming = CAMediaTimingFunction(controlPoints: 0.55, 0.085, 0.68, 0.53)
    }

    private func setLayerContentState(scale: CGFloat, opacity: Float) {
        guard let layer = window.contentView?.layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = CATransform3DMakeScale(scale, scale, 1)
        layer.opacity = opacity
        CATransaction.commit()
    }

    private func addPanelAnimation(
        scaleFrom: CGFloat,
        scaleTo: CGFloat,
        opacityFrom: Float,
        opacityTo: Float,
        duration: CFTimeInterval,
        timing: CAMediaTimingFunction,
        fillForwards: Bool
    ) {
        guard let layer = window.contentView?.layer else { return }
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = scaleFrom
        scale.toValue = scaleTo

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = opacityFrom
        fade.toValue = opacityTo

        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = duration
        group.timingFunction = timing
        group.fillMode = .forwards
        group.isRemovedOnCompletion = !fillForwards
        layer.add(group, forKey: "slotPanelTransition")
    }

    // MARK: - Selection

    private func hoverRoot(index: Int) {
        guard isShown else { return }
        guard acceptsHover() else { return }
        applyRootSelection(
            index,
            resetFolderItemOnSameFolder: true,
            preserveExpandedFolder: true
        )
    }

    private func hoverFolderItem(folderIndex: Int, itemIndex: Int) {
        guard isShown else { return }
        guard acceptsHover() else { return }
        let preset = model.activePreset ?? model.globalPreset
        guard preset.slots[safe: folderIndex]?.isFolder == true else { return }
        guard let item = preset.slots[safe: folderIndex]?.folderItems?[safe: itemIndex],
              item.isConfigured else { return }
        let needsResize = model.expandedFolderIndex != folderIndex
        model.selectedIndex = folderIndex
        model.expandedFolderIndex = folderIndex
        model.selectedFolderItemIndex = itemIndex
        if needsResize {
            updateWindowFrame()
        }
    }

    /// Keep root focus on `index` and expand a folder when one is selected.
    /// `preserveExpandedFolder` lets pointer travel across root slots on its way
    /// to the popup; keyboard navigation clears it so leaving a folder collapses it.
    private func applyRootSelection(
        _ index: Int,
        resetFolderItemOnSameFolder: Bool,
        preserveExpandedFolder: Bool
    ) {
        let preset = model.activePreset ?? model.globalPreset
        guard preset.slots.indices.contains(index) else { return }
        let isFolder = preset.slots[index].isFolder
        let geometry = LayoutEngine.geometry(for: model.settings)
        guard geometry.centers.indices.contains(index) else { return }

        let previousIndex = model.selectedIndex
        let previousExpanded = model.expandedFolderIndex
        let previousItem = model.selectedFolderItemIndex
        model.selectedIndex = index
        if isFolder {
            let hasVisibleChildren = !preset.slots[index].visibleFolderItems.isEmpty
            model.expandedFolderIndex = hasVisibleChildren ? index : nil
            if previousIndex != index || previousExpanded != index || resetFolderItemOnSameFolder {
                model.selectedFolderItemIndex = nil
            }
        } else {
            model.selectedFolderItemIndex = nil
            // The pointer has to cross neighbouring root slots to reach the
            // popup. Keep the folder open while it travels; keyboard navigation
            // still collapses it as soon as focus leaves the folder.
            if !preserveExpandedFolder {
                model.expandedFolderIndex = nil
            }
        }

        if previousIndex != model.selectedIndex
            || previousExpanded != model.expandedFolderIndex
            || previousItem != model.selectedFolderItemIndex {
            updateWindowFrame()
        }
    }

    private func enterFolder(index: Int, focusFirstItem: Bool) {
        let preset = model.activePreset ?? model.globalPreset
        guard preset.slots[index].isFolder,
              let firstVisibleIndex = preset.slots[index].visibleFolderIndices.first else { return }
        let previousExpanded = model.expandedFolderIndex
        let previousItem = model.selectedFolderItemIndex
        model.selectedIndex = index
        model.expandedFolderIndex = index
        model.selectedFolderItemIndex = focusFirstItem ? firstVisibleIndex : nil
        if previousExpanded != model.expandedFolderIndex || previousItem != model.selectedFolderItemIndex {
            updateWindowFrame()
        }
    }

    private func activateSelected() {
        guard model.selectedIndex >= 0 else {
            hide()
            return
        }
        if let folderIndex = model.expandedFolderIndex,
           model.selectedIndex == folderIndex,
           let itemIndex = model.selectedFolderItemIndex {
            activateFolderItem(folderIndex: folderIndex, itemIndex: itemIndex)
        } else {
            activate(index: model.selectedIndex)
        }
    }

    /// Activating a top-level folder opens it; an ordinary slot inserts text.
    private func activate(index: Int) {
        guard isShown else { return }
        let geometry = LayoutEngine.geometry(for: model.settings)
        guard geometry.centers.indices.contains(index) else { return }
        let preset = model.activePreset ?? model.globalPreset
        guard index < preset.slots.count else { return }
        if preset.slots[index].isFolder {
            if preset.slots[index].visibleFolderItems.isEmpty {
                Toast.shared.show(L("这个文件夹还没有设置内容"))
                return
            }
            enterFolder(index: index, focusFirstItem: true)
            return
        }
        insertText(preset.slots[index].text)
    }

    private func activateFolderItem(folderIndex: Int, itemIndex: Int) {
        guard isShown else { return }
        let preset = model.activePreset ?? model.globalPreset
        guard let folder = preset.slots[safe: folderIndex], folder.isFolder,
              let item = folder.folderItems?[safe: itemIndex], item.isConfigured else { return }
        insertText(item.text)
    }

    private func insertText(_ text: String) {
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

    private func moveRootSelection(angleDegrees: Double) {
        let geometry = LayoutEngine.geometry(for: model.settings)
        guard !geometry.centers.isEmpty else { return }
        guard geometry.centers.count > 1 else {
            applyRootSelection(0, resetFolderItemOnSameFolder: false, preserveExpandedFolder: false)
            return
        }
        guard geometry.centers.indices.contains(model.selectedIndex) else {
            applyRootSelection(0, resetFolderItemOnSameFolder: false, preserveExpandedFolder: false)
            return
        }
        let bestIndex = nearestIndex(
            from: model.selectedIndex,
            in: geometry.centers,
            angleDegrees: angleDegrees
        )
        if bestIndex != model.selectedIndex {
            applyRootSelection(
                bestIndex,
                resetFolderItemOnSameFolder: false,
                preserveExpandedFolder: false
            )
        }
    }

    private func moveFolderItemSelection(angleDegrees: Double) {
        let preset = model.activePreset ?? model.globalPreset
        guard let folderIndex = model.expandedFolderIndex,
              let folder = preset.slots[safe: folderIndex], folder.isFolder else { return }
        let visibleIndices = folder.visibleFolderIndices
        guard !visibleIndices.isEmpty,
              let geometry = LayoutEngine.folderVisibleGeometry(for: folder, settings: model.settings) else { return }
        let currentItem = model.selectedFolderItemIndex ?? visibleIndices[0]
        guard let current = visibleIndices.firstIndex(of: currentItem) else {
            model.selectedFolderItemIndex = visibleIndices[0]
            return
        }

        if angleDegrees == 180, current % geometry.rectSize == 0 {
            // Left from the first column returns focus to the parent folder.
            model.selectedFolderItemIndex = nil
            return
        }

        let bestIndex = nearestIndex(
            from: current,
            in: geometry.centers,
            angleDegrees: angleDegrees
        )
        guard bestIndex != current, visibleIndices.indices.contains(bestIndex) else { return }
        model.selectedFolderItemIndex = visibleIndices[bestIndex]
    }

    private func nearestIndex(from currentIndex: Int, in centers: [CGPoint], angleDegrees: Double) -> Int {
        guard centers.indices.contains(currentIndex) else { return currentIndex }
        let current = centers[currentIndex]
        let targetAngle = angleDegrees * Double.pi / 180.0
        var bestIndex = currentIndex
        var bestScore = Double.greatestFiniteMagnitude

        for (index, point) in centers.enumerated() where index != currentIndex {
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
        return bestIndex
    }

    // MARK: - Keyboard

    private func handleKey(_ event: NSEvent) -> Bool {
        let handled = performKeyAction(event)
        if handled {
            hoverSuppressionLocation = NSEvent.mouseLocation
        }
        return handled
    }

    private func performKeyAction(_ event: NSEvent) -> Bool {
        let modifiersAllowed = panelModifiersAllowed(event)

        switch event.keyCode {
        case 53: // Esc
            if model.selectedFolderItemIndex != nil {
                model.selectedFolderItemIndex = nil
            } else if model.expandedFolderIndex != nil {
                model.expandedFolderIndex = nil
                model.selectedFolderItemIndex = nil
                updateWindowFrame()
            } else {
                hide()
            }
            return true
        case 36, 76, 49: // Return, Enter, Space
            guard modifiersAllowed else { return false }
            activateSelected()
            return true
        case 124: // Right
            guard modifiersAllowed else { return false }
            handleRightArrow()
            return true
        case 123, 125, 126: // Left, Down, Up
            guard modifiersAllowed else { return false }
            let angle: Double
            switch event.keyCode {
            case 123: angle = 180
            case 125: angle = 90
            default: angle = -90
            }
            if model.selectedFolderItemIndex != nil {
                moveFolderItemSelection(angleDegrees: angle)
            } else {
                moveRootSelection(angleDegrees: angle)
            }
            return true
        default:
            guard modifiersAllowed else { return false }
            guard let key = Self.digitKey(for: event.keyCode) else { return false }
            guard model.selectedFolderItemIndex == nil else { return false }
            let geometry = LayoutEngine.geometry(for: model.settings)
            if let index = geometry.numberKeys.firstIndex(where: { $0 == key }) {
                activate(index: index)
                return true
            }
            return false
        }
    }

    private func handleRightArrow() {
        if let folderIndex = model.expandedFolderIndex,
           model.selectedIndex == folderIndex,
           model.selectedFolderItemIndex == nil {
            let preset = model.activePreset ?? model.globalPreset
            if preset.slots[safe: folderIndex]?.isFolder == true {
                enterFolder(index: folderIndex, focusFirstItem: true)
            }
            return
        }
        if model.selectedFolderItemIndex != nil {
            moveFolderItemSelection(angleDegrees: 0)
        } else {
            moveRootSelection(angleDegrees: 0)
        }
    }

    private func panelModifiersAllowed(_ event: NSEvent) -> Bool {
        let flags = Shortcut.cgFlags(from: event.modifierFlags)
        return flags.isSubset(of: model.settings.shortcut.flagValue)
    }

    private func acceptsHover() -> Bool {
        guard let suppressed = hoverSuppressionLocation else { return true }
        let current = NSEvent.mouseLocation
        if hypot(current.x - suppressed.x, current.y - suppressed.y) < 0.5 {
            return false
        }
        hoverSuppressionLocation = nil
        return true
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

    /// Resize/reposition the window around the root and the anchored folder
    /// card. The frame is applied without AppKit animation so the root grid
    /// stays at exactly the same screen position while the card changes sides.
    private func updateWindowFrame() {
        guard isShown else { return }
        let geometry = LayoutEngine.geometry(for: model.settings)
        let rootSize = PanelMetrics.windowSize(for: geometry)
        let preset = model.activePreset ?? model.globalPreset
        let openFolder: SlotContent? = model.expandedFolderIndex.flatMap { index in
            guard let folder = preset.slots[safe: index], folder.isFolder,
                  !folder.visibleFolderItems.isEmpty else { return nil }
            return folder
        }
        let popupSize = openFolder.map { PanelMetrics.folderPopupSize(for: model.settings, folder: $0) }
        let folderIndex = openFolder == nil ? nil : model.expandedFolderIndex
        let presentation = PanelMetrics.presentation(
            rootFrame: NSRect(origin: baseOrigin, size: rootSize),
            rootGeometry: geometry,
            folderIndex: folderIndex,
            popupSize: popupSize,
            visibleFrame: panelVisibleFrame
        )
        let frame = presentation.windowFrame
        model.panelRootOrigin = presentation.rootOrigin
        model.folderPopupOrigin = presentation.popupOrigin ?? .zero
        guard !window.frame.equalTo(frame) else { return }
        window.setFrame(frame, display: true)
    }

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
