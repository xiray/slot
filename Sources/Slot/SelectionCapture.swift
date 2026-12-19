import AppKit
import ApplicationServices

/// Reads the text currently selected in the frontmost app through the
/// Accessibility API. Reading the selection never touches the clipboard.
enum SelectionCapture {
    static func selectedText() -> String? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedValue
        ) == .success, let focusedValue else { return nil }
        let element = focusedValue as! AXUIElement

        var selectedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextAttribute as CFString,
            &selectedValue
        ) == .success, let text = selectedValue as? String, !text.isEmpty else { return nil }
        return text
    }
}
