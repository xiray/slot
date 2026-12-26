import AppKit
import ApplicationServices
import Combine
import SwiftUI

final class AppModel: ObservableObject {
    @Published var settings: AppSettings {
        didSet {
            L10n.language = settings.language
            // Any edit made after an undo (typing, picking an icon, …) starts
            // a new branch, so a stale redo snapshot must not be replayed.
            if !isApplyingPresetUndo, oldValue.presets != settings.presets {
                redoStack.removeAll()
                updateUndoFlags()
            }
            scheduleSave()
        }
    }
    @Published var selectedIndex: Int = 0
    /// Top-level slot index of the folder currently open in the panel.
    @Published var expandedFolderIndex: Int?
    /// Keyboard/hover selection inside the expanded folder; `nil` means focus
    /// is still on the top-level folder slot.
    @Published var selectedFolderItemIndex: Int?
    /// Raw index inside the top-level folder of the second-level folder that is
    /// currently expanded, if any.
    @Published var expandedSubfolderItemIndex: Int?
    /// Keyboard/hover selection inside the expanded second-level folder.
    @Published var selectedSubfolderItemIndex: Int?
    /// Top-left position of the root grid inside the panel window. These are
    /// updated by `PanelController` when the folder card extends the window.
    @Published var panelRootOrigin: CGPoint = .zero
    @Published var folderPopupOrigin: CGPoint = .zero
    @Published var subfolderPopupOrigin: CGPoint = .zero
    @Published var activePreset: AppPreset?
    @Published var accessibilityTrusted: Bool = AXIsProcessTrusted()
    @Published var isRecordingShortcut: Bool = false
    @Published var launchAtLoginActive: Bool = LaunchAtLogin.isActive
    @Published var launchAtLoginNeedsApproval: Bool = LaunchAtLogin.needsApproval
    @Published var launchAtLoginError: String?
    /// Set by the panel's Edit action; SettingsView consumes it to jump to the
    /// matching preset tab and slot (including folder children).
    @Published var settingsEditRequest: SlotEditRequest?

    var lastExternalApp: NSRunningApplication?

    // MARK: - Preset undo / redo

    private var undoStack: [[AppPreset]] = []
    private var redoStack: [[AppPreset]] = []
    private var isApplyingPresetUndo = false
    private let maxUndoDepth = 50
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    private let storeURL: URL
    private var saveWorkItem: DispatchWorkItem?

    var globalPreset: AppPreset {
        settings.presets.first(where: { $0.isGlobal })
            ?? AppSettings.defaultGlobalPreset(language: settings.language)
    }

    var globalPresetID: UUID {
        globalPreset.id
    }

    /// Global defaults with the active preset's appearance overrides applied.
    var effectiveSettings: AppSettings {
        let current = activePreset.flatMap { active in
            settings.presets.first(where: { $0.id == active.id })
        } ?? activePreset
        return settings.resolved(for: current)
    }

    func resolvedSettings(for preset: AppPreset?) -> AppSettings {
        settings.resolved(for: preset)
    }

    private static func defaultStoreURL() -> URL {
        let supportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let directory = supportDirectory.appendingPathComponent("Slot", isDirectory: true)
        #if DEBUG
        if let overridePath = ProcessInfo.processInfo.environment["SLOT_SETTINGS_PATH"], !overridePath.isEmpty {
            return URL(fileURLWithPath: overridePath)
        }
        #endif
        return directory.appendingPathComponent("settings.json")
    }

    init(storeURL: URL? = nil) {
        self.storeURL = storeURL ?? Self.defaultStoreURL()

        var loaded: AppSettings
        if let data = try? Data(contentsOf: self.storeURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            loaded = decoded
        } else {
            loaded = AppSettings()
        }
        self.settings = AppModel.normalize(loaded)
        L10n.language = self.settings.language
    }

    // MARK: - Persistence

    private static func normalize(_ input: AppSettings) -> AppSettings {
        var settings = input
        settings.shortcut = normalizedShortcut(settings.shortcut)
        if let capture = settings.captureShortcut {
            settings.captureShortcut = normalizedShortcut(capture)
        }
        if !settings.presets.contains(where: { $0.isGlobal }) {
            settings.presets.insert(AppSettings.defaultGlobalPreset(language: settings.language), at: 0)
        }
        for index in settings.presets.indices {
            settings.presets[index].slots = settings.presets[index].slots.map {
                normalizeSlotShortcuts($0.normalized())
            }
            while settings.presets[index].slots.count < LayoutEngine.maxSlotCount {
                settings.presets[index].slots.append(SlotContent(icon: "square.dashed", text: ""))
            }
        }
        return settings
    }

