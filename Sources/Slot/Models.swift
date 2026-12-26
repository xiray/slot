import AppKit
import CoreGraphics
import SwiftUI

// MARK: - Layout

enum LayoutShape: String, Codable, CaseIterable, Identifiable {
    case rectangle
    case circle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rectangle: return L("矩形")
        case .circle: return L("圆形")
        }
    }
}

struct RGBA: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double

    init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(hex: UInt32, alpha: Double = 1) {
        self.r = Double((hex >> 16) & 0xFF) / 255.0
        self.g = Double((hex >> 8) & 0xFF) / 255.0
        self.b = Double(hex & 0xFF) / 255.0
        self.a = alpha
    }

    var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    var nsColor: NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    static func from(_ color: Color) -> RGBA {
        let converted = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        return RGBA(
            r: Double(converted.redComponent),
            g: Double(converted.greenComponent),
            b: Double(converted.blueComponent),
            a: Double(converted.alphaComponent)
        )
    }
}

/// Optional key sent to the target app right after a slot's text is pasted.
enum PostInsertAction: String, Codable, CaseIterable, Identifiable {
    case none
    case tab
    case returnKey
    case downArrow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return L("无")
        case .tab: return "Tab"
        case .returnKey: return "Return"
        case .downArrow: return "↓"
        }
    }
}

/// A macro-like key action: one or more key chords sent to the target app.
/// Each step reuses `Shortcut`; steps with a `nil` keyCode are ignored when
/// sending.
struct KeyAction: Codable, Equatable {
    var steps: [Shortcut]

    var isEmpty: Bool { steps.isEmpty }

    var displayString: String {
        steps.map(\.displayString).joined(separator: " → ")
    }
}

struct SlotContent: Codable, Equatable {
    var icon: String
    var text: String
    /// Optional short caption shown on the icon in the panel.
    var label: String
    /// A non-nil array marks this slot as a folder. Folders can be nested up to
    /// `maxFolderDepth` levels and hold up to `maxFolderCapacity` children.
    var folderItems: [SlotContent]?
    /// Number of editable children in a folder (1...16). `nil` means the
    /// default 16 so files written before configurable folders stay small.
    var folderCapacity: Int?
    /// Columns used when the folder is displayed. Rows are derived from the
    /// number of visible children. `nil` means the default 4 columns.
    var folderColumns: Int?
    /// Key pressed in the target app right after pasting this slot's text.
    /// Missing in older settings files and treated as `.none`.
    var postInsert: PostInsertAction
    /// Optional global shortcut that inserts this slot directly, without
    /// opening the panel. Missing in older settings files.
    var shortcut: Shortcut?
    /// Non-nil marks this slot as a key action instead of text. An empty
    /// `steps` list is allowed while the user is still recording.
    var action: KeyAction?

    static let maxFolderCapacity = 16
    static let maxFolderColumns = 4
    static let defaultFolderCapacity = 16
    static let defaultFolderColumns = 4
    /// Number of folder levels allowed in a nested tree. A top-level folder is
    /// level 1; a folder inside it is level 2 and may hold ordinary slots only.
    static let maxFolderDepth = 2
    static let empty = SlotContent(icon: "square.dashed", text: "")

    init(
        icon: String = "circle.fill",
        text: String = "",
        label: String = "",
        folderItems: [SlotContent]? = nil,
        folderCapacity: Int? = nil,
        folderColumns: Int? = nil,
        postInsert: PostInsertAction = .none,
        shortcut: Shortcut? = nil,
        action: KeyAction? = nil
    ) {
        self.icon = icon
        self.text = text
        self.label = label
        self.folderItems = folderItems
        self.folderCapacity = folderCapacity
        self.folderColumns = folderColumns
        self.postInsert = postInsert
        self.shortcut = shortcut
        self.action = action
    }

    private enum CodingKeys: String, CodingKey {
        case icon, text, label, folderItems, folderCapacity, folderColumns, postInsert, shortcut, action
    }

