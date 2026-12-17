import SwiftUI

/// Preview of every editable child in a folder (including unused placeholders),
/// shown next to the root grid while editing a folder in Settings.
struct FolderChildrenPreview: View {
    let settings: AppSettings
    let folder: SlotContent
    let folderPath: [Int]
    @Binding var selectedItem: Int?
    var dragPayload: ((Int) -> String?)? = nil
    var onDrop: ((String, Int) -> Bool)? = nil

    @State private var dropTarget: Int?

    var body: some View {
        let geometry = LayoutEngine.folderEditorGeometry(for: folder, cellSize: 30, gap: 5)
        let items = folder.folderItems ?? []
        let highlight = settings.highlightColor.color
        let columns = folder.effectiveFolderColumns
        let rows = (folder.effectiveFolderCapacity + columns - 1) / columns

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(highlight)
                Text(folder.trimmedLabel.isEmpty ? L("文件夹内容") : folder.trimmedLabel)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(settings.textColor.color)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("\(columns) × \(rows) · \(folder.visibleFolderItems.count)/\(folder.effectiveFolderCapacity)")
                    .font(.system(size: 8, weight: .medium, design: .rounded))
                    .foregroundStyle(settings.textColor.color.opacity(0.5))
                    .lineLimit(1)
                    .help(L("列数 × 行数 · 已设置 / 容量"))
            }
            .padding(.horizontal, 3)

            ZStack {
                ForEach(geometry.centers.indices, id: \.self) { index in
                    let item = items[safe: index] ?? .empty
                    slotView(item: item, index: index, geometry: geometry)
                        .position(geometry.centers[index])
                }
            }
            .frame(width: geometry.areaSize.width, height: geometry.areaSize.height)
        }
        .padding(10)
        .frame(width: geometry.areaSize.width + 20, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(settings.slotColor.color.opacity(0.98))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(highlight.opacity(0.45), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func slotView(item: SlotContent, index: Int, geometry: LayoutGeometry) -> some View {
        let base = PanelSlotView(
            content: item,
            selected: selectedItem == index,
            expanded: item.isFolder && selectedItem == index,
            cellSize: geometry.cellSize,
            settings: settings,
            onHover: {},
            onTap: { selectedItem = index }
        )

        Group {
            if item.isConfigured, let token = dragPayload?(index) {
                base.draggable(token)
            } else {
                base
            }
        }
        .overlay {
            if dropTarget == index {
                Circle()
                    .stroke(
                        Color.accentColor,
                        style: StrokeStyle(lineWidth: 2.5, dash: [4, 3])
                    )
                    .padding(-3)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: String.self) { tokens, _ in
            guard let token = tokens.first else { return false }
            return onDrop?(token, index) ?? false
        } isTargeted: { targeted in
            if targeted {
                dropTarget = index
            } else if dropTarget == index {
                dropTarget = nil
            }
        }
    }
}