    /// Re-derives shortcut labels from the physical key code so older settings
    /// that stored the Shifted character (⌘⇧? instead of ⌘⇧/) are corrected.
    private static func normalizeSlotShortcuts(_ slot: SlotContent) -> SlotContent {
        var copy = slot
        if let shortcut = copy.shortcut {
            copy.shortcut = normalizedShortcut(shortcut)
        }
        if var action = copy.action {
            action.steps = action.steps.map { normalizedShortcut($0) }
            copy.action = action
        }
        if let items = copy.folderItems {
            copy.folderItems = items.map { normalizeSlotShortcuts($0) }
        }
        return copy
    }

    private static func normalizedShortcut(_ shortcut: Shortcut) -> Shortcut {
        guard let keyCode = shortcut.keyCode,
              let label = KeyLabelResolver.label(forKeyCode: keyCode, fallback: shortcut.keyLabel),
              label != shortcut.keyLabel else { return shortcut }
        var copy = shortcut
        copy.keyLabel = label
        return copy
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.writeToDisk()
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func flushSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        writeToDisk()
    }

    // MARK: - Settings transfer

    func exportSettings(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try data.write(to: url, options: .atomic)
    }

    func importSettings(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        settings = AppModel.normalize(decoded)
        // Import replaces the whole settings file; old preset snapshots no
        // longer relate to it, and a partial "preset-only" undo would be
        // misleading, so start with a clean history.
        resetPresetUndoHistory()
    }

    private func writeToDisk() {
        do {
            let directory = storeURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(settings)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            NSLog("Slot: failed to save settings: \(error)")
        }
    }

    // MARK: - Preset undo / redo (continued)

    /// Captures the current preset list before a structural edit: drag and
    /// drop, compacting, folder/capacity changes, deleting a preset, ….
    /// Typing is intentionally not captured here because the text views keep
    /// their own undo history.
    func recordPresetUndo() {
        guard !isApplyingPresetUndo else { return }
        undoStack.append(settings.presets)
        if undoStack.count > maxUndoDepth {
            undoStack.removeFirst(undoStack.count - maxUndoDepth)
        }
        redoStack.removeAll()
        updateUndoFlags()
    }