    /// Custom decoding keeps settings written by versions before icon labels
    /// and folders existed valid. Folders nested deeper than `maxFolderDepth`
    /// are flattened so the in-memory tree always respects the depth limit.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? "circle.fill"
        self.text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        self.label = try container.decodeIfPresent(String.self, forKey: .label) ?? ""
        self.folderCapacity = try container.decodeIfPresent(Int.self, forKey: .folderCapacity)
        self.folderColumns = try container.decodeIfPresent(Int.self, forKey: .folderColumns)
        self.postInsert = try container.decodeIfPresent(PostInsertAction.self, forKey: .postInsert) ?? .none
        self.shortcut = try container.decodeIfPresent(Shortcut.self, forKey: .shortcut)
        self.action = try container.decodeIfPresent(KeyAction.self, forKey: .action)
        if let items = try container.decodeIfPresent([SlotContent].self, forKey: .folderItems) {
            self.folderItems = Array(items.prefix(SlotContent.maxFolderCapacity)).map {
                $0.normalized(remainingFolderLevels: SlotContent.maxFolderDepth - 1)
            }
        } else {
            self.folderItems = nil
            self.folderCapacity = nil
            self.folderColumns = nil
        }
    }

    var trimmedIcon: String {
        icon.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedLabel: String {
        label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isFolder: Bool { folderItems != nil }

    /// True when the slot sends a key sequence instead of inserting text.
    var isAction: Bool { action != nil }

    var effectiveFolderCapacity: Int {
        min(max(folderCapacity ?? Self.defaultFolderCapacity, 1), Self.maxFolderCapacity)
    }

    var effectiveFolderColumns: Int {
        let capacity = effectiveFolderCapacity
        return min(max(folderColumns ?? Self.defaultFolderColumns, 1), min(Self.maxFolderColumns, capacity))
    }

    /// True when a normal slot has user-provided content or a non-placeholder
    /// icon. Folders always count as configured so an empty folder stays in the
    /// root preset while its unused children are hidden.
    var isConfigured: Bool {
        if isFolder { return true }
        if isAction { return true }
        if !trimmedLabel.isEmpty || !trimmedText.isEmpty { return true }
        let value = trimmedIcon
        return !value.isEmpty && value != "square.dashed" && value != "circle.fill"
    }

    /// Raw indexes and contents of folder children that should be shown in the
    /// panel. Unused placeholders are removed and the remaining children are
    /// packed into the folder's configured column count.
    var visibleFolderEntries: [(index: Int, item: SlotContent)] {
        (folderItems ?? []).enumerated().compactMap { index, item in
            item.isConfigured ? (index, item) : nil
        }
    }

    var visibleFolderItems: [SlotContent] {
        visibleFolderEntries.map(\.item)
    }

    var visibleFolderIndices: [Int] {
        visibleFolderEntries.map(\.index)
    }

    /// A normalized copy whose folder tree is clamped to `remainingFolderLevels`
    /// folder levels. Passing 0 strips this node's folder marker while keeping
    /// its icon, label, and text.
    func normalized(remainingFolderLevels: Int = maxFolderDepth) -> SlotContent {
        var copy = self
        if let items = folderItems {
            guard remainingFolderLevels > 0 else {
                copy.folderItems = nil
                copy.folderCapacity = nil
                copy.folderColumns = nil
                return copy
            }
            let capacity = effectiveFolderCapacity
            let columns = effectiveFolderColumns
            var normalizedItems = Array(items.prefix(capacity)).map { item in
                item.normalized(remainingFolderLevels: remainingFolderLevels - 1)
            }
            while normalizedItems.count < capacity {
                normalizedItems.append(SlotContent.empty)
            }
            copy.folderItems = normalizedItems
            copy.folderCapacity = capacity
            copy.folderColumns = columns
        } else {
            copy.folderCapacity = nil
            copy.folderColumns = nil
        }
        return copy
    }

    /// Return the descendant at a path relative to this content, where an empty
    /// path is the receiver and each element indexes `folderItems`.
    func content(atRelativePath path: [Int]) -> SlotContent? {
        guard let first = path.first else { return self }
        guard let items = folderItems, items.indices.contains(first) else { return nil }
        return items[first].content(atRelativePath: Array(path.dropFirst()))
    }

    /// Replace the descendant at a relative path. Returns false when the path
    /// does not exist; parent folders keep their existing arrays in place.
    @discardableResult
    mutating func setContent(_ value: SlotContent, atRelativePath path: [Int]) -> Bool {
        guard let first = path.first else {
            self = value
            return true
        }
        guard var items = folderItems, items.indices.contains(first) else { return false }
        guard items[first].setContent(value, atRelativePath: Array(path.dropFirst())) else { return false }
        folderItems = items
        return true
    }

    var iconIsEmoji: Bool {
        let value = trimmedIcon
        guard !value.isEmpty else { return false }
        return value.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value > 0x1F000 }
    }
}

// MARK: - Shortcut

struct Shortcut: Codable, Equatable {
    /// `nil` means the shortcut consists of modifier keys only (the default ⌃⇧).
    var keyCode: UInt16?
    /// Raw value of `CGEventFlags`, already masked to ⌃⌥⇧⌘.
    var modifiers: UInt64
    var keyLabel: String?

    static let modifierMask: CGEventFlags = [.maskControl, .maskShift, .maskAlternate, .maskCommand]
    static let defaultShortcut = Shortcut(
        keyCode: nil,
        modifiers: CGEventFlags.maskControl.rawValue | CGEventFlags.maskShift.rawValue,
        keyLabel: nil
    )

    init(keyCode: UInt16?, modifiers: UInt64, keyLabel: String?) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        keyCode = try container.decodeIfPresent(UInt16.self, forKey: .keyCode)
        modifiers = try container.decodeIfPresent(UInt64.self, forKey: .modifiers) ?? Shortcut.defaultShortcut.modifiers
        keyLabel = try container.decodeIfPresent(String.self, forKey: .keyLabel)
    }

    var flagValue: CGEventFlags {
        CGEventFlags(rawValue: modifiers)
    }

    var modifierSymbols: [String] {
        var result: [String] = []
        if flagValue.contains(.maskControl) { result.append("⌃") }
        if flagValue.contains(.maskAlternate) { result.append("⌥") }
        if flagValue.contains(.maskShift) { result.append("⇧") }
        if flagValue.contains(.maskCommand) { result.append("⌘") }
        return result
    }

    var parts: [String] {
        var result = modifierSymbols
        if let keyLabel, !keyLabel.isEmpty {
            result.append(keyLabel)
        }
        return result
    }

    var displayString: String {
        parts.joined()
    }

    func matchesModifiers(_ flags: CGEventFlags) -> Bool {
        flags.intersection(Shortcut.modifierMask).rawValue == modifiers
    }

    func matchesModifiers(_ flags: NSEvent.ModifierFlags) -> Bool {
        Shortcut.cgFlags(from: flags).rawValue == modifiers
    }

    static func cgFlags(from flags: NSEvent.ModifierFlags) -> CGEventFlags {
        var result: CGEventFlags = []
        if flags.contains(.control) { result.insert(.maskControl) }
        if flags.contains(.option) { result.insert(.maskAlternate) }
        if flags.contains(.shift) { result.insert(.maskShift) }
        if flags.contains(.command) { result.insert(.maskCommand) }
        return result
    }
}

