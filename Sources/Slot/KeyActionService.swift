import AppKit
import CoreGraphics
import QuartzCore

/// Sends a `KeyAction` to an app by posting synthetic keyboard events.
/// Synthetic events are tagged through `eventSourceUserData` so Slot's own
/// event taps can ignore them and never re-trigger a shortcut recursively.
enum KeyActionService {
    static let syntheticEventTag: Int64 = 0x534C_4F54 // "SLOT"
    static let activationTimeout: TimeInterval = 1.5
    static let activationPollInterval: TimeInterval = 0.02
    static let keyDownDuration: TimeInterval = 0.02
    static let betweenSteps: TimeInterval = 0.06

    private static var generation = 0

    /// Used after choosing an action slot in the panel: waits for the target
    /// app to become frontmost, then sends the sequence.
    static func send(_ action: KeyAction, target: NSRunningApplication?, trusted: Bool) {
        let steps = action.steps.filter { $0.keyCode != nil }
        guard !steps.isEmpty else { return }
        guard trusted else {
            Toast.shared.show(L("需要开启辅助功能权限才能发送按键"), duration: 2.4)
            return
        }
        guard let target, target.bundleIdentifier != Bundle.main.bundleIdentifier, !target.isTerminated else {
            Toast.shared.show(L("没有可发送按键的应用"), duration: 2.0)
            return
        }
        generation += 1
        let token = generation
        target.activate(options: [.activateIgnoringOtherApps])
        waitForActivation(
            target: target,
            deadline: CACurrentMediaTime() + activationTimeout,
            token: token,
            steps: steps
        )
    }

    /// Used by a slot's own shortcut: the target app is already frontmost, so
    /// send the steps right away.
    static func sendDirect(_ action: KeyAction, trusted: Bool) {
        let steps = action.steps.filter { $0.keyCode != nil }
        guard !steps.isEmpty else { return }
        guard trusted else {
            Toast.shared.show(L("需要开启辅助功能权限才能发送按键"), duration: 2.4)
            return
        }
        generation += 1
        let token = generation
        post(steps: steps, index: 0, token: token)
    }

    private static func waitForActivation(
        target: NSRunningApplication,
        deadline: CFTimeInterval,
        token: Int,
        steps: [Shortcut]
    ) {
        guard token == generation else { return }
        if target.isActive {
            post(steps: steps, index: 0, token: token)
            return
        }
        if target.isTerminated || CACurrentMediaTime() >= deadline {
            Toast.shared.show(L("目标应用没有响应，未发送按键"), duration: 2.2)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + activationPollInterval) {
            waitForActivation(target: target, deadline: deadline, token: token, steps: steps)
        }
    }

    private static func post(steps: [Shortcut], index: Int, token: Int) {
        guard token == generation, index < steps.count else { return }
        guard let keyCode = steps[index].keyCode else {
            post(steps: steps, index: index + 1, token: token)
            return
        }
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else { return }

        let flags = CGEventFlags(rawValue: steps[index].modifiers & Shortcut.modifierMask.rawValue)
        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.setIntegerValueField(.eventSourceUserData, value: syntheticEventTag)
        keyUp.setIntegerValueField(.eventSourceUserData, value: syntheticEventTag)

        keyDown.post(tap: .cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline: .now() + keyDownDuration) {
            guard token == generation else { return }
            keyUp.post(tap: .cghidEventTap)
            DispatchQueue.main.asyncAfter(deadline: .now() + betweenSteps) {
                post(steps: steps, index: index + 1, token: token)
            }
        }
    }
}
