import Foundation

/// A drag token that only identifies positions inside the preset currently
/// being edited. It never leaves the settings window.
enum PresetDragPayload: Equatable {
    case root(Int)
    case folderChild(folderIndex: Int, itemIndex: Int)

    var token: String {
        switch self {
        case .root(let index):
            return "slot-root:\(index)"
        case .folderChild(let folderIndex, let itemIndex):
            return "slot-child:\(folderIndex):\(itemIndex)"
        }
    }

    init?(token: String) {
        let parts = token.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        if parts.count == 2, parts[0] == "slot-root", let index = Int(parts[1]) {
            self = .root(index)
        } else if parts.count == 3, parts[0] == "slot-child",
                  let folderIndex = Int(parts[1]), let itemIndex = Int(parts[2]) {
            self = .folderChild(folderIndex: folderIndex, itemIndex: itemIndex)
        } else {
            return nil
        }
    }
}

extension AppPreset {
    /// Reorder a top-level slot. Dragging a normal slot onto a folder is handled
    /// separately by `moveRootIntoFolder`; folders are never placed in folders.
    mutating func moveRootItem(from: Int, to: Int) {
        ensureRootCapacity()
        guard slots.indices.contains(from), slots.indices.contains(to), from != to else { return }
        let item = slots.remove(at: from)
        slots.insert(item, at: to)
    }

    mutating func moveFolderItem(folderIndex: Int, from: Int, to: Int) {
        ensureRootCapacity()
        guard slots.indices.contains(folderIndex), var items = slots[folderIndex].folderItems,
              from != to, items.indices.contains(from), items.indices.contains(to) else { return }
        let item = items.remove(at: from)
        items.insert(item, at: to)
        slots[folderIndex].folderItems = items
    }

    /// Move a normal root slot into the first unused child position of a folder.
    /// The source root becomes an empty placeholder so the root layout keeps
    /// its shape.
    @discardableResult
    mutating func moveRootIntoFolder(fromRoot: Int, toFolder: Int) -> Bool {
        ensureRootCapacity()
        guard fromRoot != toFolder, slots.indices.contains(fromRoot), slots.indices.contains(toFolder) else { return false }
        let source = slots[fromRoot]
        guard source.isConfigured, !source.isFolder, slots[toFolder].isFolder else { return false }
        var items = normalizedFolderItems(at: toFolder)
        guard let emptyIndex = items.firstIndex(where: { !$0.isConfigured }) else { return false }
        items[emptyIndex] = source
        slots[toFolder].folderItems = items
        slots[fromRoot] = .empty
        return true
    }

    /// Drop a root slot onto a particular folder child. An occupied child swaps
    /// places with the root slot; an empty child receives the root slot and
    /// leaves an empty placeholder behind in the root.
    @discardableResult
    mutating func moveRootIntoSpecificFolderChild(fromRoot: Int, folderIndex: Int, itemIndex: Int) -> Bool {
        ensureRootCapacity()
        guard slots.indices.contains(fromRoot), slots.indices.contains(folderIndex),
              fromRoot != folderIndex else { return false }
        let source = slots[fromRoot]
        guard source.isConfigured, !source.isFolder, slots[folderIndex].isFolder else { return false }
        var items = normalizedFolderItems(at: folderIndex)
        guard items.indices.contains(itemIndex) else { return false }
        let targetItem = items[itemIndex]
        items[itemIndex] = source
        slots[folderIndex].folderItems = items
        slots[fromRoot] = targetItem.isConfigured ? targetItem : .empty
        return true
    }