/// Maps a physical key code to the label of its unshifted key on the current
/// keyboard layout. This keeps shortcuts such as ⌘⇧/ displaying as “⌘⇧/”
/// instead of the shifted character “?”.
enum KeyLabelResolver {
    static func label(for event: NSEvent) -> String {
        switch event.keyCode {
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 51: return "Delete"
        case 53: return "Esc"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        case 105: return "F13"
        case 107: return "F14"
        case 113: return "F15"
        case 106: return "F16"
        case 64: return "F17"
        case 79: return "F18"
        case 80: return "F19"
        case 90: return "F20"
        default:
            // `characters(byApplyingModifiers: [])` ignores Shift as well, so
            // ⇧/ yields “/” rather than “?”. Fall back to the event's own
            // characters when the layout has no plain mapping.
            if let characters = event.characters(byApplyingModifiers: []), !characters.isEmpty,
               characters.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) {
                return characters.uppercased()
            }
            if let characters = event.charactersIgnoringModifiers?.uppercased(), !characters.isEmpty,
               characters.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) {
                return characters
            }
            return "Key\(event.keyCode)"
        }
    }

    /// Resolves the label for a stored key code using the current layout.
    static func label(forKeyCode keyCode: UInt16, fallback: String? = nil) -> String? {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let cgEvent = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let event = NSEvent(cgEvent: cgEvent) else { return fallback }
        return label(for: event)
    }
}

// MARK: - Presets & Settings

/// Per-preset overrides for layout, colors, and size. Any `nil` field follows
/// the global default in `AppSettings`.
struct PresetAppearance: Codable, Equatable {
    var shape: LayoutShape?
    var rectSize: Int?
    var circleCount: Int?
    var slotColor: RGBA?
    var highlightColor: RGBA?
    var textColor: RGBA?
    var panelScale: Double?
    var folderScale: Double?

    var isEmpty: Bool {
        shape == nil && rectSize == nil && circleCount == nil
            && slotColor == nil && highlightColor == nil && textColor == nil
            && panelScale == nil && folderScale == nil
    }
}

struct AppPreset: Codable, Identifiable, Equatable {
    var id: UUID
    /// `nil` for the global preset.
    var bundleID: String?
    var name: String
    var slots: [SlotContent]
    /// Optional layout / color / size overrides for this preset.
    var appearance: PresetAppearance?

    init(
        id: UUID = UUID(),
        bundleID: String? = nil,
        name: String,
        slots: [SlotContent],
        appearance: PresetAppearance? = nil
    ) {
        self.id = id
        self.bundleID = bundleID
        self.name = name
        self.slots = slots
        self.appearance = appearance
    }

    var isGlobal: Bool { bundleID == nil }

    var localizedName: String {
        isGlobal ? L("全局预设") : name
    }
}

/// Recently used slot inside one preset, stored most-recent-first.
struct RecentSlot: Codable, Equatable {
    var presetID: UUID
    var path: [Int]
    var pinned: Bool

    init(presetID: UUID, path: [Int], pinned: Bool = false) {
        self.presetID = presetID
        self.path = path
        self.pinned = pinned
    }

    private enum CodingKeys: String, CodingKey {
        case presetID, path, pinned
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        presetID = try container.decode(UUID.self, forKey: .presetID)
        path = try container.decode([Int].self, forKey: .path)
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }
}

/// One-shot request to open the preset editor on a specific slot (used by the
/// panel's Edit action).
struct SlotEditRequest: Identifiable, Equatable {
    let id = UUID()
    let presetID: UUID
    let path: [Int]
}

struct AppSettings: Codable {
    var shape: LayoutShape
    /// 1...4
    var rectSize: Int
    /// 0...9 outer preset slots; the center close button is always present.
    var circleCount: Int
    var slotColor: RGBA
    var highlightColor: RGBA
    var textColor: RGBA
    /// Visual scale of the floating panel (1.0 is the default size).
    var panelScale: Double
    /// Visual scale of the expanded folder card, independent of the root panel.
    /// When missing in an older settings file it inherits `panelScale`.
    var folderScale: Double
    var language: AppLanguage
    var shortcut: Shortcut
    var presets: [AppPreset]
    /// Restore whatever was on the clipboard after an auto-paste so picking a
    /// slot does not leave its text behind on the clipboard. On by default.
    var restoreClipboard: Bool
    /// Optional global shortcut that saves the selected text (or clipboard
    /// text) into the current preset as a new slot.
    var captureShortcut: Shortcut?
    /// Most recently inserted slots, newest first. Entries that no longer
    /// resolve to a usable slot are ignored by the panel.
    var recentSlots: [RecentSlot]