    func undoPresetEdit() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(settings.presets)
        if redoStack.count > maxUndoDepth {
            redoStack.removeFirst(redoStack.count - maxUndoDepth)
        }
        applyPresets(previous)
    }

    func redoPresetEdit() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(settings.presets)
        if undoStack.count > maxUndoDepth {
            undoStack.removeFirst(undoStack.count - maxUndoDepth)
        }
        applyPresets(next)
    }

    func resetPresetUndoHistory() {
        undoStack.removeAll()
        redoStack.removeAll()
        updateUndoFlags()
    }

    private func applyPresets(_ presets: [AppPreset]) {
        isApplyingPresetUndo = true
        settings.presets = presets
        isApplyingPresetUndo = false
        updateUndoFlags()
    }

    private func updateUndoFlags() {
        if canUndo != !undoStack.isEmpty { canUndo = !undoStack.isEmpty }
        if canRedo != !redoStack.isEmpty { canRedo = !redoStack.isEmpty }
    }

    func presetForApp(_ bundleID: String?) -> AppPreset {
        guard let bundleID, !bundleID.isEmpty else { return globalPreset }
        if let match = settings.presets.first(where: { preset in
            guard let candidate = preset.bundleID else { return false }
            return candidate.caseInsensitiveCompare(bundleID) == .orderedSame
        }) {
            return match
        }
        return globalPreset
    }

    func presetIndex(id: UUID) -> Int? {
        settings.presets.firstIndex(where: { $0.id == id })
    }

    func binding<T>(_ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { [weak self] in
                guard let self else { return AppSettings()[keyPath: keyPath] }
                return self.settings[keyPath: keyPath]
            },
            set: { [weak self] newValue in
                self?.settings[keyPath: keyPath] = newValue
            }
        )
    }

    func presetBinding(id: UUID) -> Binding<AppPreset>? {
        guard let index = presetIndex(id: id) else { return nil }
        return Binding(
            get: { [weak self] in
                guard let self else { return AppSettings.defaultGlobalPreset(language: L10n.language) }
                if index < self.settings.presets.count {
                    return self.settings.presets[index]
                }
                return self.globalPreset
            },
            set: { [weak self] newValue in
                guard let self else { return }
                guard let currentIndex = self.settings.presets.firstIndex(where: { $0.id == id }) else { return }
                self.settings.presets[currentIndex] = newValue
            }
        )
    }

    @discardableResult
    func addAppPreset(bundleID: String, name: String) -> UUID {
        recordPresetUndo()
        // Several presets may share one app (e.g. work / support variants).
        let siblingCount = settings.presets.filter {
            $0.bundleID?.caseInsensitiveCompare(bundleID) == .orderedSame
        }.count
        let resolvedName = siblingCount == 0 ? name : "\(name) \(siblingCount + 1)"
        var newPreset = AppPreset(bundleID: bundleID, name: resolvedName, slots: globalPreset.slots)
        while newPreset.slots.count < LayoutEngine.maxSlotCount {
            newPreset.slots.append(SlotContent(icon: "square.dashed", text: ""))
        }
        settings.presets.append(newPreset)
        return newPreset.id
    }

    /// Presets selectable in the panel for an app: the app's own presets in
    /// list order, followed by the global preset.
    func presetsAvailable(for bundleID: String?) -> [AppPreset] {
        let appPresets: [AppPreset]
        if let bundleID, !bundleID.isEmpty {
            appPresets = settings.presets.filter { preset in
                guard !preset.isGlobal, let candidate = preset.bundleID else { return false }
                return candidate.caseInsensitiveCompare(bundleID) == .orderedSame
            }
        } else {
            appPresets = []
        }
        let globals = settings.presets.filter(\.isGlobal)
        return appPresets + globals
    }

    /// A leaf slot (root or folder child) that can be inserted by its own
    /// global shortcut.
    struct DirectSlotShortcut: Equatable {
        let presetID: UUID
        let path: [Int]
        let shortcut: Shortcut
    }

    func directSlotShortcuts() -> [DirectSlotShortcut] {
        var result: [DirectSlotShortcut] = []
        for preset in settings.presets {
            collectDirectSlotShortcuts(
                in: preset.slots,
                presetID: preset.id,
                prefix: [],
                into: &result
            )
        }
        return result
    }

    private func collectDirectSlotShortcuts(
        in slots: [SlotContent],
        presetID: UUID,
        prefix: [Int],
        into result: inout [DirectSlotShortcut]
    ) {
        for (index, slot) in slots.enumerated() {
            let path = prefix + [index]
            if slot.isFolder {
                if let children = slot.folderItems {
                    collectDirectSlotShortcuts(
                        in: children,
                        presetID: presetID,
                        prefix: path,
                        into: &result
                    )
                }
            } else if let shortcut = slot.shortcut {
                result.append(DirectSlotShortcut(presetID: presetID, path: path, shortcut: shortcut))
            }
        }
    }

    /// Returns the slot whose direct shortcut matches the key event. The panel
    /// and capture shortcuts always win, so a clashing slot shortcut is ignored.
    func matchDirectSlotShortcut(keyCode: UInt16, modifiers: UInt64) -> DirectSlotShortcut? {
        let masked = modifiers & Shortcut.modifierMask.rawValue
        if masked == settings.shortcut.modifiers, keyCode == settings.shortcut.keyCode {
            return nil
        }
        if let capture = settings.captureShortcut,
           masked == capture.modifiers, keyCode == capture.keyCode {
            return nil
        }
        return directSlotShortcuts().first { item in
            guard item.shortcut.keyCode == keyCode, item.shortcut.modifiers == masked else {
                return false
            }
            // A slot with only an icon / caption and no inserted text has
            // nothing to fill. Leave its shortcut unconsumed so the key
            // reaches the app underneath (e.g. VS Code's own ⌘/ toggle).
            guard let preset = settings.presets.first(where: { $0.id == item.presetID }),
                  let slot = preset.content(at: item.path) else { return false }
            if slot.isAction {
                return !(slot.action?.steps.isEmpty ?? true)
            }
            return !slot.trimmedText.isEmpty
        }
    }

    func deletePreset(id: UUID) {
        guard let index = settings.presets.firstIndex(where: { $0.id == id }) else { return }
        guard !settings.presets[index].isGlobal else { return }
        recordPresetUndo()
        settings.presets.remove(at: index)
    }

    // MARK: - Recent slots & quick capture

    /// Remembers a slot (inside its preset) as most recently used.
    func recordRecentUse(presetID: UUID, path: [Int]) {
        let existingPinned = settings.recentSlots.first {
            $0.presetID == presetID && $0.path == path
        }?.pinned ?? false
        let entry = RecentSlot(presetID: presetID, path: path, pinned: existingPinned)
        var updated = settings.recentSlots.filter {
            !($0.presetID == presetID && $0.path == path)
        }
        updated.insert(entry, at: 0)
        updated = Self.trimmedRecents(updated)
        guard updated != settings.recentSlots else { return }
        settings.recentSlots = updated
    }

    /// Pins (or unpins) a slot so it stays at the top of the recent list.
    func togglePinnedRecent(presetID: UUID, path: [Int]) {
        if let index = settings.recentSlots.firstIndex(where: {
            $0.presetID == presetID && $0.path == path
        }) {
            settings.recentSlots[index].pinned.toggle()
        } else {
            settings.recentSlots.insert(
                RecentSlot(presetID: presetID, path: path, pinned: true),
                at: 0
            )
        }
        settings.recentSlots = Self.trimmedRecents(settings.recentSlots)
    }

    func removeRecent(presetID: UUID, path: [Int]) {
        settings.recentSlots.removeAll { $0.presetID == presetID && $0.path == path }
    }

    /// Keeps up to 48 entries; when trimming, unpinned older entries go first.
    private static func trimmedRecents(_ recents: [RecentSlot]) -> [RecentSlot] {
        guard recents.count > 48 else { return recents }
        var result = recents
        var index = result.count - 1
        while result.count > 48, index >= 0 {
            if !result[index].pinned {
                result.remove(at: index)
            }
            index -= 1
        }
        return result
    }

    /// Saves captured text into the first free root slot of the matched app
    /// preset (or the global preset). Returns where it was stored, or nil when
    /// the layout has no free slot.
    @discardableResult
    func addCapturedSlot(text: String, bundleID: String?) -> (presetName: String, slotIndex: Int)? {
        let visibleSlotCount = LayoutEngine.geometry(for: settings).slotCount
        let targetIndex: Int
        if let bundleID,
           let match = settings.presets.firstIndex(where: {
               $0.bundleID?.caseInsensitiveCompare(bundleID) == .orderedSame
           }) {
            targetIndex = match
        } else {
            targetIndex = settings.presets.firstIndex(where: { $0.isGlobal }) ?? 0
        }
        guard settings.presets.indices.contains(targetIndex) else { return nil }

        let slots = settings.presets[targetIndex].slots
        // Prefer a free slot that the current layout actually shows; fall back
        // to any free root slot in the preset when the visible slots are full.
        let visibleFree = slots.indices.first(where: { index in
            index < visibleSlotCount && !slots[index].isConfigured && !slots[index].isFolder
        })
        let anyFree = slots.indices.first(where: { index in
            !slots[index].isConfigured && !slots[index].isFolder
        })
        guard let slotIndex = visibleFree ?? anyFree else { return nil }

        recordPresetUndo()
        settings.presets[targetIndex].slots[slotIndex] = SlotContent(
            icon: "text.bubble.fill",
            text: text,
            label: Self.captureLabel(from: text)
        )
        return (settings.presets[targetIndex].localizedName, slotIndex)
    }

    private static func captureLabel(from text: String) -> String {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
        return String(trimmed.prefix(12))
    }

    /// Switch the interface language. If the global preset is still an untouched
    /// default template, replace it with the matching language's default phrases.
    func applyLanguage(_ language: AppLanguage) {
        L10n.language = language
        guard settings.language != language else { return }
        var updated = settings
        if let globalIndex = updated.presets.firstIndex(where: { $0.isGlobal }),
           AppSettings.isDefaultGlobalTemplate(updated.presets[globalIndex]) {
            let existingID = updated.presets[globalIndex].id
            var replacement = AppSettings.defaultGlobalPreset(language: language)
            replacement.id = existingID
            updated.presets[globalIndex] = replacement
        }
        updated.language = language
        settings = updated
        resetPresetUndoHistory()
    }

    func layoutGeometry(for settings: AppSettings? = nil) -> LayoutGeometry {
        LayoutEngine.geometry(for: settings ?? self.settings)
    }

    func resetColors() {
        settings.slotColor = AppSettings.defaultSlotColor
        settings.highlightColor = AppSettings.defaultHighlightColor
        settings.textColor = AppSettings.defaultTextColor
    }

    // MARK: - Permissions

    func refreshPermissions() {
        let trusted = AXIsProcessTrusted()
        if trusted != accessibilityTrusted {
            accessibilityTrusted = trusted
        }
    }

    func requestAccessibilityPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshPermissions()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Launch at login

    func refreshLaunchAtLogin() {
        let active = LaunchAtLogin.isActive
        if launchAtLoginActive != active {
            launchAtLoginActive = active
        }
        let needsApproval = LaunchAtLogin.needsApproval
        if launchAtLoginNeedsApproval != needsApproval {
            launchAtLoginNeedsApproval = needsApproval
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLogin.setEnabled(enabled)
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = error.localizedDescription
        }
        refreshLaunchAtLogin()
    }

    func openLoginItemsSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
