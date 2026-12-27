import AppKit
import ApplicationServices
import CoreGraphics

/// One event tap that dispatches per-slot global shortcuts. Slot shortcuts are
/// read from AppModel on every key press, so recording or clearing one takes
/// effect immediately without reinstalling the tap.
final class SlotShortcutManager {
    private weak var model: AppModel?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var onTrigger: ((AppModel.DirectSlotShortcut) -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    func installIfNeeded() {
        guard AXIsProcessTrusted() else { return }
        if let eventTap {
            // Recover if macOS disabled the tap after sleep/wake or a timeout.
            if !CGEvent.tapIsEnabled(tap: eventTap) {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return
        }

        let mask: CGEventMask = CGEventMask(1) << CGEventMask(CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<SlotShortcutManager>.fromOpaque(refcon).takeUnretainedValue()
            return manager.handle(proxy: proxy, type: type, event: event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func handle(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }
        // Ignore synthetic events posted by KeyActionService so a key action
        // can never re-trigger another slot shortcut.
        guard event.getIntegerValueField(.eventSourceUserData) != KeyActionService.syntheticEventTag else {
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown, let model, !model.isRecordingShortcut else {
            return Unmanaged.passUnretained(event)
        }

        let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags.intersection(Shortcut.modifierMask)
        guard let match = model.matchDirectSlotShortcut(
            keyCode: code,
            modifiers: flags.rawValue
        ) else {
            return Unmanaged.passUnretained(event)
        }

        let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        if !isRepeat {
            DispatchQueue.main.async { [weak self] in
                self?.onTrigger?(match)
            }
        }
        // Consume the shortcut so the underlying app does not also act on it.
        return nil
    }
}