    enum CodingKeys: String, CodingKey {
        case shape, rectSize, circleCount, slotColor, highlightColor, textColor, panelScale, folderScale, language, shortcut, presets, restoreClipboard, captureShortcut, recentSlots
    }

    init() {
        self.shape = .circle
        self.rectSize = 3
        self.circleCount = 8
        self.slotColor = AppSettings.defaultSlotColor
        self.highlightColor = AppSettings.defaultHighlightColor
        self.textColor = AppSettings.defaultTextColor
        self.panelScale = 1.0
        self.folderScale = 1.0
        self.language = AppLanguage.systemDefault
        self.shortcut = .defaultShortcut
        self.presets = [AppSettings.defaultGlobalPreset(language: AppLanguage.systemDefault)]
        self.restoreClipboard = true
        self.captureShortcut = nil
        self.recentSlots = []
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let shape = try container.decodeIfPresent(LayoutShape.self, forKey: .shape) ?? .circle
        self.shape = shape
        self.rectSize = min(max(try container.decodeIfPresent(Int.self, forKey: .rectSize) ?? 3, 1), 4)
        self.circleCount = min(max(try container.decodeIfPresent(Int.self, forKey: .circleCount) ?? 8, 0), 9)
        self.slotColor = try container.decodeIfPresent(RGBA.self, forKey: .slotColor) ?? AppSettings.defaultSlotColor
        self.highlightColor = try container.decodeIfPresent(RGBA.self, forKey: .highlightColor) ?? AppSettings.defaultHighlightColor
        self.textColor = try container.decodeIfPresent(RGBA.self, forKey: .textColor) ?? AppSettings.defaultTextColor
        let panelScale = min(max(try container.decodeIfPresent(Double.self, forKey: .panelScale) ?? 1.0, 0.6), 1.5)
        self.panelScale = panelScale
        self.folderScale = min(max(try container.decodeIfPresent(Double.self, forKey: .folderScale) ?? panelScale, 0.6), 1.5)
        self.language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .chinese
        self.shortcut = try container.decodeIfPresent(Shortcut.self, forKey: .shortcut) ?? .defaultShortcut
        self.presets = try container.decodeIfPresent([AppPreset].self, forKey: .presets)
            ?? [AppSettings.defaultGlobalPreset(language: self.language)]
        self.restoreClipboard = try container.decodeIfPresent(Bool.self, forKey: .restoreClipboard) ?? true
        self.captureShortcut = try container.decodeIfPresent(Shortcut.self, forKey: .captureShortcut)
        self.recentSlots = try container.decodeIfPresent([RecentSlot].self, forKey: .recentSlots) ?? []
    }

    static let defaultSlotColor = RGBA(hex: 0xF4F4F6, alpha: 0.96)
    static let defaultHighlightColor = RGBA(hex: 0x4C7DFF, alpha: 1.0)
    static let defaultTextColor = RGBA(hex: 0x161618, alpha: 1.0)

    static func defaultPhrases(for language: AppLanguage) -> [(String, String)] {
        switch language {
        case .chinese:
            return [
                ("hand.thumbsup.fill", "好的"),
                ("checkmark.circle.fill", "收到"),
                ("heart.fill", "谢谢"),
                ("clock.fill", "稍等"),
                ("bubble.left.fill", "在吗"),
                ("hand.raised.fill", "不好意思"),
                ("bolt.fill", "马上处理"),
                ("moon.stars.fill", "晚安"),
                ("face.smiling.fill", "哈哈哈"),
                ("star.fill", "辛苦了"),
                ("paperplane.fill", "发你了"),
                ("calendar", "稍后联系"),
                ("exclamationmark.bubble.fill", "怎么回事？"),
                ("questionmark.circle.fill", "方便吗？"),
                ("envelope.fill", "已发送"),
                ("flag.fill", "我到了")
            ]
        case .english:
            return [
                ("hand.thumbsup.fill", "Sounds good"),
                ("checkmark.circle.fill", "Got it"),
                ("heart.fill", "Thanks"),
                ("clock.fill", "One moment"),
                ("bubble.left.fill", "You there?"),
                ("hand.raised.fill", "Sorry about that"),
                ("bolt.fill", "On it"),
                ("moon.stars.fill", "Good night"),
                ("face.smiling.fill", "Haha"),
                ("star.fill", "Great job"),
                ("paperplane.fill", "Sent"),
                ("calendar", "Talk later"),
                ("exclamationmark.bubble.fill", "What happened?"),
                ("questionmark.circle.fill", "Is now okay?"),
                ("envelope.fill", "Delivered"),
                ("flag.fill", "I'm here")
            ]
        }
    }

    static func defaultGlobalPreset(language: AppLanguage) -> AppPreset {
        var slots = defaultPhrases(for: language).map { SlotContent(icon: $0.0, text: $0.1) }
        while slots.count < LayoutEngine.maxSlotCount {
            slots.append(SlotContent(icon: "square.dashed", text: ""))
        }
        return AppPreset(
            bundleID: nil,
            name: language == .english ? "Global Preset" : "全局预设",
            slots: slots
        )
    }

