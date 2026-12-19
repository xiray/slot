import AppKit
import CoreGraphics
import QuartzCore

enum PasteService {
    /// Upper bound for waiting until the target application becomes active
    /// after the panel closes. Polling lets fast apps receive ⌘V almost
    /// immediately instead of waiting for a fixed delay.
    static let activationTimeout: TimeInterval = 1.5
    static let activationPollInterval: TimeInterval = 0.02
    /// Time given to the target app to read the pasteboard after ⌘V before the
    /// previous clipboard contents are restored.
    static let clipboardRestoreDelay: TimeInterval = 0.55
    /// Time given to the target app to process ⌘V before the optional cursor
    /// move / follow-up key is sent.
    static let postPasteDelay: TimeInterval = 0.08

    private struct PendingRestore {
        let items: [NSPasteboardItem]
        let changeCount: Int
    }

    /// Clipboard contents from the last paste that have not been restored yet.
    private static var pendingRestore: PendingRestore?
    /// Identifies the latest paste so delayed work from an earlier selection
    /// cannot touch the clipboard after a newer paste has started.
    private static var pasteGeneration = 0

    static func paste(
        text: String,
        target: NSRunningApplication?,
        trusted: Bool,
        restoreClipboard: Bool,
        postAction: PostInsertAction = .none,
        cursorUTF16Offset: Int? = nil
    ) {
        let pasteboard = NSPasteboard.general

        guard trusted else {
            if restoreClipboard {
                Toast.shared.show(L("需要开启辅助功能权限才能自动填入，剪贴板未改动"), duration: 2.4)
            } else {
                setString(text, on: pasteboard)
                Toast.shared.show(L("已复制到剪贴板（开启辅助功能权限后可自动粘贴）"), duration: 2.2)
            }
            return
        }

        guard let target, target.bundleIdentifier != Bundle.main.bundleIdentifier, !target.isTerminated else {
            if restoreClipboard {
                Toast.shared.show(L("没有可填入的应用，剪贴板未改动"), duration: 2.0)
            } else {
                setString(text, on: pasteboard)
                Toast.shared.show(L("已复制到剪贴板"))
            }
            return
        }

        // If an earlier paste is still waiting to restore the clipboard, put
        // its saved contents back first so the new paste can safely save them
        // as its own original clipboard.
        flushPendingRestore(on: pasteboard)

        let savedItems = restoreClipboard ? copyPasteboardItems(from: pasteboard) : []
        pasteboard.clearContents()
        guard pasteboard.setString(text, forType: .string) else {
            if restoreClipboard {
                restorePasteboard(savedItems: savedItems, expectedChangeCount: pasteboard.changeCount)
            }
            Toast.shared.show(L("无法写入剪贴板，未填入文字"), duration: 2.2)
            return
        }
        let ourChangeCount = pasteboard.changeCount
        pasteGeneration += 1
        let generation = pasteGeneration
        let cursorOffsetFromEnd = cursorUTF16Offset.map {
            max(0, text.utf16.count - min(max($0, 0), text.utf16.count))
        } ?? 0

        target.activate(options: [.activateIgnoringOtherApps])
        waitForActivation(
            target: target,
            deadline: CACurrentMediaTime() + activationTimeout,
            generation: generation,
            pasteboard: pasteboard,
            ourChangeCount: ourChangeCount,
            savedItems: savedItems,
            restoreClipboard: restoreClipboard,
            cursorOffsetFromEnd: cursorOffsetFromEnd,
            postAction: postAction
        )
    }

    // MARK: - Paste pipeline

    /// Waits until the target really is the frontmost application. Posting
    /// ⌘V after a fixed delay fails whenever the switch is slower than that
    /// delay; polling is both faster in the common case and more reliable.
    private static func waitForActivation(
        target: NSRunningApplication,
        deadline: CFTimeInterval,
        generation: Int,
        pasteboard: NSPasteboard,
        ourChangeCount: Int,
        savedItems: [NSPasteboardItem],
        restoreClipboard: Bool,
        cursorOffsetFromEnd: Int,
        postAction: PostInsertAction
    ) {
        guard generation == pasteGeneration else { return }

        if target.isActive {
            deliverPaste(
                generation: generation,
                pasteboard: pasteboard,
                ourChangeCount: ourChangeCount,
                savedItems: savedItems,
                restoreClipboard: restoreClipboard,
                cursorOffsetFromEnd: cursorOffsetFromEnd,
                postAction: postAction
            )
            return
        }

        if target.isTerminated || CACurrentMediaTime() >= deadline {
            if restoreClipboard {
                restorePasteboard(savedItems: savedItems, expectedChangeCount: ourChangeCount)
            }
            Toast.shared.show(L("目标应用没有响应，未填入文字"), duration: 2.2)
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + activationPollInterval) {
            waitForActivation(
                target: target,
                deadline: deadline,
                generation: generation,
                pasteboard: pasteboard,
                ourChangeCount: ourChangeCount,
                savedItems: savedItems,
                restoreClipboard: restoreClipboard,
                cursorOffsetFromEnd: cursorOffsetFromEnd,
                postAction: postAction
            )
        }
    }

