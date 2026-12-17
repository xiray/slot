import Foundation

/// A drag token that only identifies positions inside the preset currently
/// being edited. A path is `[rootIndex]`, `[rootIndex, childIndex]`, or
/// `[rootIndex, childIndex, grandchildIndex]`. It never leaves the settings
/// window.
enum PresetDragPayload: Equatable {
    case root(Int)
    case item(path: [Int])

    init?(path: [Int]) {
        guard let first = path.first, path.count <= SlotContent.maxFolderDepth + 1 else { return nil }
        if path.count == 1 {
            self = .root(first)
        } else {
            self = .item(path: path)
        }
    }

    var path: [Int] {
        switch self {
        case .root(let index):
            return [index]
        case .item(let path):
            return path
        }
    }

    var token: String {
        "slot-path:" + path.map(String.init).joined(separator: ".")
    }

    init?(token: String) {
        let parts = token.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 2, parts[0] == "slot-root", let index = Int(parts[1]) {
            self = .root(index)
        } else if parts.count == 3, parts[0] == "slot-child",
                  let folderIndex = Int(parts[1]), let itemIndex = Int(parts[2]) {
            self = .item(path: [folderIndex, itemIndex])
        } else if parts.count == 2, parts[0] == "slot-path" {
            let indices = parts[1].split(separator: ".", omittingEmptySubsequences: false).compactMap { Int($0) }
            guard !indices.isEmpty, indices.count <= SlotContent.maxFolderDepth + 1 else { return nil }
            self.init(path: indices)
        } else {
            return nil
        }
    }
}

extension AppPreset {
    /// Content at a preset path. An empty path is invalid because presets hold
    /// root slots rather than a single folder.
    func content(at path: [Int]) -> SlotContent? {
        guard let first = path.first, slots.indices.contains(first) else { return nil }
        return slots[first].content(atRelativePath: Array(path.dropFirst()))
    }

    @discardableResult
    mutating func setContent(_ value: SlotContent, at path: [Int]) -> Bool {
        guard let first = path.first, slots.indices.contains(first) else { return false }
        return slots[first].setContent(value, atRelativePath: Array(path.dropFirst()))
    }

    /// Reorder a top-level slot. Dropping a normal slot onto a root folder is
    /// handled separately by `drop(_:on:)`; folders never reorder into folders
    /// through this helper.
    mutating func moveRootItem(from: Int, to: Int) {
        ensureRootCapacity()
        guard slots.indices.contains(from), slots.indices.contains(to), from != to else { return }
        let item = slots.remove(at: from)
        slots.insert(item, at: to)
    }

    mutating func moveFolderItem(folderIndex: Int, from: Int, to: Int) {
        reorderSibling(folderPath: [folderIndex], from: from, to: to)
    }