    /// True if the preset is still the untouched default template for either language.
    static func isDefaultGlobalTemplate(_ preset: AppPreset) -> Bool {
        guard preset.isGlobal else { return false }
        let templates: [[SlotContent]] = [
            defaultPhrases(for: .chinese).map { SlotContent(icon: $0.0, text: $0.1) },
            defaultPhrases(for: .english).map { SlotContent(icon: $0.0, text: $0.1) }
        ]
        for template in templates {
            if preset.slots.count >= template.count &&
                Array(preset.slots.prefix(template.count)) == template {
                return true
            }
        }
        return false
    }
}

extension AppSettings {
    /// Returns a copy of these global settings with the preset's appearance
    /// overrides applied. Range limits are re-clamped here so imported files
    /// can never produce an invalid layout.
    func resolved(for preset: AppPreset?) -> AppSettings {
        guard let appearance = preset?.appearance, !appearance.isEmpty else { return self }
        var copy = self
        if let shape = appearance.shape {
            copy.shape = shape
        }
        if let rectSize = appearance.rectSize {
            copy.rectSize = min(max(rectSize, 1), 4)
        }
        if let circleCount = appearance.circleCount {
            copy.circleCount = min(max(circleCount, 0), 9)
        }
        if let slotColor = appearance.slotColor {
            copy.slotColor = slotColor
        }
        if let highlightColor = appearance.highlightColor {
            copy.highlightColor = highlightColor
        }
        if let textColor = appearance.textColor {
            copy.textColor = textColor
        }
        if let panelScale = appearance.panelScale {
            copy.panelScale = min(
                max(panelScale, LayoutEngine.panelScaleRange.lowerBound),
                LayoutEngine.panelScaleRange.upperBound
            )
        }
        if let folderScale = appearance.folderScale {
            copy.folderScale = min(
                max(folderScale, LayoutEngine.folderScaleRange.lowerBound),
                LayoutEngine.folderScaleRange.upperBound
            )
        }
        return copy
    }
}

// MARK: - Layout geometry

struct LayoutGeometry {
    let shape: LayoutShape
    let rectSize: Int
    let circleCount: Int
    let cellSize: CGFloat
    let areaSize: CGSize
    /// Positions of the editable preset slots.
    let centers: [CGPoint]
    let numberKeys: [String?]

    var slotCount: Int { centers.count }

    func defaultSelectedIndex() -> Int {
        switch shape {
        case .circle:
            return 0
        case .rectangle:
            if rectSize % 2 == 1 {
                return rectSize * rectSize / 2
            }
            let row = max(0, rectSize / 2 - 1)
            let col = max(0, rectSize / 2 - 1)
            return row * rectSize + col
        }
    }
}

enum LayoutEngine {
    static let maxSlotCount = 16
    static let panelCellSize: CGFloat = 56
    static let panelGap: CGFloat = 9
    static let folderCellSize: CGFloat = 42
    static let folderGap: CGFloat = 8

    static let panelScaleRange: ClosedRange<Double> = 0.6...1.5
    static let folderScaleRange: ClosedRange<Double> = 0.6...1.5

    static func geometry(for settings: AppSettings, cellSize: CGFloat? = nil, gap: CGFloat? = nil) -> LayoutGeometry {
        let scale = CGFloat(min(max(settings.panelScale, panelScaleRange.lowerBound), panelScaleRange.upperBound))
        let resolvedCell = cellSize ?? panelCellSize * scale
        let resolvedGap = gap ?? panelGap * scale
        return geometry(
            shape: settings.shape,
            rectSize: settings.rectSize,
            circleCount: settings.circleCount,
            cellSize: resolvedCell,
            gap: resolvedGap
        )
    }

    /// Geometry for a flat grid with an arbitrary count of cells and columns.
    /// Rows are derived from `ceil(capacity / columns)`.
    static func folderGridGeometry(capacity: Int, columns: Int, cellSize: CGFloat, gap: CGFloat) -> LayoutGeometry {
        let count = min(max(capacity, 1), SlotContent.maxFolderCapacity)
        let columnCount = min(max(columns, 1), min(SlotContent.maxFolderColumns, count))
        let rowCount = (count + columnCount - 1) / columnCount
        let width = CGFloat(columnCount) * cellSize + CGFloat(columnCount - 1) * gap
        let height = CGFloat(rowCount) * cellSize + CGFloat(rowCount - 1) * gap
        var centers: [CGPoint] = []
        centers.reserveCapacity(count)
        for index in 0..<count {
            let row = index / columnCount
            let column = index % columnCount
            centers.append(
                CGPoint(
                    x: CGFloat(column) * (cellSize + gap) + cellSize / 2,
                    y: CGFloat(row) * (cellSize + gap) + cellSize / 2
                )
            )
        }
        return LayoutGeometry(
            shape: .rectangle,
            rectSize: columnCount,
            circleCount: 0,
            cellSize: cellSize,
            areaSize: CGSize(width: width, height: height),
            centers: centers,
            numberKeys: Array(repeating: nil, count: count)
        )
    }

    /// Geometry of the children visible in the panel, after empty placeholders
    /// are removed and the remaining children are packed into the folder's
    /// configured column count.
    static func folderVisibleGeometry(for folder: SlotContent, settings: AppSettings) -> LayoutGeometry? {
        let visibleCount = folder.visibleFolderItems.count
        guard visibleCount > 0 else { return nil }
        let scale = CGFloat(min(max(settings.folderScale, folderScaleRange.lowerBound), folderScaleRange.upperBound))
        return folderGridGeometry(
            capacity: visibleCount,
            columns: folder.effectiveFolderColumns,
            cellSize: folderCellSize * scale,
            gap: folderGap * scale
        )
    }

