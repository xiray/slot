import AppKit
import Combine
import SwiftUI

// MARK: - Search index

struct SlotSearchEntry: Identifiable, Equatable {
    let path: [Int]
    let icon: String
    let title: String
    let detail: String
    let searchText: String
    let pinyinFull: String
    let pinyinInitials: String
    var pinned: Bool = false

    var id: String {
        path.map(String.init).joined(separator: ".")
    }
}

enum SlotSearch {
    /// Flattens all insertable (non-folder) slots of a preset, including
    /// folder children and grandchildren, into searchable entries.
    static func entries(in preset: AppPreset) -> [SlotSearchEntry] {
        var result: [SlotSearchEntry] = []
        for (index, slot) in preset.slots.enumerated() {
            if slot.isFolder {
                let folderTitle = slot.trimmedLabel.isEmpty ? L("文件夹") : slot.trimmedLabel
                for (itemIndex, item) in (slot.folderItems ?? []).enumerated() where item.isConfigured {
                    if item.isFolder {
                        let subfolderTitle = item.trimmedLabel.isEmpty ? L("文件夹") : item.trimmedLabel
                        let location = "\(folderTitle) › \(subfolderTitle)"
                        for (subIndex, sub) in (item.folderItems ?? []).enumerated()
                        where sub.isConfigured && !sub.isFolder {
                            result.append(entry(for: sub, path: [index, itemIndex, subIndex], location: location))
                        }
                    } else {
                        result.append(entry(for: item, path: [index, itemIndex], location: folderTitle))
                    }
                }
                continue
            }
            guard slot.isConfigured else { continue }
            result.append(entry(for: slot, path: [index], location: preset.localizedName))
        }
        return result
    }

    private static func entry(for slot: SlotContent, path: [Int], location: String) -> SlotSearchEntry {
        let text = slot.isAction
            ? (slot.action?.displayString ?? "")
            : slot.trimmedText.replacingOccurrences(of: "\n", with: " ")
        let title: String
        if !slot.trimmedLabel.isEmpty {
            title = slot.trimmedLabel
        } else if !text.isEmpty {
            title = text
        } else {
            title = L("未命名格子")
        }
        let detail: String
        if !slot.trimmedLabel.isEmpty, !text.isEmpty {
            detail = "\(location) · \(text)"
        } else {
            detail = location
        }
        let combined = "\(title) \(text) \(location)"
        return SlotSearchEntry(
            path: path,
            icon: slot.icon,
            title: title,
            detail: detail,
            searchText: combined,
            pinyinFull: pinyinFull(combined),
            pinyinInitials: pinyinInitials(combined)
        )
    }

    private static func latinized(_ text: String) -> String {
        let transformed = text
            .applyingTransform(.mandarinToLatin, reverse: false)?
            .applyingTransform(.stripDiacritics, reverse: false) ?? text
        return transformed.lowercased()
    }

    /// Full pinyin (and original Latin text) with separators removed, e.g.
    /// “身份” → “shenfen”, so both `shenfen` and `sf` can find it.
    static func pinyinFull(_ text: String) -> String {
        latinized(text).unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
    }

    static func pinyinInitials(_ text: String) -> String {
        let tokens = latinized(text).split { !$0.isLetter && !$0.isNumber }
        return tokens.compactMap { $0.first }.map(String.init).joined()
    }