    /// Single entry point for dropping a token onto any visible slot in the
    /// editor. `targetPath` is a root index, folder child path, or grandchild
    /// path. The operation is rejected when it would create a folder deeper
    /// than `SlotContent.maxFolderDepth` or move a folder into its own subtree.
    @discardableResult
    mutating func drop(_ payload: PresetDragPayload, on targetPath: [Int]) -> Bool {
        ensureRootCapacity()
        let sourcePath = payload.path
        guard targetPath.count <= SlotContent.maxFolderDepth + 1 else { return false }
        guard let source = content(at: sourcePath), source.isConfigured else { return false }
        guard targetPath != sourcePath, let target = content(at: targetPath) else { return false }

        // Moving a folder into its own subtree would create a cycle.
        if targetPath.starts(with: sourcePath) { return false }
        // Dropping a child onto its own ancestor folder is a no-op.
        if sourcePath.starts(with: targetPath) { return false }

        // Reorder inside one container, with the root-folder special case of
        // placing a normal slot into a folder.
        if sourcePath.dropLast() == targetPath.dropLast() {
            if targetPath.count == 1 {
                if target.isFolder {
                    if moveIntoFolder(sourcePath: sourcePath, source: source, targetFolderPath: targetPath) {
                        return true
                    }
                    // A full folder does not accept another slot. Keep the
                    // existing reorder behaviour only for folder-to-folder
                    // drags, where the user may simply be rearranging roots.
                    if !source.isFolder { return false }
                }
                moveRootItem(from: sourcePath[0], to: targetPath[0])
                return true
            }
            return reorderSibling(folderPath: Array(targetPath.dropLast()), from: sourcePath.last!, to: targetPath.last!)
        }

        // Root targets either receive the source inside a folder or swap.
        if targetPath.count == 1 {
            if target.isFolder {
                return moveIntoFolder(sourcePath: sourcePath, source: source, targetFolderPath: targetPath)
            }
            return swapContents(sourcePath: sourcePath, targetPath: targetPath, source: source, target: target)
        }

        // A folder target can accept ordinary children while it is still
        // within the allowed folder depth. Folders cannot be placed in it.
        if target.isFolder, targetPath.count <= SlotContent.maxFolderDepth, !source.isFolder {
            return moveIntoFolder(sourcePath: sourcePath, source: source, targetFolderPath: targetPath)
        }

        // Different containers: exchange the two slots instead of shifting
        // indexes, which also keeps cross-branch drags predictable.
        return swapContents(sourcePath: sourcePath, targetPath: targetPath, source: source, target: target)
    }

    /// Stable compact: configured slots come first in their existing order and
    /// unused placeholders move to the end. Only order changes, never content.
    mutating func compactRootSlots() {
        ensureRootCapacity()
        slots = slots.filter(\.isConfigured) + slots.filter { !$0.isConfigured }
    }

    mutating func compactFolderItems(folderIndex: Int) {
        compactFolder(at: [folderIndex])
    }

    mutating func compactFolder(at folderPath: [Int]) {
        ensureRootCapacity()
        guard var folder = content(at: folderPath), folder.isFolder,
              let items = folder.folderItems else { return }
        let capacity = folder.effectiveFolderCapacity
        var compacted = items.filter(\.isConfigured) + items.filter { !$0.isConfigured }
        if compacted.count < capacity {
            compacted.append(contentsOf: Array(repeating: SlotContent.empty, count: capacity - compacted.count))
        }
        folder.folderItems = Array(compacted.prefix(capacity))
        setContent(folder, at: folderPath)
    }

    // MARK: - Operations

    @discardableResult
    private mutating func moveIntoFolder(sourcePath: [Int], source: SlotContent, targetFolderPath: [Int]) -> Bool {
        guard var folder = content(at: targetFolderPath), folder.isFolder else { return false }
        var items = folder.folderItems ?? []
        let capacity = folder.effectiveFolderCapacity
        while items.count < capacity {
            items.append(.empty)
        }
        guard let emptyIndex = items.firstIndex(where: { !$0.isConfigured }) else { return false }
        items[emptyIndex] = source
        folder.folderItems = items
        guard setContent(folder, at: targetFolderPath) else { return false }
        return setContent(.empty, at: sourcePath)
    }

    @discardableResult
    private mutating func swapContents(
        sourcePath: [Int],
        targetPath: [Int],
        source: SlotContent,
        target: SlotContent
    ) -> Bool {
        guard setContent(target, at: sourcePath) else { return false }
        return setContent(source, at: targetPath)
    }

    @discardableResult
    private mutating func reorderSibling(folderPath: [Int], from: Int, to: Int) -> Bool {
        guard var folder = content(at: folderPath), var items = folder.folderItems,
              from != to, items.indices.contains(from), items.indices.contains(to) else { return false }
        let item = items.remove(at: from)
        items.insert(item, at: to)
        folder.folderItems = items
        return setContent(folder, at: folderPath)
    }

    private mutating func ensureRootCapacity() {
        while slots.count < LayoutEngine.maxSlotCount {
            slots.append(.empty)
        }
    }
}