    /// Geometry of every editable slot (including empty placeholders) shown in
    /// the settings preview.
    static func folderEditorGeometry(
        for folder: SlotContent,
        cellSize: CGFloat = 30,
        gap: CGFloat = 5
    ) -> LayoutGeometry {
        folderGridGeometry(
            capacity: folder.effectiveFolderCapacity,
            columns: folder.effectiveFolderColumns,
            cellSize: cellSize,
            gap: gap
        )
    }

    static func geometry(shape: LayoutShape, rectSize: Int, circleCount: Int, cellSize: CGFloat, gap: CGFloat) -> LayoutGeometry {
        let n = min(max(rectSize, 1), 4)
        let outer = min(max(circleCount, 0), 9)

        switch shape {
        case .rectangle:
            let total = n * n
            let side = CGFloat(n) * cellSize + CGFloat(n - 1) * gap
            var centers: [CGPoint] = []
            centers.reserveCapacity(total)
            for row in 0..<n {
                for col in 0..<n {
                    centers.append(
                        CGPoint(
                            x: CGFloat(col) * (cellSize + gap) + cellSize / 2,
                            y: CGFloat(row) * (cellSize + gap) + cellSize / 2
                        )
                    )
                }
            }
            return LayoutGeometry(
                shape: shape,
                rectSize: n,
                circleCount: outer,
                cellSize: cellSize,
                areaSize: CGSize(width: side, height: side),
                centers: centers,
                numberKeys: rectangleNumberKeys(size: n)
            )

        case .circle:
            let total = outer + 1
            let area: CGFloat
            let radius: CGFloat
            if outer == 0 {
                area = cellSize
                radius = 0
            } else {
                let required: CGFloat
                if outer == 1 {
                    required = cellSize + gap
                } else {
                    required = max(cellSize + gap, (cellSize + gap) / (2 * sin(CGFloat.pi / CGFloat(outer))))
                }
                radius = required
                area = radius * 2 + cellSize
            }
            let centerPoint = CGPoint(x: area / 2, y: area / 2)
            var centers: [CGPoint] = [centerPoint]
            centers.reserveCapacity(total)
            if outer > 0 {
                for i in 0..<outer {
                    let angle = (-90.0 + Double(i) * 360.0 / Double(outer)) * Double.pi / 180.0
                    centers.append(
                        CGPoint(
                            x: centerPoint.x + radius * CGFloat(cos(angle)),
                            y: centerPoint.y + radius * CGFloat(sin(angle))
                        )
                    )
                }
            }
            return LayoutGeometry(
                shape: shape,
                rectSize: n,
                circleCount: outer,
                cellSize: cellSize,
                areaSize: CGSize(width: area, height: area),
                centers: centers,
                numberKeys: circleNumberKeys(outer: outer)
            )
        }
    }

    private static func rectangleNumberKeys(size: Int) -> [String?] {
        let total = size * size
        guard total <= 10 else {
            return Array(repeating: nil, count: total)
        }
        if size == 3 {
            // Matches a numeric keypad:
            // 7 8 9
            // 4 5 6
            // 1 2 3
            return ["7", "8", "9", "4", "5", "6", "1", "2", "3"]
        }
        return (1...total).map { String($0) }
    }

    private static func circleNumberKeys(outer: Int) -> [String?] {
        let total = outer + 1
        var keys = Array<String?>(repeating: nil, count: total)
        keys[0] = "5"
        guard outer > 0 else { return keys }
        if outer <= 8 {
            let directionKeys = ["8", "9", "6", "3", "2", "1", "4", "7"]
            let directionAngles: [Double] = [-90, -45, 0, 45, 90, 135, 180, 225]
            var used = Set<Int>()
            for i in 0..<outer {
                let angle = -90.0 + Double(i) * 360.0 / Double(outer)
                var bestIndex = -1
                var bestDifference = Double.greatestFiniteMagnitude
                for j in 0..<8 where !used.contains(j) {
                    var difference = abs(angle - directionAngles[j]).truncatingRemainder(dividingBy: 360)
                    if difference > 180 { difference = 360 - difference }
                    if difference < bestDifference {
                        bestDifference = difference
                        bestIndex = j
                    }
                }
                guard bestIndex >= 0 else { continue }
                used.insert(bestIndex)
                keys[i + 1] = directionKeys[bestIndex]
            }
        } else if outer == 9 {
            let order = ["8", "9", "6", "3", "2", "1", "4", "7", "0"]
            for i in 0..<9 {
                keys[i + 1] = order[i]
            }
        }
        return keys
    }
}

// MARK: - Panel metrics

enum PanelMetrics {
    static let shadowPadding: CGFloat = 22
    static let folderGap: CGFloat = 12
    static let folderPadding: CGFloat = 14
    static let folderHeaderHeight: CGFloat = 26
    static let folderHeaderSpacing: CGFloat = 6
    static let folderScreenMargin: CGFloat = 8

    static func windowSize(for geometry: LayoutGeometry) -> CGSize {
        let padding = max(shadowPadding, geometry.cellSize * 0.40)
        return CGSize(width: geometry.areaSize.width + padding * 2, height: geometry.areaSize.height + padding * 2)
    }