    /// Move a folder child to the root. An empty root slot receives it; an
    /// occupied normal slot swaps; a target folder receives it in its first
    /// empty child position. A child cannot be dropped onto its own folder.
    @discardableResult
    mutating func moveFolderChildToRoot(folderIndex: Int, itemIndex: Int, targetRootIndex: Int) -> Bool {
        ensureRootCapacity()
        guard targetRootIndex != folderIndex,
              slots.indices.contains(folderIndex), slots.indices.contains(targetRootIndex),
              var items = slots[folderIndex].folderItems,
              items.indices.contains(itemIndex), items[itemIndex].isConfigured else { return false }
        let child = items[itemIndex]
        let target = slots[targetRootIndex]

        if target.isFolder {
            var targetItems = normalizedFolderItems(at: targetRootIndex)
            guard let emptyIndex = targetItems.firstIndex(where: { !$0.isConfigured }) else { return false }
            targetItems[emptyIndex] = child
            items[itemIndex] = .empty
            slots[folderIndex].folderItems = items
            slots[targetRootIndex].folderItems = targetItems
            return true
        }

        if !target.isConfigured {
            slots[targetRootIndex] = child
            items[itemIndex] = .empty
        } else {
            slots[targetRootIndex] = child
            items[itemIndex] = target
        }
        slots[folderIndex].folderItems = items
        return true
    }

    /// Stable compact: configured slots come first in their existing order and
    /// unused placeholders move to the end. Only order changes, never content.
    mutating func compactRootSlots() {
        ensureRootCapacity()
        slots = slots.filter(\.isConfigured) + slots.filter { !$0.isConfigured }
    }

    mutating func compactFolderItems(folderIndex: Int) {
        ensureRootCapacity()
        guard slots.indices.contains(folderIndex), slots[folderIndex].isFolder else { return }
        let items = slots[folderIndex].folderItems ?? []
        let capacity = slots[folderIndex].effectiveFolderCapacity
        var compacted = items.filter(\.isConfigured) + items.filter { !$0.isConfigured }
        if compacted.count < capacity {
            compacted.append(contentsOf: Array(repeating: SlotContent.empty, count: capacity - compacted.count))
        }
        slots[folderIndex].folderItems = Array(compacted.prefix(capacity))
    }

    /// Entry point for dropping a token onto a root slot in the editor.
    @discardableResult
    mutating func dropOnRoot(_ payload: PresetDragPayload, targetIndex: Int) -> Bool {
        ensureRootCapacity()
        guard slots.indices.contains(targetIndex) else { return false }
        switch payload {
        case .root(let from):
            guard slots.indices.contains(from), slots[from].isConfigured, from != targetIndex else { return false }
            if slots[targetIndex].isFolder, !slots[from].isFolder {
                return moveRootIntoFolder(fromRoot: from, toFolder: targetIndex)
            }
            moveRootItem(from: from, to: targetIndex)
            return true
        case .folderChild(let folderIndex, let itemIndex):
            return moveFolderChildToRoot(
                folderIndex: folderIndex,
                itemIndex: itemIndex,
                targetRootIndex: targetIndex
            )
        }
    }

    /// Entry point for dropping a token onto a child of the currently previewed
    /// folder.
    @discardableResult
    mutating func dropOnFolderChild(
        _ payload: PresetDragPayload,
        folderIndex: Int,
        targetItemIndex: Int
    ) -> Bool {
        ensureRootCapacity()
        guard slots.indices.contains(folderIndex), slots[folderIndex].isFolder else { return false }
        switch payload {
        case .root(let fromRoot):
            return moveRootIntoSpecificFolderChild(
                fromRoot: fromRoot,
                folderIndex: folderIndex,
                itemIndex: targetItemIndex
            )
        case .folderChild(let sourceFolder, let sourceItem):
            guard sourceFolder == folderIndex, sourceItem != targetItemIndex else { return false }
            let items = slots[folderIndex].folderItems ?? []
            guard items[safe: sourceItem]?.isConfigured == true else { return false }
            moveFolderItem(folderIndex: folderIndex, from: sourceItem, to: targetItemIndex)
            return true
        }
    }

    private mutating func ensureRootCapacity() {
        while slots.count < LayoutEngine.maxSlotCount {
            slots.append(.empty)
        }
    }

    private func normalizedFolderItems(at folderIndex: Int) -> [SlotContent] {
        let capacity = slots[folderIndex].effectiveFolderCapacity
        var items = Array((slots[folderIndex].folderItems ?? []).prefix(capacity))
        while items.count < capacity {
            items.append(.empty)
        }
        return items
    }
}
