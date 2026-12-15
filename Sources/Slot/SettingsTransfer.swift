import AppKit
import UniformTypeIdentifiers

/// Save/open panels and confirmation alerts for backing up all settings to a
/// JSON file and restoring them again.
enum SettingsTransfer {
    static func export(from model: AppModel) {
        let panel = NSSavePanel()
        panel.title = L("导出设置")
        panel.prompt = L("导出")
        panel.nameFieldStringValue = "Slot-Settings.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try model.exportSettings(to: url)
            Toast.shared.show(L("设置已导出"))
        } catch {
            showError(title: L("导出设置失败"), message: error.localizedDescription)
        }
    }

    static func importSettings(into model: AppModel) {
        let panel = NSOpenPanel()
        panel.title = L("导入设置")
        panel.prompt = L("导入")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let confirmation = NSAlert()
        confirmation.alertStyle = .informational
        confirmation.messageText = L("导入设置？")
        confirmation.informativeText = L("导入将替换当前的语言、布局、配色、快捷键和全部预设。")
        confirmation.addButton(withTitle: L("导入"))
        confirmation.addButton(withTitle: L("取消"))
        guard confirmation.runModal() == .alertFirstButtonReturn else { return }

        do {
            try model.importSettings(from: url)
            Toast.shared.show(L("设置已导入"))
        } catch is DecodingError {
            showError(title: L("导入设置失败"), message: L("文件不是有效的 Slot 设置文件。"))
        } catch {
            showError(title: L("导入设置失败"), message: error.localizedDescription)
        }
    }

    private static func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L("好"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
