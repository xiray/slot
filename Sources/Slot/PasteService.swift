import AppKit
import CoreGraphics

enum PasteService {
    static func paste(text: String, target: NSRunningApplication?, trusted: Bool, restoreClipboard: Bool) {
        let pasteboard = NSPasteboard.general
        let savedItems = restoreClipboard ? copyPasteboardItems(from: pasteboard) : []

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let ourChangeCount = pasteboard.changeCount

        guard trusted else {
            if restoreClipboard {
                restorePasteboard(savedItems: savedItems, expectedChangeCount: ourChangeCount)
                Toast.shared.show(L("需要开启辅助功能权限才能自动填入，剪贴板未改动"), duration: 2.4)
            } else {
                Toast.shared.show(L("已复制到剪贴板（开启辅助功能权限后可自动粘贴）"), duration: 2.2)
            }
            return
        }

        guard let target, target.bundleIdentifier != Bundle.main.bundleIdentifier else {
            if restoreClipboard {
                restorePasteboard(savedItems: savedItems, expectedChangeCount: ourChangeCount)
                Toast.shared.show(L("没有可填入的应用，剪贴板未改动"), duration: 2.0)
            } else {
                Toast.shared.show(L("已复制到剪贴板"))
            }
            return
        }

        target.activate(options: [.activateIgnoringOtherApps])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            postCommandV()
            guard restoreClipboard else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                restorePasteboard(savedItems: savedItems, expectedChangeCount: ourChangeCount)
            }
        }
    }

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
}