    static func folderScale(for settings: AppSettings) -> CGFloat {
        CGFloat(min(max(settings.folderScale, LayoutEngine.folderScaleRange.lowerBound), LayoutEngine.folderScaleRange.upperBound))
    }

    static func folderPopupSize(for settings: AppSettings, folder: SlotContent) -> CGSize {
        let area = LayoutEngine.folderVisibleGeometry(for: folder, settings: settings)?.areaSize ?? .zero
        let scale = folderScale(for: settings)
        let horizontalPadding = folderPadding * 2 * scale
        let verticalChrome = (folderPadding * 2 + folderHeaderHeight + folderHeaderSpacing) * scale
        return CGSize(
            width: area.width + horizontalPadding,
            height: area.height + verticalChrome
        )
    }

}

/// Screen placement of the root panel plus an optional expanded folder.
/// `rootOrigin` and `popupOrigin` are top-left coordinates inside the window,
/// ready to be used directly by the SwiftUI `topLeading` layout.
struct PanelPresentation: Equatable {
    let windowFrame: NSRect
    let rootOrigin: CGPoint
    let popupOrigin: CGPoint?
    let popupSize: CGSize?
    var subfolderPopupOrigin: CGPoint? = nil
    var subfolderPopupSize: CGSize? = nil
}

extension PanelMetrics {
    private enum PopupSide {
        case left, right, above, below
    }

    /// Place the folder card next to the folder cell itself, on the side facing
    /// away from the root center. The card is clamped to the screen; if no
    /// outside space is available it falls back to a nearby overlay.
    static func presentation(
        rootFrame: NSRect,
        rootGeometry: LayoutGeometry,
        folderIndex: Int?,
        popupSize: CGSize?,
        visibleFrame: NSRect,
        subfolderIndex: Int? = nil,
        subfolderSize: CGSize? = nil,
        subfolderAnchorInPopup: CGRect? = nil
    ) -> PanelPresentation {
        guard let folderIndex,
              let popupSize,
              rootGeometry.centers.indices.contains(folderIndex) else {
            return PanelPresentation(
                windowFrame: rootFrame,
                rootOrigin: .zero,
                popupOrigin: nil,
                popupSize: nil
            )
        }

        let center = rootGeometry.centers[folderIndex]
        // `centers` are relative to the layout area, which is centered inside
        // the root window's shadow padding. Convert into the root window frame.
        let areaInsetX = (rootFrame.width - rootGeometry.areaSize.width) / 2
        let areaInsetY = (rootFrame.height - rootGeometry.areaSize.height) / 2
        let folderRect = NSRect(
            x: rootFrame.minX + areaInsetX + center.x - rootGeometry.cellSize / 2,
            y: rootFrame.maxY - areaInsetY - center.y - rootGeometry.cellSize / 2,
            width: rootGeometry.cellSize,
            height: rootGeometry.cellSize
        )
        let popupRect = anchoredPopupRect(
            folderRect: folderRect,
            rootFrame: rootFrame,
            popupSize: popupSize,
            visibleFrame: visibleFrame
        )
        var subfolderRect: NSRect?
        if subfolderIndex != nil, let subfolderSize, let subfolderAnchorInPopup {
            let anchorRect = NSRect(
                x: popupRect.minX + subfolderAnchorInPopup.minX,
                y: popupRect.maxY - subfolderAnchorInPopup.maxY,
                width: subfolderAnchorInPopup.width,
                height: subfolderAnchorInPopup.height
            )
            let occupied = rootFrame.union(popupRect)
            subfolderRect = anchoredPopupRect(
                folderRect: anchorRect,
                rootFrame: occupied,
                popupSize: subfolderSize,
                visibleFrame: visibleFrame,
                avoiding: occupied
            )
        }
        var union = rootFrame.union(popupRect)
        if let subfolderRect {
            union = union.union(subfolderRect)
        }
        return PanelPresentation(
            windowFrame: union,
            rootOrigin: CGPoint(
                x: rootFrame.minX - union.minX,
                y: union.maxY - rootFrame.maxY
            ),
            popupOrigin: CGPoint(
                x: popupRect.minX - union.minX,
                y: union.maxY - popupRect.maxY
            ),
            popupSize: popupSize,
            subfolderPopupOrigin: subfolderRect.map {
                CGPoint(x: $0.minX - union.minX, y: union.maxY - $0.maxY)
            },
            subfolderPopupSize: subfolderRect?.size
        )
    }

    /// Cell rectangle of a folder child in the popup card's own top-leading
    /// SwiftUI coordinates. Used to anchor a second-level folder card.
    static func folderPopupAnchorRect(
        for folder: SlotContent,
        rawItemIndex: Int,
        settings: AppSettings
    ) -> CGRect? {
        guard let geometry = LayoutEngine.folderVisibleGeometry(for: folder, settings: settings),
              let visibleIndex = folder.visibleFolderIndices.firstIndex(of: rawItemIndex),
              geometry.centers.indices.contains(visibleIndex) else { return nil }
        let scale = folderScale(for: settings)
        let horizontalInset = folderPadding * scale
        let topInset = (folderPadding + folderHeaderHeight + folderHeaderSpacing) * scale
        let center = geometry.centers[visibleIndex]
        return CGRect(
            x: horizontalInset + center.x - geometry.cellSize / 2,
            y: topInset + center.y - geometry.cellSize / 2,
            width: geometry.cellSize,
            height: geometry.cellSize
        )
    }

