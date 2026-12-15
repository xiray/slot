import SwiftUI

/// Flat 4×4 preview of a folder's children, shown next to the root grid while
/// editing a folder in Settings.
struct FolderChildrenPreview: View {
    let settings: AppSettings
    let folder: SlotContent
    @Binding var selectedItem: Int?

    var body: some View {
        let geometry = LayoutEngine.geometry(
            shape: .rectangle,
            rectSize: LayoutEngine.folderColumns,
            circleCount: 0,
            cellSize: 30,
            gap: 5
        )
        let items = folder.folderItems ?? []
        let highlight = settings.highlightColor.color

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
                Text("4 × 4")
                    .font(.system(size: 8, weight: .medium, design: .rounded))
                    .foregroundStyle(settings.textColor.color.opacity(0.5))
            }
            .padding(.horizontal, 3)

            ZStack {
                ForEach(geometry.centers.indices, id: \.self) { index in
                    let item = items[safe: index] ?? SlotContent(icon: "square.dashed", text: "")
                    PanelSlotView(
                        content: item,
                        selected: selectedItem == index,
                        cellSize: geometry.cellSize,
                        settings: settings,
                        onHover: {},
                        onTap: { selectedItem = index }
                    )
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
}
