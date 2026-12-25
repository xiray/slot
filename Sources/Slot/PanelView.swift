import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AppModel
    let onSelect: (Int) -> Void
    let onHover: (Int) -> Void
    let onSelectFolderItem: (Int, Int) -> Void
    let onHoverFolderItem: (Int, Int) -> Void
    let onSelectSubfolderItem: (Int, Int, Int) -> Void
    let onHoverSubfolderItem: (Int, Int, Int) -> Void
    let onEditSlot: ([Int]) -> Void
    let onDismiss: () -> Void

    var body: some View {
        let preset = model.activePreset ?? model.globalPreset
        let settings = model.settings.resolved(for: preset)
        let geometry = LayoutEngine.geometry(for: settings)
        let rootSize = PanelMetrics.windowSize(for: geometry)
        let folderIndex: Int? = model.expandedFolderIndex.flatMap { index in
            guard let folder = preset.slots[safe: index], folder.isFolder,
                  !folder.visibleFolderItems.isEmpty else { return nil }
            return index
        }
        let openFolder = folderIndex.flatMap { preset.slots[safe: $0] }
        let popupSize = openFolder.map { PanelMetrics.folderPopupSize(for: settings, folder: $0) }
        let subfolderItemIndex: Int? = folderIndex.flatMap { folderIndex in
            guard let folder = preset.slots[safe: folderIndex],
                  let itemIndex = model.expandedSubfolderItemIndex,
                  let child = folder.folderItems?[safe: itemIndex],
                  child.isFolder, !child.visibleFolderItems.isEmpty else { return nil }
            return itemIndex
        }
        let openSubfolder = subfolderItemIndex.flatMap { index in
            folderIndex.flatMap { preset.slots[safe: $0]?.folderItems?[safe: index] }
        }
        let subfolderPopupSize = openSubfolder.map { PanelMetrics.folderPopupSize(for: settings, folder: $0) }
        let rootOrigin = model.panelRootOrigin
        let popupOrigin = model.folderPopupOrigin
        let subfolderPopupOrigin = model.subfolderPopupOrigin
        let contentSize = CGSize(
            width: max(
                rootOrigin.x + rootSize.width,
                popupSize.map { popupOrigin.x + $0.width } ?? 0,
                subfolderPopupSize.map { subfolderPopupOrigin.x + $0.width } ?? 0
            ),
            height: max(
                rootOrigin.y + rootSize.height,
                popupSize.map { popupOrigin.y + $0.height } ?? 0,
                subfolderPopupSize.map { subfolderPopupOrigin.y + $0.height } ?? 0
            )
        )

        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { onDismiss() }

            ZStack {
                ForEach(geometry.centers.indices, id: \.self) { index in
                    let slot: SlotContent = {
                        guard index < preset.slots.count else { return SlotContent() }
                        return preset.slots[index]
                    }()
                    PanelSlotView(
                        content: slot,
                        selected: model.selectedIndex == index
                            && (model.selectedFolderItemIndex == nil || folderIndex == index),
                        expanded: folderIndex == index,
                        cellSize: geometry.cellSize,
                        settings: settings,
                        onHover: { onHover(index) },
                        onTap: { onSelect(index) },
                        onEdit: { onEditSlot([index]) }
                    )
                    .position(geometry.centers[index])
                }
            }
            .frame(width: geometry.areaSize.width, height: geometry.areaSize.height)
            .position(
                x: rootOrigin.x + rootSize.width / 2,
                y: rootOrigin.y + rootSize.height / 2
            )

            if let folderIndex, let popupSize, let folder = preset.slots[safe: folderIndex] {
                let folderGeometry = LayoutEngine.folderVisibleGeometry(for: folder, settings: settings)
                    ?? LayoutEngine.folderGridGeometry(
                        capacity: 1,
                        columns: 1,
                        cellSize: LayoutEngine.folderCellSize,
                        gap: LayoutEngine.folderGap
                    )
                let entries = folder.visibleFolderEntries
                FolderPopupView(
                    folder: folder,
                    geometry: folderGeometry,
                    settings: settings,
                    visibleItems: entries.map(\.item),
                    rawIndices: entries.map(\.index),
                    selectedItemIndex: model.selectedFolderItemIndex,
                    popupSize: popupSize,
                    expandedItemIndex: subfolderItemIndex,
                    onHoverItem: { onHoverFolderItem(folderIndex, $0) },
                    onSelectItem: { onSelectFolderItem(folderIndex, $0) },
                    onEditItem: { onEditSlot([folderIndex, $0]) }
                )
                .position(
                    x: popupOrigin.x + popupSize.width / 2,
                    y: popupOrigin.y + popupSize.height / 2
                )
            }

            if let folderIndex, let subfolderItemIndex,
               let subfolderPopupSize, let subfolder = openSubfolder {
                let subfolderGeometry = LayoutEngine.folderVisibleGeometry(for: subfolder, settings: settings)
                    ?? LayoutEngine.folderGridGeometry(
                        capacity: 1,
                        columns: 1,
                        cellSize: LayoutEngine.folderCellSize,
                        gap: LayoutEngine.folderGap
                    )
                let entries = subfolder.visibleFolderEntries
                FolderPopupView(
                    folder: subfolder,
                    geometry: subfolderGeometry,
                    settings: settings,
                    visibleItems: entries.map(\.item),
                    rawIndices: entries.map(\.index),
                    selectedItemIndex: model.selectedSubfolderItemIndex,
                    popupSize: subfolderPopupSize,
                    onHoverItem: { onHoverSubfolderItem(folderIndex, subfolderItemIndex, $0) },
                    onSelectItem: { onSelectSubfolderItem(folderIndex, subfolderItemIndex, $0) },
                    onEditItem: { onEditSlot([folderIndex, subfolderItemIndex, $0]) }
                )
                .position(
                    x: subfolderPopupOrigin.x + subfolderPopupSize.width / 2,
                    y: subfolderPopupOrigin.y + subfolderPopupSize.height / 2
                )
            }
        }
        .frame(width: contentSize.width, height: contentSize.height, alignment: .topLeading)
    }
}