    /// Resolves recent paths against the current entries, keeping newest
    /// first and silently skipping paths that no longer exist.
    static func resolveRecent(
        _ recents: [RecentSlot],
        entries: [SlotSearchEntry],
        limit: Int = 6
    ) -> [SlotSearchEntry] {
        let byPath = Dictionary(entries.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        var pinned: [SlotSearchEntry] = []
        var others: [SlotSearchEntry] = []
        for item in recents {
            guard let base = byPath[item.path] else { continue }
            var entry = base
            entry.pinned = item.pinned
            if item.pinned {
                if !pinned.contains(where: { $0.path == entry.path }) {
                    pinned.append(entry)
                }
            } else if !pinned.contains(where: { $0.path == entry.path }),
                      !others.contains(where: { $0.path == entry.path }) {
                others.append(entry)
            }
        }
        return Array((pinned + others).prefix(limit))
    }

    /// Case/width/diacritic-insensitive match on label, text and folder names.
    static func filter(_ entries: [SlotSearchEntry], query: String, limit: Int = 8) -> [SlotSearchEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return Array(entries.prefix(limit)) }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
        let folded = needle.folding(options: options, locale: .current)
        let matches = entries.filter { entry in
            if entry.searchText.folding(options: options, locale: .current).contains(folded) {
                return true
            }
            if entry.pinyinFull.contains(folded) {
                return true
            }
            if folded.count >= 2, entry.pinyinInitials.contains(folded) {
                return true
            }
            return false
        }
        func isPrefix(_ entry: SlotSearchEntry) -> Bool {
            entry.title.folding(options: options, locale: .current).hasPrefix(folded)
                || entry.pinyinFull.hasPrefix(folded)
                || (folded.count >= 2 && entry.pinyinInitials.hasPrefix(folded))
        }
        let prefixMatches = matches.filter(isPrefix)
        let otherMatches = matches.filter { !isPrefix($0) }
        return Array((prefixMatches + otherMatches).prefix(limit))
    }
}

// MARK: - Search prompt

final class PanelSearchModel: ObservableObject {
    let allEntries: [SlotSearchEntry]
    @Published var recentEntries: [SlotSearchEntry]

    @Published var query: String {
        didSet {
            if query != oldValue {
                selectedIndex = 0
            }
        }
    }
    @Published var selectedIndex = 0
    var onPick: (([Int]) -> Void)?
    var onTogglePin: (([Int]) -> Void)?
    var onRemoveRecent: (([Int]) -> Void)?
    var refreshRecent: (() -> [SlotSearchEntry])?

    init(
        entries: [SlotSearchEntry],
        recentEntries: [SlotSearchEntry],
        prefill: String,
        refreshRecent: (() -> [SlotSearchEntry])? = nil,
        onTogglePin: (([Int]) -> Void)? = nil,
        onRemoveRecent: (([Int]) -> Void)? = nil
    ) {
        self.allEntries = entries
        self.recentEntries = recentEntries
        self.query = prefill
        self.refreshRecent = refreshRecent
        self.onTogglePin = onTogglePin
        self.onRemoveRecent = onRemoveRecent
    }

    var isShowingRecents: Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var results: [SlotSearchEntry] {
        if isShowingRecents {
            return recentEntries
        }
        return SlotSearch.filter(allEntries, query: query)
    }

    var selectedEntry: SlotSearchEntry? {
        results[safe: selectedIndex]
    }

    func moveSelection(_ delta: Int) {
        let count = results.count
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    func pickSelected() {
        guard let entry = selectedEntry else {
            NSSound.beep()
            return
        }
        onPick?(entry.path)
    }

    func pick(_ entry: SlotSearchEntry) {
        onPick?(entry.path)
    }

    func togglePin(for entry: SlotSearchEntry) {
        onTogglePin?(entry.path)
        refreshRecentList()
    }

    func removeRecent(_ entry: SlotSearchEntry) {
        onRemoveRecent?(entry.path)
        refreshRecentList()
    }

    private func refreshRecentList() {
        if let refreshed = refreshRecent?() {
            recentEntries = refreshed
        }
        let count = results.count
        selectedIndex = count == 0 ? 0 : min(max(selectedIndex, 0), count - 1)
    }
}

/// Floating search / recent-slots prompt opened from the panel. Picking a
/// result hands its slot path back to the panel controller.
final class PanelSearchController {
    private var panel: CalculatorPanel?
    private var model: PanelSearchModel?
    private var keyMonitor: Any?
    private var resignObserver: NSObjectProtocol?
    private var onPick: (([Int]) -> Void)?
    private var onCancel: (() -> Void)?

    var isShowing: Bool { panel != nil }