    private static func anchoredPopupRect(
        folderRect: NSRect,
        rootFrame: NSRect,
        popupSize: CGSize,
        visibleFrame: NSRect,
        avoiding: NSRect? = nil
    ) -> NSRect {
        let bounds = visibleFrame.insetBy(dx: folderScreenMargin, dy: folderScreenMargin)
        let width = popupSize.width
        let height = popupSize.height
        let dx = folderRect.midX - rootFrame.midX
        // Settings geometry uses a top-down Y axis; AppKit frames are bottom-up.
        let dyDown = rootFrame.midY - folderRect.midY
        let isCentered = abs(dx) < 0.5 && abs(dyDown) < 0.5
        let preferredSides: [PopupSide]
        if isCentered {
            preferredSides = [.below, .right, .above, .left]
        } else if abs(dx) >= abs(dyDown) {
            preferredSides = dx < 0 ? [.left, .right, .above, .below] : [.right, .left, .above, .below]
        } else {
            preferredSides = dyDown > 0 ? [.below, .above, .left, .right] : [.above, .below, .left, .right]
        }

        for side in preferredSides {
            let origin = popupOrigin(for: side, around: folderRect, width: width, height: height)
            if let fitted = fittedOutside(
                origin: origin,
                side: side,
                width: width,
                height: height,
                bounds: bounds
            ), avoiding?.intersects(fitted) != true {
                return fitted
            }
            // The anchor cell sits inside the occupied area (the parent card),
            // so a popup placed right next to it may overlap that card. Push
            // the popup fully outside the occupied area along the same side.
            if let avoiding {
                var adjusted = origin
                switch side {
                case .left:
                    adjusted.x = avoiding.minX - folderGap - width
                case .right:
                    adjusted.x = avoiding.maxX + folderGap
                case .above:
                    adjusted.y = avoiding.maxY + folderGap
                case .below:
                    adjusted.y = avoiding.minY - folderGap - height
                }
                if let fitted = fittedOutside(
                    origin: adjusted,
                    side: side,
                    width: width,
                    height: height,
                    bounds: bounds
                ), !avoiding.intersects(fitted) {
                    return fitted
                }
            }
        }

        // Narrow screens may not have room outside the root. Overlay the card
        // next to the folder cell, preferring right → left → below → above.
        var fallback: NSRect?
        for side in [PopupSide.right, .left, .below, .above] {
            let origin = popupOrigin(for: side, around: folderRect, width: width, height: height)
            var x = min(max(origin.x, bounds.minX), bounds.maxX - width)
            var y = min(max(origin.y, bounds.minY), bounds.maxY - height)
            switch side {
            case .left:
                guard origin.x >= bounds.minX else { continue }
            case .right:
                guard origin.x + width <= bounds.maxX else { continue }
            case .above:
                guard origin.y + height <= bounds.maxY else { continue }
            case .below:
                guard origin.y >= bounds.minY else { continue }
            }
            x = max(bounds.minX, min(x, bounds.maxX - width))
            y = max(bounds.minY, min(y, bounds.maxY - height))
            let candidate = NSRect(origin: CGPoint(x: x, y: y), size: popupSize)
            if avoiding?.intersects(candidate) != true {
                return candidate
            }
            if fallback == nil {
                fallback = candidate
            }
        }
        if let fallback {
            return fallback
        }

        return NSRect(
            origin: CGPoint(
                x: max(bounds.minX, min(folderRect.minX, bounds.maxX - width)),
                y: max(bounds.minY, min(folderRect.minY, bounds.maxY - height))
            ),
            size: popupSize
        )
    }

    private static func popupOrigin(
        for side: PopupSide,
        around folderRect: NSRect,
        width: CGFloat,
        height: CGFloat
    ) -> CGPoint {
        switch side {
        case .left:
            return CGPoint(x: folderRect.minX - folderGap - width, y: folderRect.midY - height / 2)
        case .right:
            return CGPoint(x: folderRect.maxX + folderGap, y: folderRect.midY - height / 2)
        case .above:
            return CGPoint(x: folderRect.midX - width / 2, y: folderRect.maxY + folderGap)
        case .below:
            return CGPoint(x: folderRect.midX - width / 2, y: folderRect.minY - folderGap - height)
        }
    }

    private static func fittedOutside(
        origin: CGPoint,
        side: PopupSide,
        width: CGFloat,
        height: CGFloat,
        bounds: NSRect
    ) -> NSRect? {
        guard width <= bounds.width, height <= bounds.height else { return nil }
        var x = origin.x
        var y = origin.y
        switch side {
        case .left:
            guard x >= bounds.minX else { return nil }
            y = max(bounds.minY, min(y, bounds.maxY - height))
        case .right:
            guard x + width <= bounds.maxX else { return nil }
            y = max(bounds.minY, min(y, bounds.maxY - height))
        case .above:
            guard y + height <= bounds.maxY else { return nil }
            x = max(bounds.minX, min(x, bounds.maxX - width))
        case .below:
            guard y >= bounds.minY else { return nil }
            x = max(bounds.minX, min(x, bounds.maxX - width))
        }
        return NSRect(x: x, y: y, width: width, height: height)
    }
}