struct PanelSlotView: View {
    let content: SlotContent
    let selected: Bool
    var expanded: Bool = false
    let cellSize: CGFloat
    let settings: AppSettings
    let onHover: () -> Void
    let onTap: () -> Void
    var onEdit: () -> Void = {}

    @State private var isHovering = false

    var body: some View {
        let highlight = settings.highlightColor.color
        let textColor = settings.textColor.color
        let slotColor = settings.slotColor.color
        let hasLabel = !content.trimmedLabel.isEmpty

        ZStack {
            Circle()
                .fill(slotColor)
            if content.isFolder {
                Circle()
                    .stroke(textColor.opacity(0.24), lineWidth: 1.1)
                    .padding(4)
            }
            Circle()
                .stroke(
                    selected ? highlight : Color.white.opacity(0.55),
                    lineWidth: selected ? 3 : 1
                )
            if selected {
                Circle()
                    .fill(highlight.opacity(0.10))
            }

            if hasLabel {
                SlotIconView(icon: content.icon, size: cellSize * 0.33, color: textColor)
                    .offset(y: -cellSize * 0.13)
                Text(content.trimmedLabel)
                    .font(.system(size: cellSize * 0.175, weight: .semibold, design: .rounded))
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .truncationMode(.tail)
                    .frame(width: cellSize * 0.76)
                    .offset(y: cellSize * 0.25)
            } else {
                SlotIconView(icon: content.icon, size: cellSize * 0.42, color: textColor)
            }

            if content.isFolder {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: cellSize * 0.125, weight: .heavy))
                    .foregroundStyle(expanded ? Color.white : textColor)
                    .frame(width: cellSize * 0.27, height: cellSize * 0.27)
                    .background(
                        Circle()
                            .fill(expanded ? highlight : slotColor)
                    )
                    .overlay(
                        Circle()
                            .stroke(expanded ? Color.white.opacity(0.7) : Color.white.opacity(0.65), lineWidth: 1)
                    )
                    .offset(x: cellSize * 0.31, y: -cellSize * 0.31)
            }
        }
        .frame(width: cellSize, height: cellSize)
        .scaleEffect(selected ? 1.07 : (isHovering ? 1.04 : 1.0))
        .shadow(
            color: selected ? highlight.opacity(0.55) : Color.black.opacity(0.28),
            radius: selected ? 14 : 8,
            x: 0,
            y: selected ? 5 : 4
        )
        .contentShape(Circle())
        .onHover { hovering in
            isHovering = hovering
            if hovering {
                onHover()
            }
        }
        .onTapGesture {
            onTap()
        }
        .contextMenu {
            Button {
                onEdit()
            } label: {
                Label(L("编辑此格子…"), systemImage: "square.and.pencil")
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.78), value: selected)
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let title = content.trimmedLabel
        if content.isFolder {
            return title.isEmpty ? L("文件夹") : title
        }
        if !title.isEmpty { return title }
        if content.isAction { return content.action?.displayString ?? "" }
        return content.trimmedText
    }
}