    func show(
        center: NSPoint,
        entries: [SlotSearchEntry],
        recentEntries: [SlotSearchEntry],
        prefill: String,
        refreshRecent: @escaping () -> [SlotSearchEntry],
        onTogglePin: @escaping ([Int]) -> Void,
        onRemoveRecent: @escaping ([Int]) -> Void,
        onPick: @escaping ([Int]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        close()
        self.onPick = onPick
        self.onCancel = onCancel

        let model = PanelSearchModel(
            entries: entries,
            recentEntries: recentEntries,
            prefill: prefill,
            refreshRecent: refreshRecent,
            onTogglePin: onTogglePin,
            onRemoveRecent: onRemoveRecent
        )
        model.onPick = { [weak self] path in
            self?.finish(path)
        }
        self.model = model

        let size = NSSize(width: 400, height: 340)
        let hosting = NSHostingView(rootView: PanelSearchView(model: model))
        hosting.frame = NSRect(origin: .zero, size: size)

        let panel = CalculatorPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = hosting

        let visible = (NSScreen.screens.first { $0.frame.contains(center) }
            ?? NSScreen.main
            ?? NSScreen.screens.first)?.visibleFrame
        var origin = NSPoint(
            x: round(center.x - size.width / 2),
            y: round(center.y - size.height / 2)
        )
        if let visible {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: false)
        self.panel = panel

        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        focusTextField(attemptsRemaining: 3)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel else { return event }
            // Let the input method consume keys while it is composing text.
            if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() {
                return event
            }
            switch event.keyCode {
            case 53: // Esc
                self.cancel()
                return nil
            case 126: // Up
                self.model?.moveSelection(-1)
                return nil
            case 125: // Down
                self.model?.moveSelection(1)
                return nil
            case 36, 76: // Return, Enter
                self.model?.pickSelected()
                return nil
            default:
                return event
            }
        }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.close()
        }
    }

    func close() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        panel?.orderOut(nil)
        panel = nil
        model = nil
        onPick = nil
        onCancel = nil
    }

    private func finish(_ path: [Int]) {
        let handler = onPick
        close()
        handler?(path)
    }

    private func cancel() {
        let handler = onCancel
        close()
        handler?()
    }

    private func focusTextField(attemptsRemaining: Int) {
        guard attemptsRemaining > 0, let panel else { return }
        if let field = Self.firstEditableTextField(in: panel.contentView) {
            panel.makeFirstResponder(field)
            if panel.firstResponder is NSTextView { return }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.focusTextField(attemptsRemaining: attemptsRemaining - 1)
        }
    }

    private static func firstEditableTextField(in view: NSView?) -> NSTextField? {
        guard let view else { return nil }
        if let field = view as? NSTextField, field.isEditable { return field }
        for subview in view.subviews {
            if let found = firstEditableTextField(in: subview) { return found }
        }
        return nil
    }
}

private struct PanelSearchView: View {
    @ObservedObject var model: PanelSearchModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField(L("搜索格子（图标文字或填入文字）…"), text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                if !model.query.isEmpty {
                    Button {
                        model.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                Text(L("Esc 返回"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)

            Divider()

            if model.results.isEmpty {
                VStack(spacing: 6) {
                    Spacer()
                    Image(systemName: model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          ? "clock" : "magnifyingglass")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                    Text(model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                         ? L("还没有最近使用的格子，输入关键词开始搜索")
                         : L("没有匹配的格子"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(L("最近使用"))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.top, 8)
                                .padding(.bottom, 2)
                        }
                        ForEach(Array(model.results.enumerated()), id: \.element.id) { index, entry in
                            searchRow(
                                entry,
                                index: index,
                                selected: index == model.selectedIndex,
                                showRecentActions: model.isShowingRecents
                            )
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 6)
                }
                .frame(maxHeight: .infinity)
            }

            Divider()

            HStack(spacing: 10) {
                Text(L("↑↓ 选择 · Return 填入 · Esc 返回"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 28)
        }
        .frame(width: 400, height: 340)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private func searchRow(
        _ entry: SlotSearchEntry,
        index: Int,
        selected: Bool,
        showRecentActions: Bool
    ) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 10) {
                SlotIconView(icon: entry.icon, size: 13, color: selected ? Color.accentColor : Color.primary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .lineLimit(1)
                    Text(entry.detail)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                model.pick(entry)
            }
            if showRecentActions {
                Button {
                    model.togglePin(for: entry)
                } label: {
                    Image(systemName: entry.pinned ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .foregroundStyle(entry.pinned ? Color.accentColor : Color.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(entry.pinned ? L("取消置顶") : L("置顶"))
                Button {
                    model.removeRecent(entry)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(L("从最近使用中移除"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.14) : Color.clear)
        )
        .onHover { hovering in
            if hovering, index < model.results.count {
                model.selectedIndex = index
            }
        }
    }
}