    private static func deliverPaste(
        generation: Int,
        pasteboard: NSPasteboard,
        ourChangeCount: Int,
        savedItems: [NSPasteboardItem],
        restoreClipboard: Bool,
        cursorOffsetFromEnd: Int,
        postAction: PostInsertAction
    ) {
        guard generation == pasteGeneration else { return }

        // If the clipboard changed while we waited, our text is no longer in
        // it. Pasting now would insert someone else's content instead, so
        // leave the newer clipboard content alone.
        guard pasteboard.changeCount == ourChangeCount else {
            Toast.shared.show(L("剪贴板已变化，未自动填入"), duration: 2.2)
            return
        }

        postCommandV()
        schedulePostPasteKeys(
            generation: generation,
            cursorOffsetFromEnd: cursorOffsetFromEnd,
            postAction: postAction
        )
        guard restoreClipboard else { return }

        pendingRestore = PendingRestore(items: savedItems, changeCount: ourChangeCount)
        DispatchQueue.main.asyncAfter(deadline: .now() + clipboardRestoreDelay) {
            guard generation == pasteGeneration else { return }
            pendingRestore = nil
            restorePasteboard(savedItems: savedItems, expectedChangeCount: ourChangeCount)
        }
    }

    /// Moves the caret to the `{|}` marker and/or sends the slot's follow-up
    /// key after the paste has had a moment to land in the target app.
    private static func schedulePostPasteKeys(
        generation: Int,
        cursorOffsetFromEnd: Int,
        postAction: PostInsertAction
    ) {
        guard cursorOffsetFromEnd > 0 || postAction != .none else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + postPasteDelay) {
            guard generation == pasteGeneration else { return }
            if cursorOffsetFromEnd > 0 {
                // Left-arrow key code 123; repeated for each UTF-16 unit that
                // follows the marker so the caret lands exactly on it.
                postKey(virtualKey: 123, repeatCount: cursorOffsetFromEnd)
            }
            guard postAction != .none else { return }
            let actionDelay = cursorOffsetFromEnd > 0 ? 0.05 : 0
            DispatchQueue.main.asyncAfter(deadline: .now() + actionDelay) {
                guard generation == pasteGeneration else { return }
                switch postAction {
                case .tab:
                    postKey(virtualKey: 48)
                case .returnKey:
                    postKey(virtualKey: 36)
                case .downArrow:
                    postKey(virtualKey: 125)
                case .none:
                    break
                }
            }
        }
    }

    private static func setString(_ text: String, on pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    private static func flushPendingRestore(on pasteboard: NSPasteboard) {
        guard let pending = pendingRestore else { return }
        pendingRestore = nil
        guard pasteboard.changeCount == pending.changeCount else { return }
        pasteboard.clearContents()
        if !pending.items.isEmpty {
            pasteboard.writeObjects(pending.items)
        }
    }

    // MARK: - Pasteboard snapshot

    private static func copyPasteboardItems(from pasteboard: NSPasteboard) -> [NSPasteboardItem] {
        guard let items = pasteboard.pasteboardItems else { return [] }
        return items.map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }
    }

    private static func restorePasteboard(savedItems: [NSPasteboardItem], expectedChangeCount: Int) {
        let pasteboard = NSPasteboard.general
        // Only restore if nothing else has changed the clipboard since our paste.
        // If the user copied something new in the meantime, keep their new content.
        guard pasteboard.changeCount == expectedChangeCount else { return }
        pasteboard.clearContents()
        if !savedItems.isEmpty {
            pasteboard.writeObjects(savedItems)
        }
    }

    private static func postCommandV() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) {
            keyUp.post(tap: .cghidEventTap)
        }
    }

    private static func postKey(
        virtualKey: CGKeyCode,
        flags: CGEventFlags = [],
        repeatCount: Int = 1
    ) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        for _ in 0..<max(1, repeatCount) {
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false) else { continue }
            keyDown.flags = flags
            keyUp.flags = flags
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
        }
    }
}