struct FolderPopupView: View {
    let folder: SlotContent
    let geometry: LayoutGeometry
    let settings: AppSettings
    let visibleItems: [SlotContent]
    let rawIndices: [Int]
    let selectedItemIndex: Int?
    let popupSize: CGSize
    var expandedItemIndex: Int? = nil
    let onHoverItem: (Int) -> Void
    let onSelectItem: (Int) -> Void
    var onEditItem: (Int) -> Void = { _ in }

    var body: some View {
        let textColor = settings.textColor.color
        let highlight = settings.highlightColor.color
        let scale = PanelMetrics.folderScale(for: settings)
        let padding = PanelMetrics.folderPadding * scale
        let headerHeight = PanelMetrics.folderHeaderHeight * scale
        let headerSpacing = PanelMetrics.folderHeaderSpacing * scale
        let typeScale = max(scale, 0.82)

        VStack(alignment: .leading, spacing: headerSpacing) {
            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 11 * typeScale, weight: .semibold))
                    .foregroundStyle(highlight)
                Text(folder.trimmedLabel.isEmpty ? L("文件夹") : folder.trimmedLabel)
                    .font(.system(size: 11 * typeScale, weight: .bold, design: .rounded))
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if popupSize.width >= 150 {
                    Text(L("→ / ↩ 进入 · Esc 返回"))
                        .font(.system(size: 8.5 * typeScale, weight: .medium))
                        .foregroundStyle(textColor.opacity(0.56))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(height: headerHeight)

            ZStack {
                ForEach(geometry.centers.indices, id: \.self) { index in
                    let item = visibleItems[safe: index] ?? SlotContent.empty
                    let rawIndex = rawIndices[safe: index] ?? index
                    PanelSlotView(
                        content: item,
                        selected: selectedItemIndex == rawIndex,
                        expanded: expandedItemIndex == rawIndex,
                        cellSize: geometry.cellSize,
                        settings: settings,
                        onHover: { onHoverItem(rawIndex) },
                        onTap: { onSelectItem(rawIndex) },
                        onEdit: { onEditItem(rawIndex) }
                    )
                    .position(geometry.centers[index])
                }
            }
            .frame(width: geometry.areaSize.width, height: geometry.areaSize.height)
        }
        .padding(padding)
        .frame(width: popupSize.width, height: popupSize.height, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(settings.slotColor.color.opacity(0.98))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(highlight.opacity(0.55), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.24), radius: 18, x: 0, y: 8)
    }
}
