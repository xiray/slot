import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AppModel
    let onSelect: (Int) -> Void
    let onHover: (Int) -> Void
    let onDismiss: () -> Void

    var body: some View {
        let geometry = LayoutEngine.geometry(for: model.settings)
        let windowSize = PanelMetrics.windowSize(for: geometry)
        let preset = model.activePreset ?? model.globalPreset
        let settings = model.settings

        ZStack {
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
                        selected: model.selectedIndex == index,
                        cellSize: geometry.cellSize,
                        settings: settings,
                        onHover: { onHover(index) },
                        onTap: { onSelect(index) }
                    )
                    .position(geometry.centers[index])
                }

            }
            .frame(width: geometry.areaSize.width, height: geometry.areaSize.height)
        }
        .frame(width: windowSize.width, height: windowSize.height)
    }
}

struct PanelSlotView: View {
    let content: SlotContent
    let selected: Bool
    let cellSize: CGFloat
    let settings: AppSettings
    let onHover: () -> Void
    let onTap: () -> Void

    @State private var isHovering = false

    var body: some View {
        let highlight = settings.highlightColor.color
        let textColor = settings.textColor.color
        let slotColor = settings.slotColor.color

        ZStack {
            Circle()
                .fill(slotColor)
            Circle()
                .stroke(
                    selected ? highlight : Color.white.opacity(0.55),
                    lineWidth: selected ? 3 : 1
                )
            if selected {
                Circle()
                    .fill(highlight.opacity(0.10))
            }

            SlotIconView(icon: content.icon, size: cellSize * 0.42, color: textColor)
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
        .animation(.spring(response: 0.26, dampingFraction: 0.78), value: selected)
        .animation(.easeOut(duration: 0.12), value: isHovering)
    }
}
