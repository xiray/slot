import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private static let onboardingKey = "Slot.onboarding.completed"
    private static let permissionAlertSuppressedKey = "Slot.permissionAlertSuppressed"

    let model: AppModel
    let panelController: PanelController
    let hotKey: HotKeyManager
    let captureHotKey: HotKeyManager
    let slotShortcutManager: SlotShortcutManager

    private var statusItem: NSStatusItem?
    private var openPanelMenuItem: NSMenuItem?
    private var captureMenuItem: NSMenuItem?
    private var permissionWarningItem: NSMenuItem?
    private var settingsMenuItem: NSMenuItem?
    private var onboardingMenuItem: NSMenuItem?
    private var exportSettingsMenuItem: NSMenuItem?
    private var importSettingsMenuItem: NSMenuItem?
    private var quitMenuItem: NSMenuItem?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var permissionTimer: Timer?
    private var workspaceObserver: NSObjectProtocol?
    private var permissionAlertShownThisSession = false
    private var settingsCancellable: AnyCancellable?
    private var lastChromeLanguage: AppLanguage?

    private var isDebugLaunch: Bool {
        let arguments = CommandLine.arguments
        return arguments.contains("--settings") || arguments.contains("--onboarding")
    }

    override init() {
        let model = AppModel()
        self.model = model
        self.panelController = PanelController(model: model)
        self.hotKey = HotKeyManager(model: model)
        self.captureHotKey = HotKeyManager(model: model, source: .capture)
        self.slotShortcutManager = SlotShortcutManager(model: model)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        hotKey.onTrigger = { [weak self] in
            self?.panelController.toggle()
        }
        captureHotKey.onTrigger = { [weak self] in
            self?.captureSelectedTextAsSlot()
        }
        panelController.onRequestEdit = { [weak self] request in
            self?.showSettings(editRequest: request)
        }
        slotShortcutManager.onTrigger = { [weak self] match in
            self?.panelController.insertDirect(presetID: match.presetID, path: match.path)
        }
        settingsCancellable = model.$settings.sink { [weak self] _ in
            self?.refreshLocalizedChrome()
        }

        setupMainMenu()
        setupStatusItem()
        setupWorkspaceObserver()

        let frontmost = NSWorkspace.shared.frontmostApplication
        if let frontmost, frontmost.bundleIdentifier != Bundle.main.bundleIdentifier {
            model.lastExternalApp = frontmost
        }

        model.refreshPermissions()
        hotKey.installIfNeeded()
        captureHotKey.installIfNeeded()
        slotShortcutManager.installIfNeeded()

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.model.refreshPermissions()
            self.hotKey.installIfNeeded()
            self.captureHotKey.installIfNeeded()
            self.slotShortcutManager.installIfNeeded()
            self.showPermissionAlertIfNeeded()
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer

        let arguments = CommandLine.arguments
        if arguments.contains("--settings") {
            showSettings()
        } else if arguments.contains("--panel") {
            panelController.show()
        } else if arguments.contains("--onboarding") {
            showOnboarding()
        } else if !UserDefaults.standard.bool(forKey: Self.onboardingKey) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.showOnboarding()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.showPermissionAlertIfNeeded()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
            self.workspaceObserver = nil
        }
        model.flushSave()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showSettings()
        }
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshPermissions()
        model.refreshLaunchAtLogin()
        hotKey.installIfNeeded()
        captureHotKey.installIfNeeded()
        slotShortcutManager.installIfNeeded()
    }

    // MARK: - Setup

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "Slot")
        appMenu.addItem(withTitle: L("设置…"), action: #selector(showSettingsAction), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("导出设置…"), action: #selector(exportSettingsAction), keyEquivalent: "").target = self
        appMenu.addItem(withTitle: L("导入设置…"), action: #selector(importSettingsAction), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("隐藏 Slot"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("退出 Slot"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: L("编辑"))
        editMenu.addItem(withTitle: L("撤销"), action: NSSelectorFromString("undo:"), keyEquivalent: "z")
        let redoItem = editMenu.addItem(withTitle: L("重做"), action: NSSelectorFromString("redo:"), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L("剪切"), action: NSSelectorFromString("cut:"), keyEquivalent: "x")
        editMenu.addItem(withTitle: L("复制"), action: NSSelectorFromString("copy:"), keyEquivalent: "c")
        editMenu.addItem(withTitle: L("粘贴"), action: NSSelectorFromString("paste:"), keyEquivalent: "v")
        editMenu.addItem(withTitle: L("全选"), action: NSSelectorFromString("selectAll:"), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "square.grid.2x2.fill", accessibilityDescription: "Slot")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Slot"
        }
        let menu = NSMenu()
        menu.delegate = self

        let openItem = NSMenuItem(title: L("打开面板"), action: #selector(togglePanelAction), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)
        openPanelMenuItem = openItem

        let captureItem = NSMenuItem(title: L("把剪贴板文字存为格子"), action: #selector(captureClipboardAction), keyEquivalent: "")
        captureItem.target = self
        menu.addItem(captureItem)
        captureMenuItem = captureItem

        let permissionItem = NSMenuItem(title: L("⚠︎ 辅助功能权限未开启…"), action: #selector(openPermissionAction), keyEquivalent: "")
        permissionItem.target = self
        menu.addItem(permissionItem)
        permissionWarningItem = permissionItem

        let settingsItem = NSMenuItem(title: L("设置…"), action: #selector(showSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        settingsMenuItem = settingsItem

        let onboardingItem = NSMenuItem(title: L("新手引导"), action: #selector(showOnboardingAction), keyEquivalent: "")
        onboardingItem.target = self
        menu.addItem(onboardingItem)
        onboardingMenuItem = onboardingItem

        menu.addItem(.separator())

        let exportItem = NSMenuItem(title: L("导出设置…"), action: #selector(exportSettingsAction), keyEquivalent: "")
        exportItem.target = self
        menu.addItem(exportItem)
        exportSettingsMenuItem = exportItem

        let importItem = NSMenuItem(title: L("导入设置…"), action: #selector(importSettingsAction), keyEquivalent: "")
        importItem.target = self
        menu.addItem(importItem)
        importSettingsMenuItem = importItem

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L("退出 Slot"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.addItem(quitItem)
        quitMenuItem = quitItem

        item.menu = menu
        statusItem = item
    }

    private func setupWorkspaceObserver() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self,
                  let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            if app.bundleIdentifier != Bundle.main.bundleIdentifier {
                self.model.lastExternalApp = app
            }
        }
    }

    // MARK: - Menu actions

    /// Triggered by the optional capture shortcut. Reads the selected text of
    /// the frontmost app (falling back to clipboard text) and stores it as the
    /// first free slot of the matched preset, without modifying the clipboard.
    private func captureSelectedTextAsSlot() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        let bundleID: String? = {
            guard let frontmost, frontmost.bundleIdentifier != Bundle.main.bundleIdentifier else { return nil }
            return frontmost.bundleIdentifier
        }()

        var captured = SelectionCapture.selectedText()
        if captured == nil || captured?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            captured = NSPasteboard.general.string(forType: .string)
        }
        saveCapturedText(captured, bundleID: bundleID)
    }

    @objc private func captureClipboardAction() {
        saveCapturedText(
            NSPasteboard.general.string(forType: .string),
            bundleID: model.lastExternalApp?.bundleIdentifier
        )
    }

    private func saveCapturedText(_ captured: String?, bundleID: String?) {
        guard let raw = captured?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            Toast.shared.show(L("没有选中的文字或可用的剪贴板文字"), duration: 2.4)
            return
        }
        guard let result = model.addCapturedSlot(text: raw, bundleID: bundleID) else {
            Toast.shared.show(L("当前预设没有空闲格子，无法保存"), duration: 2.4)
            return
        }
        let visibleSlotCount = LayoutEngine.geometry(for: model.settings).slotCount
        if result.slotIndex < visibleSlotCount {
            Toast.shared.show(Lf("已保存到「%@」第 %d 格", result.presetName, result.slotIndex + 1), duration: 2.2)
        } else {
            Toast.shared.show(
                Lf("已保存到「%@」第 %d 格（当前布局未显示）", result.presetName, result.slotIndex + 1),
                duration: 2.6
            )
        }
    }

    /// Reached through the responder chain only when the focused text view
    /// could not handle the edit itself, so text undo keeps working while
    /// structural preset edits (drag, compact, folder changes, …) can also be
    /// undone from the Edit menu or with ⌘Z.
    @objc func undo(_ sender: Any?) {
        guard NSApp.keyWindow === settingsWindow, model.canUndo else {
            NSSound.beep()
            return
        }
        model.undoPresetEdit()
    }

    @objc func redo(_ sender: Any?) {
        guard NSApp.keyWindow === settingsWindow, model.canRedo else {
            NSSound.beep()
            return
        }
        model.redoPresetEdit()
    }

    private func refreshLocalizedChrome() {
        if lastChromeLanguage != model.settings.language {
            lastChromeLanguage = model.settings.language
            setupMainMenu()
        }
        settingsWindow?.title = L("Slot 设置")
        onboardingWindow?.title = L("欢迎使用 Slot")
        permissionWarningItem?.title = L("⚠︎ 辅助功能权限未开启…")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        openPanelMenuItem?.title = Lf("打开面板（%@）", model.settings.shortcut.displayString)
        captureMenuItem?.title = L("把剪贴板文字存为格子")
        permissionWarningItem?.title = L("⚠︎ 辅助功能权限未开启…")
        permissionWarningItem?.isHidden = model.accessibilityTrusted
        settingsMenuItem?.title = L("设置…")
        onboardingMenuItem?.title = L("新手引导")
        exportSettingsMenuItem?.title = L("导出设置…")
        importSettingsMenuItem?.title = L("导入设置…")
        quitMenuItem?.title = L("退出 Slot")
    }

    @objc private func togglePanelAction() {
        panelController.toggle()
    }

    @objc private func showSettingsAction() {
        showSettings()
    }

    @objc private func showOnboardingAction() {
        showOnboarding()
    }

    @objc private func exportSettingsAction() {
        SettingsTransfer.export(from: model)
    }

    @objc private func importSettingsAction() {
        SettingsTransfer.importSettings(into: model)
    }

    @objc private func openPermissionAction() {
        model.requestAccessibilityPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.model.openAccessibilitySettings()
        }
    }

    private func showPermissionAlertIfNeeded() {
        guard !model.accessibilityTrusted else { return }
        guard UserDefaults.standard.bool(forKey: Self.onboardingKey) else { return }
        guard !UserDefaults.standard.bool(forKey: Self.permissionAlertSuppressedKey) else { return }
        guard !permissionAlertShownThisSession else { return }
        guard !isDebugLaunch else { return }

        permissionAlertShownThisSession = true
        model.refreshPermissions()
        guard !model.accessibilityTrusted else { return }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L("Slot 需要辅助功能权限")
        alert.informativeText = L("全局快捷键和自动粘贴需要辅助功能权限。如果应用刚更新或重新安装，请在「系统设置 → 隐私与安全性 → 辅助功能」中重新开启 Slot。未授权时仍可从菜单栏打开面板，但无法自动填入文字。")
        alert.addButton(withTitle: L("打开系统设置"))
        alert.addButton(withTitle: L("稍后"))
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = L("不再提示")

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(true, forKey: Self.permissionAlertSuppressedKey)
        }
        if response == .alertFirstButtonReturn {
            openPermissionAction()
        }
    }

    // MARK: - Windows

    func showSettings(editRequest: SlotEditRequest? = nil) {
        if let editRequest {
            model.settingsEditRequest = editRequest
        }
        panelController.hide()

        if let existing = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let initialTab = Self.argumentValue("tab").flatMap { SettingsTab(rawValue: $0) } ?? .appearance
        let root = SettingsView(model: model, initialTab: initialTab)
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1040, height: 660),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L("Slot 设置")
        window.contentView = hosting
        window.setContentSize(NSSize(width: 1040, height: 660))
        window.minSize = NSSize(width: 940, height: 600)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func showOnboarding() {
        panelController.hide()

        if let existing = onboardingWindow {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let initialPage = Self.argumentValue("page").flatMap { Int($0) } ?? 0
        let root = OnboardingView(model: model, initialPage: initialPage) { [weak self] openSettings in
            self?.finishOnboarding(openSettings: openSettings)
        }
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 520),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L("欢迎使用 Slot")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hosting
        window.setContentSize(NSSize(width: 780, height: 520))
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        onboardingWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func finishOnboarding(openSettings: Bool) {
        UserDefaults.standard.set(true, forKey: Self.onboardingKey)
        model.flushSave()

        if let window = onboardingWindow {
            onboardingWindow = nil
            window.delegate = nil
            window.close()
        }

        if openSettings {
            showSettings()
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === settingsWindow {
            settingsWindow = nil
            model.isRecordingShortcut = false
        }
        if window === onboardingWindow {
            onboardingWindow = nil
            UserDefaults.standard.set(true, forKey: Self.onboardingKey)
            model.flushSave()
        }
    }

    private static func argumentValue(_ name: String) -> String? {
        let prefix = "--\(name)="
        for argument in CommandLine.arguments where argument.hasPrefix(prefix) {
            return String(argument.dropFirst(prefix.count))
        }
        return nil
    }
}
