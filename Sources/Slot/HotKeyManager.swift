import AppKit
import ApplicationServices
import CoreGraphics

final class HotKeyManager {
    enum ShortcutSource {
        case panel
        case capture
    }

    private weak var model: AppModel?
    private let source: ShortcutSource
    var onTrigger: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fallbackMonitor: Any?
    private var modifierComboActive = false

    init(model: AppModel, source: ShortcutSource = .panel) {
        self.model = model
        self.source = source
    }

    private func activeShortcut(in model: AppModel) -> Shortcut? {
        switch source {
        case .panel: return model.settings.shortcut
        case .capture:
            guard let capture = model.settings.captureShortcut,
                  capture != model.settings.shortcut else { return nil }
            return capture
        }
    }

    func installIfNeeded() {
        guard let model, activeShortcut(in: model) != nil else {
            removeFallbackMonitor()
            return
        }
        if eventTap == nil && AXIsProcessTrusted() {
            installEventTap()
        }
        // macOS can disable an event tap after sleep/wake or a timeout without
        // delivering the disable callback reliably. The 1-second timer in
        // AppDelegate calls this method, so re-enable a stuck tap here.
        if let eventTap, !CGEvent.tapIsEnabled(tap: eventTap) {
            CGEvent.tapEnable(tap: eventTap, enable: true)
            modifierComboActive = false
        }
        // If the key-up of a modifier-only shortcut was missed (for example
        // while the display was asleep), clear the latched state once the
        // modifiers are no longer held.
        if let shortcut = activeShortcut(in: model), shortcut.keyCode == nil {
            let currentFlags = Shortcut.cgFlags(from: NSEvent.modifierFlags)
            if currentFlags.rawValue != shortcut.modifiers {
                modifierComboActive = false
            }
        }
        if eventTap != nil {
            if fallbackMonitor != nil {
                removeFallbackMonitor()
            }
        } else if fallbackMonitor == nil {
            installFallbackMonitor()
        }
    }

    private func installEventTap() {
        guard eventTap == nil else { return }

        let mask: CGEventMask =
            (CGEventMask(1) << CGEventMask(CGEventType.keyDown.rawValue)) |
            (CGEventMask(1) << CGEventMask(CGEventType.flagsChanged.rawValue))

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(refcon).takeUnretainedValue()
            return manager.handle(proxy: proxy, type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    /// Fallback for when Accessibility permission is unavailable. Global NSEvent
    /// monitors are best-effort and cannot suppress the hotkey in the front app,
    /// but they let modifier shortcuts open the panel when macOS allows it.
    private func installFallbackMonitor() {
        fallbackMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            self?.handleNSEvent(event)
        }
    }

    private func removeFallbackMonitor() {
        if let fallbackMonitor {
            NSEvent.removeMonitor(fallbackMonitor)
            self.fallbackMonitor = nil
            modifierComboActive = false
        }
    }

    private func handleNSEvent(_ event: NSEvent) {
        guard let model, !model.isRecordingShortcut,
              let shortcut = activeShortcut(in: model) else { return }

        switch event.type {
        case .flagsChanged:
            guard shortcut.keyCode == nil, shortcut.modifiers != 0 else { return }
            let flags = Shortcut.cgFlags(from: event.modifierFlags)
            let matches = flags.rawValue == shortcut.modifiers
            if matches && !modifierComboActive {
                modifierComboActive = true
                trigger()
            } else if !matches {
                modifierComboActive = false
            }

        case .keyDown:
            guard let keyCode = shortcut.keyCode, event.keyCode == keyCode else { return }
            guard shortcut.matchesModifiers(event.modifierFlags) else { return }
            if !event.isARepeat {
                trigger()
            }

        default:
            break
        }
    }

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }
        // Never react to keys Slot itself posted for a key action.
        if event.getIntegerValueField(.eventSourceUserData) == KeyActionService.syntheticEventTag {
            return Unmanaged.passUnretained(event)
        }

        guard let model, let shortcut = activeShortcut(in: model) else {
            return Unmanaged.passUnretained(event)
        }
        if model.isRecordingShortcut {
            modifierComboActive = false
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .flagsChanged:
            guard shortcut.keyCode == nil else { break }
            let flags = event.flags.intersection(Shortcut.modifierMask)
            let matches = shortcut.modifiers != 0 && flags.rawValue == shortcut.modifiers
            if matches && !modifierComboActive {
                modifierComboActive = true
                trigger()
            } else if !matches {
                modifierComboActive = false
            }

        case .keyDown:
            guard let keyCode = shortcut.keyCode else { break }
            let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
            guard code == keyCode else { break }
            guard shortcut.matchesModifiers(event.flags) else { break }
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if !isRepeat {
                trigger()
            }
            return nil // Consume the hotkey so the underlying app does not receive it.

        default:
            break
        }

        return Unmanaged.passUnretained(event)
    }

    private func trigger() {
        DispatchQueue.main.async { [weak self] in
            self?.onTrigger?()
        }
    }
}
