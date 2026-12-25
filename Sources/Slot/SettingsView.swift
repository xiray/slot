import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case appearance
    case presets
    case shortcut
    case permission

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: return L("外观与布局")
        case .presets: return L("预设与格子")
        case .shortcut: return L("快捷键")
        case .permission: return L("权限与使用")
        }
    }

    var symbol: String {
        switch self {
        case .appearance: return "paintpalette.fill"
        case .presets: return "square.grid.2x2.fill"
        case .shortcut: return "keyboard"
        case .permission: return "hand.raised.fill"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var tab: SettingsTab
    @State private var selectedPresetID: UUID?
    @State private var selectedSlot: Int = 0

    init(model: AppModel, initialTab: SettingsTab = .appearance) {
        self.model = model
        _tab = State(initialValue: initialTab)
    }

    private var versionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.map { "Slot \($0)" } ?? "Slot"
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 940, minHeight: 600)
        .onAppear {
            if selectedPresetID == nil {
                selectedPresetID = model.globalPresetID
            }
            if model.settingsEditRequest != nil {
                applyEditRequest(model.settingsEditRequest)
            }
        }
        .onChange(of: model.settingsEditRequest) { request in
            applyEditRequest(request)
        }
    }

    /// The panel's Edit action asks Settings to open a specific preset and
    /// slot. Folder-level selection is applied by PresetEditorView itself.
    private func applyEditRequest(_ request: SlotEditRequest?) {
        guard let request else { return }
        tab = .presets
        guard model.presetIndex(id: request.presetID) != nil else { return }
        selectedPresetID = request.presetID
        selectedSlot = request.path.first ?? 0
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.36, green: 0.46, blue: 1.0), Color(red: 0.58, green: 0.36, blue: 0.96)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Slot")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                    Text(L("快速填入预设文字"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ForEach(SettingsTab.allCases) { item in
                Button {
                    tab = item
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .frame(width: 20)
                        Text(item.title)
                            .font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                        Spacer()
                    }
                    .foregroundStyle(tab == item ? Color.accentColor : Color.primary.opacity(0.82))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(tab == item ? Color.accentColor.opacity(0.14) : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Text(versionLabel)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(width: 196)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .appearance:
            AppearanceSettingsView(model: model)
        case .presets:
            PresetsSettingsView(
                model: model,
                selectedPresetID: $selectedPresetID,
                selectedSlot: $selectedSlot
            )
        case .shortcut:
            ShortcutSettingsView(model: model)
        case .permission:
            PermissionSettingsView(model: model)
        }
    }
}

// MARK: - Appearance

private struct AppearanceTarget {
    let model: AppModel
    let presetID: UUID?

    var presetIndex: Int? {
        presetID.flatMap { model.presetIndex(id: $0) }
    }

    var preset: AppPreset? {
        guard let presetIndex else { return nil }
        return model.settings.presets[presetIndex]
    }

    var isGlobalDefault: Bool { presetIndex == nil }

    var displayName: String {
        preset?.localizedName ?? L("全局默认")
    }

    var effective: AppSettings {
        model.settings.resolved(for: preset)
    }

    var overrideCount: Int {
        guard let appearance = preset?.appearance else { return 0 }
        return [
            appearance.shape != nil,
            appearance.rectSize != nil,
            appearance.circleCount != nil,
            appearance.slotColor != nil,
            appearance.highlightColor != nil,
            appearance.textColor != nil,
            appearance.panelScale != nil,
            appearance.folderScale != nil
        ].filter { $0 }.count
    }

    var hasOverrides: Bool { overrideCount > 0 }

    func binding<Value>(
        _ globalKeyPath: WritableKeyPath<AppSettings, Value>,
        _ presetKeyPath: WritableKeyPath<PresetAppearance, Value?>
    ) -> Binding<Value> {
        Binding(
            get: {
                if let presetIndex {
                    let appearance = model.settings.presets[presetIndex].appearance ?? PresetAppearance()
                    if let value = appearance[keyPath: presetKeyPath] {
                        return value
                    }
                }
                return model.settings[keyPath: globalKeyPath]
            },
            set: { newValue in
                if let presetIndex {
                    var appearance = model.settings.presets[presetIndex].appearance ?? PresetAppearance()
                    appearance[keyPath: presetKeyPath] = newValue
                    model.settings.presets[presetIndex].appearance = appearance.isEmpty ? nil : appearance
                } else {
                    model.settings[keyPath: globalKeyPath] = newValue
                }
            }
        )
    }

    var shape: Binding<LayoutShape> { binding(\.shape, \.shape) }
    var rectSize: Binding<Int> { binding(\.rectSize, \.rectSize) }
    var circleCount: Binding<Int> { binding(\.circleCount, \.circleCount) }
    var panelScale: Binding<Double> { binding(\.panelScale, \.panelScale) }
    var folderScale: Binding<Double> { binding(\.folderScale, \.folderScale) }

    private func colorBinding(
        _ globalKeyPath: WritableKeyPath<AppSettings, RGBA>,
        _ presetKeyPath: WritableKeyPath<PresetAppearance, RGBA?>
    ) -> Binding<Color> {
        let rgba = binding(globalKeyPath, presetKeyPath)
        return Binding(
            get: { rgba.wrappedValue.color },
            set: { rgba.wrappedValue = RGBA.from($0) }
        )
    }

    var slotColor: Binding<Color> { colorBinding(\.slotColor, \.slotColor) }
    var textColor: Binding<Color> { colorBinding(\.textColor, \.textColor) }
    var highlightColor: Binding<Color> { colorBinding(\.highlightColor, \.highlightColor) }

    private func updateAppearance(_ mutate: (inout PresetAppearance) -> Void) {
        guard let presetIndex else { return }
        var appearance = model.settings.presets[presetIndex].appearance ?? PresetAppearance()
        mutate(&appearance)
        model.settings.presets[presetIndex].appearance = appearance.isEmpty ? nil : appearance
    }

    func resetAll() {
        guard let presetIndex else { return }
        model.settings.presets[presetIndex].appearance = nil
    }

    func resetPanelScale() {
        if presetIndex != nil {
            updateAppearance { $0.panelScale = nil }
        } else {
            model.settings.panelScale = 1.0
        }
    }

    func resetFolderScale() {
        if presetIndex != nil {
            updateAppearance { $0.folderScale = nil }
        } else {
            model.settings.folderScale = 1.0
        }
    }

    func resetColors() {
        if presetIndex != nil {
            updateAppearance {
                $0.slotColor = nil
                $0.highlightColor = nil
                $0.textColor = nil
            }
        } else {
            model.resetColors()
        }
    }
}

struct AppearanceSettingsView: View {
    @ObservedObject var model: AppModel
    @State private var selectedPresetID: UUID?

    private var target: AppearanceTarget {
        if let selectedPresetID, model.presetIndex(id: selectedPresetID) != nil {
            return AppearanceTarget(model: model, presetID: selectedPresetID)
        }
        return AppearanceTarget(model: model, presetID: nil)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                LanguageChooser(model: model)
                targetPicker

                VStack(alignment: .leading, spacing: 6) {
                    Text(L("布局"))
                        .font(.system(size: 19, weight: .bold))
                    Text(L("面板背景始终透明。矩形为 1×1 至 4×4 网格；圆形布局中心为可填写格子，周围有 0 至 9 个环绕圆点。"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    ForEach(LayoutShape.allCases) { shape in
                        shapeChoice(shape)
                    }
                }

                if target.shape.wrappedValue == .rectangle {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("网格大小"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            ForEach(1...4, id: \.self) { size in
                                choiceChip(
                                    title: "\(size)×\(size)",
                                    subtitle: size * size <= 10 ? L("数字键") : L("方向键"),
                                    selected: target.rectSize.wrappedValue == size
                                ) {
                                    target.rectSize.wrappedValue = size
                                }
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("环绕圆点数量（中心格子固定包含）"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(0...9, id: \.self) { count in
                                Button {
                                    target.circleCount.wrappedValue = count
                                } label: {
                                    Text("\(count)")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .frame(width: 28, height: 28)
                                        .foregroundStyle(target.circleCount.wrappedValue == count ? Color.white : Color.primary.opacity(0.8))
                                        .background(
                                            Circle()
                                                .fill(target.circleCount.wrappedValue == count ? Color.accentColor : Color.primary.opacity(0.06))
                                        )
                                        .overlay(
                                            Circle()
                                                .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Text(Lf("共 %d 个可填写的格子（含中心）", target.circleCount.wrappedValue + 1))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                sizeSection
                folderSizeSection
                layoutPreviewSection
                colorSection
            }
            .padding(28)
            .frame(maxWidth: 760, alignment: .leading)
        }
        .onAppear {
            if let id = selectedPresetID, model.presetIndex(id: id) == nil {
                selectedPresetID = nil
            }
        }
    }

    private var targetPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(L("调整对象"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Picker("", selection: $selectedPresetID) {
                    Text(L("全局默认")).tag(UUID?.none)
                    ForEach(model.settings.presets) { preset in
                        Text(preset.localizedName).tag(Optional(preset.id))
                    }
                }
                .labelsHidden()
                .frame(width: 240)
                Spacer()
                if !target.isGlobalDefault {
                    if target.hasOverrides {
                        Text(Lf("已单独设置 %d 项", target.overrideCount))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    } else {
                        Text(L("跟随全局默认"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Button(L("全部跟随全局")) {
                        target.resetAll()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                    .disabled(!target.hasOverrides)
                }
            }
            Text(L("每个预设可以单独覆盖布局、格子数量、配色与面板大小；未单独设置的项跟随全局默认。选择「全局默认」会修改所有预设的初始值。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private func shapeChoice(_ shape: LayoutShape) -> some View {
        let selected = target.shape.wrappedValue == shape
        return Button {
            target.shape.wrappedValue = shape
        } label: {
            HStack(spacing: 12) {
                Image(systemName: shape == .rectangle ? "square.grid.3x3.fill" : "circle.hexagongrid.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.primary.opacity(0.7))
                VStack(alignment: .leading, spacing: 2) {
                    Text(shape == .rectangle ? L("矩形布局") : L("圆形布局"))
                        .font(.system(size: 13, weight: .semibold))
                    Text(shape == .rectangle ? L("1×1 至 4×4 网格") : L("中心格子 + 0–9 个环绕圆点"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.10) : Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? Color.accentColor.opacity(0.75) : Color.primary.opacity(0.10), lineWidth: selected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func choiceChip(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(selected ? Color.accentColor : Color.primary)
            .frame(width: 72, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? Color.accentColor.opacity(0.75) : Color.primary.opacity(0.10), lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var sizeSection: some View {
        let scale = target.panelScale.wrappedValue
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("面板大小"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int((scale * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            Slider(
                value: target.panelScale,
                in: LayoutEngine.panelScaleRange,
                step: 0.05
            )
            HStack {
                Text(L("小"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button(target.isGlobalDefault ? L("恢复默认（100%）") : L("跟随全局设置")) {
                    target.resetPanelScale()
                }
                .buttonStyle(.link)
                .font(.system(size: 11))
                Spacer()
                Text(L("大"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var folderSizeSection: some View {
        let scale = target.folderScale.wrappedValue
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("文件夹面板大小"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int((scale * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            Slider(
                value: target.folderScale,
                in: LayoutEngine.folderScaleRange,
                step: 0.05
            )
            HStack {
                Text(L("小"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button(target.isGlobalDefault ? L("恢复默认（100%）") : L("跟随全局设置")) {
                    target.resetFolderScale()
                }
                .buttonStyle(.link)
                .font(.system(size: 11))
                Spacer()
                Text(L("大"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Text(L("独立于主面板大小，只影响展开后的 4×4 文件夹卡片。文件夹卡片会在文件夹所在方位就近展开，并自动保持在屏幕内。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var layoutPreviewSection: some View {
        let settings = target.effective
        let previewPreset = target.preset ?? model.globalPreset
        let geometry = LayoutEngine.geometry(for: settings)
        return HStack(alignment: .center, spacing: 26) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
                SettingsLayoutPreview(
                    settings: settings,
                    preset: previewPreset,
                    selectedSlot: .constant(-1),
                    interactive: false
                )
                .padding(12)
            }
            .frame(width: 260, height: 260)

            VStack(alignment: .leading, spacing: 10) {
                Text(target.isGlobalDefault ? L("当前预览") : Lf("当前预览 · %@", target.displayName))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(Lf("%@ · %d 个格子", settings.shape.title, geometry.slotCount))
                    .font(.system(size: 17, weight: .bold))
                infoRow(L("数字键"), geometry.numberKeys.contains(where: { $0 != nil }) ? L("可用（3×3 对应小键盘）") : L("格子超过 10 个，使用方向键选择"))
                infoRow(L("方向键"), L("按空间方向移动高亮"))
                infoRow(L("中心位置"), geometry.shape == .circle ? L("中心格子始终存在") : (settings.rectSize % 2 == 1 ? L("中间格子即中心") : L("偶数网格以几何中心对齐")))
                infoRow(L("面板背景"), L("完全透明，直接浮在当前桌面之上"))
                infoRow(L("文件夹"), L("在文件夹所在方位就近展开，大小可独立调整"))
                Text(L("在上方切换「调整对象」，可以为全局默认或任意应用预设分别设置这些选项。"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 108, alignment: .leading)
            Text(value)
                .font(.system(size: 11))
                .foregroundStyle(.primary.opacity(0.85))
        }
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("配色"))
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button(target.isGlobalDefault ? L("恢复默认配色") : L("跟随全局配色")) {
                    target.resetColors()
                }
                .buttonStyle(.link)
                .font(.system(size: 11))
            }
            VStack(spacing: 0) {
                colorRow(L("格子背景"), target.slotColor)
                Divider()
                colorRow(L("图标颜色"), target.textColor)
                Divider()
                colorRow(L("高亮 / 选中"), target.highlightColor)
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            )
        }
    }

    private func colorRow(_ title: String, _ selection: Binding<Color>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
            Spacer()
            ColorPicker(
                "",
                selection: selection,
                supportsOpacity: true
            )
            .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

// MARK: - Layout preview

struct SettingsLayoutPreview: View {
    let settings: AppSettings
    let preset: AppPreset
    @Binding var selectedSlot: Int
    var interactive: Bool = true
    var onRootPick: ((Int) -> Void)? = nil
    var dragPayload: ((Int) -> String?)? = nil
    var onDrop: ((String, Int) -> Bool)? = nil
    var cellSize: CGFloat = 44
    var gap: CGFloat = 8

    @State private var dropTargetIndex: Int?

    var body: some View {
        let geometry = LayoutEngine.geometry(for: settings, cellSize: cellSize, gap: gap)

        ZStack {
            ForEach(geometry.centers.indices, id: \.self) { index in
                let content = index < preset.slots.count ? preset.slots[index] : SlotContent()
                let selected = interactive && selectedSlot == index

                slotView(content: content, index: index, selected: selected)
                .position(geometry.centers[index])
            }

        }
        .frame(width: geometry.areaSize.width, height: geometry.areaSize.height)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.95, green: 0.78, blue: 0.63),
                            Color(red: 0.61, green: 0.70, blue: 0.76),
                            Color(red: 0.30, green: 0.46, blue: 0.58)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
        )
        .compositingGroup()
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
    }

    @ViewBuilder
    private func slotView(content: SlotContent, index: Int, selected: Bool) -> some View {
        let base = PanelSlotView(
            content: content,
            selected: selected,
            cellSize: cellSize,
            settings: settings,
            onHover: {},
            onTap: {
                if interactive {
                    selectedSlot = index
                    onRootPick?(index)
                }
            }
        )

        if interactive, let onDrop {
            Group {
                if content.isConfigured, let token = dragPayload?(index) {
                    base.draggable(token)
                } else {
                    base
                }
            }
            .overlay {
                if dropTargetIndex == index {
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
                return onDrop(token, index)
            } isTargeted: { targeted in
                if targeted {
                    dropTargetIndex = index
                } else if dropTargetIndex == index {
                    dropTargetIndex = nil
                }
            }
        } else {
            base
        }
    }
}

// MARK: - Presets

struct PresetsSettingsView: View {
    @ObservedObject var model: AppModel
    @Binding var selectedPresetID: UUID?
    @Binding var selectedSlot: Int
    @State private var showPicker = false

    var body: some View {
        HStack(spacing: 0) {
            presetList
            Divider()
            editor
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            if selectedPresetID == nil {
                selectedPresetID = model.globalPresetID
            }
        }
        .onChange(of: model.settings.presets) { _ in
            if let id = selectedPresetID, model.presetIndex(id: id) == nil {
                selectedPresetID = model.globalPresetID
                selectedSlot = 0
            }
        }
        .sheet(isPresented: $showPicker) {
            AppPickerView(
                existingBundleIDs: Set(model.settings.presets.compactMap { $0.bundleID })
            ) { entry in
                addPreset(entry)
            }
        }
        .background(PresetUndoKeyMonitor(model: model))
    }

    private var presetList: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.settings.presets) { preset in
                        presetRow(preset)
                    }
                }
                .padding(8)
            }
            Divider()
            Button {
                showPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text(L("添加应用预设…"))
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                }
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(width: 200)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.35))
    }

    private func presetRow(_ preset: AppPreset) -> some View {
        let selected = selectedPresetID == preset.id
        return Button {
            selectedPresetID = preset.id
            selectedSlot = 0
        } label: {
            HStack(spacing: 9) {
                PresetIconView(bundleID: preset.bundleID, size: 22)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(preset.localizedName)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .lineLimit(1)
                    Text(preset.isGlobal ? L("未匹配应用时使用") : (preset.bundleID ?? ""))
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Color.accentColor : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.13) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var editor: some View {
        if let id = selectedPresetID, let binding = model.presetBinding(id: id) {
            PresetEditorView(
                model: model,
                preset: binding,
                selectedSlot: $selectedSlot,
                onDelete: {
                    model.deletePreset(id: id)
                    selectedPresetID = model.globalPresetID
                    selectedSlot = 0
                }
            )
            .id(id)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 26))
                    .foregroundStyle(.tertiary)
                Text(L("选择一个预设"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func addPreset(_ entry: AppEntry) {
        let id = model.addAppPreset(bundleID: entry.bundleID, name: entry.name)
        selectedPresetID = id
        selectedSlot = 0
    }
}

struct PresetIconView: View {
    let bundleID: String?
    let size: CGFloat

    var body: some View {
        if bundleID == nil {
            Image(systemName: "globe")
                .font(.system(size: size * 0.85, weight: .medium))
                .foregroundStyle(Color.accentColor)
        } else if let image = appIconImage(forBundleID: bundleID) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "app.fill")
                .font(.system(size: size * 0.8))
                .foregroundStyle(.secondary)
        }
    }
}

private struct FolderLayoutRequest: Equatable {
    let capacity: Int
    let columns: Int
}

private enum DynamicSheet: Identifiable {
    case format(DynamicDateKind)
    case calculator

    var id: String {
        switch self {
        case .format(let kind): return "format-\(kind.rawValue)"
        case .calculator: return "calculator"
        }
    }
}

struct PresetEditorView: View {
    @ObservedObject var model: AppModel
    @Binding var preset: AppPreset
    @Binding var selectedSlot: Int
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false
    @State private var showRemoveFolderConfirm = false
    @State private var showFolderResizeConfirm = false
    @State private var pendingFolderLayout: FolderLayoutRequest?
    @State private var selectedFolderItem: Int?
    @State private var selectedSubfolderItem: Int?
    @StateObject private var textEditorController = SlotTextEditorController()
    @StateObject private var slotShortcutRecorder = ShortcutRecorder()
    @StateObject private var actionRecorder = ShortcutRecorder()
    @State private var dynamicSheet: DynamicSheet?

    /// Global settings with this preset's layout / color / size overrides.
    private var effectiveSettings: AppSettings {
        model.settings.resolved(for: preset)
    }

    private var geometry: LayoutGeometry {
        LayoutEngine.geometry(for: effectiveSettings)
    }

    private var slotCount: Int {
        geometry.slotCount
    }

    private var safeSlot: Int {
        min(max(selectedSlot, 0), max(slotCount - 1, 0))
    }

    private var lineCount: Int {
        let text = readSlot().text
        guard !text.isEmpty else { return 0 }
        return text.components(separatedBy: "\n").count
    }

    private var rootSlot: SlotContent {
        let index = safeSlot
        return index < preset.slots.count ? preset.slots[index] : SlotContent()
    }

    /// Path from the selected root slot down to the slot currently being
    /// edited. One index is a root slot, two a folder child, three a grandchild.
    private var activePath: [Int] {
        var path = [safeSlot]
        guard let folderItem = selectedFolderItem, rootSlot.isFolder,
              rootSlot.folderItems?.indices.contains(folderItem) == true else { return path }
        path.append(folderItem)
        if let subfolderItem = selectedSubfolderItem,
           let child = rootSlot.folderItems?[safe: folderItem], child.isFolder,
           child.folderItems?.indices.contains(subfolderItem) == true {
            path.append(subfolderItem)
        }
        return path
    }

    private var activeFolderItem: Int? { activePath.count >= 2 ? activePath[1] : nil }
    private var activeSubfolderItem: Int? { activePath.count >= 3 ? activePath[2] : nil }
    private var isEditingFolderItem: Bool { activePath.count >= 2 }

    /// The second-level folder currently selected inside the root folder, if
    /// any. Used to show its children preview below the root folder preview.
    private var activeChildFolder: SlotContent? {
        guard let folderItem = activeFolderItem,
              let child = rootSlot.folderItems?[safe: folderItem],
              child.isFolder else { return nil }
        return child
    }

    private var folderCapacityBinding: Binding<Int> {
        Binding(
            get: { readSlot().effectiveFolderCapacity },
            set: { newValue in
                requestFolderLayout(
                    capacity: newValue,
                    columns: min(readSlot().effectiveFolderColumns, newValue)
                )
            }
        )
    }

    private var folderColumnsBinding: Binding<Int> {
        Binding(
            get: { readSlot().effectiveFolderColumns },
            set: { newValue in
                requestFolderLayout(
                    capacity: readSlot().effectiveFolderCapacity,
                    columns: newValue
                )
            }
        )
    }

    private func readSlot() -> SlotContent {
        preset.content(at: activePath) ?? rootSlot
    }

    private func writeSlot(_ content: SlotContent) {
        let index = safeSlot
        var updated = preset
        while updated.slots.count <= index {
            updated.slots.append(SlotContent(icon: "square.dashed", text: ""))
        }
        guard updated.setContent(content, at: activePath) else { return }
        preset = updated
    }

    private var iconBinding: Binding<String> {
        Binding(
            get: { readSlot().icon },
            set: { newValue in
                var slot = readSlot()
                slot.icon = newValue
                writeSlot(slot)
            }
        )
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { readSlot().text },
            set: { newValue in
                var slot = readSlot()
                slot.text = newValue
                writeSlot(slot)
            }
        )
    }

    private var labelBinding: Binding<String> {
        Binding(
            get: { readSlot().label },
            set: { newValue in
                var slot = readSlot()
                slot.label = String(newValue.prefix(12))
                writeSlot(slot)
            }
        )
    }

    private var postInsertBinding: Binding<PostInsertAction> {
        Binding(
            get: { readSlot().postInsert },
            set: { newValue in
                var slot = readSlot()
                guard slot.postInsert != newValue else { return }
                model.recordPresetUndo()
                slot.postInsert = newValue
                writeSlot(slot)
            }
        )
    }

    private var rootFolderSelectionBinding: Binding<Int?> {
        Binding(
            get: { selectedFolderItem },
            set: { newValue in
                selectedFolderItem = newValue
                selectedSubfolderItem = nil
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                HStack(alignment: .top, spacing: 22) {
                    VStack(spacing: 10) {
                        SettingsLayoutPreview(
                            settings: effectiveSettings,
                            preset: preset,
                            selectedSlot: $selectedSlot,
                            interactive: true,
                            onRootPick: { _ in
                                selectedFolderItem = nil
                                selectedSubfolderItem = nil
                            },
                            dragPayload: rootDragPayload,
                            onDrop: { token, target in
                                handleDrop(token: token, targetPath: [target])
                            },
                            cellSize: 34,
                            gap: 6
                        )
                        if rootSlot.isFolder {
                            FolderChildrenPreview(
                                settings: effectiveSettings,
                                folder: rootSlot,
                                folderPath: [safeSlot],
                                selectedItem: rootFolderSelectionBinding,
                                dragPayload: childDragPayload(folderPath: [safeSlot]),
                                onDrop: { token, target in
                                    handleDrop(token: token, targetPath: [safeSlot, target])
                                }
                            )
                            if let folderItem = activeFolderItem, let childFolder = activeChildFolder {
                                FolderChildrenPreview(
                                    settings: effectiveSettings,
                                    folder: childFolder,
                                    folderPath: [safeSlot, folderItem],
                                    selectedItem: $selectedSubfolderItem,
                                    dragPayload: childDragPayload(folderPath: [safeSlot, folderItem]),
                                    onDrop: { token, target in
                                        handleDrop(
                                            token: token,
                                            targetPath: [safeSlot, folderItem, target]
                                        )
                                    }
                                )
                            }
                            Text(L("点击编辑 · 拖动排序 · 文件夹最多嵌套 2 层"))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        } else {
                            Text(L("点击编辑 · 拖动排序 · 可拖到文件夹中"))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                    )

                    slotEditor
                }
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .onChange(of: effectiveSettings.shape) { _ in clampSlot() }
        .onChange(of: effectiveSettings.rectSize) { _ in clampSlot() }
        .onChange(of: effectiveSettings.circleCount) { _ in clampSlot() }
        .onChange(of: selectedSlot) { _ in
            clampSlot()
            validateSelection()
        }
        .onChange(of: preset.id) { _ in
            selectedFolderItem = nil
            selectedSubfolderItem = nil
        }
        .onAppear {
            applyEditRequestIfNeeded()
        }
        .onChange(of: model.settingsEditRequest) { _ in
            applyEditRequestIfNeeded()
        }
        .onDisappear {
            slotShortcutRecorder.cancel()
            actionRecorder.cancel()
        }
        .alert(L("删除应用预设？"), isPresented: $showDeleteConfirm) {
            Button(L("取消"), role: .cancel) {}
            Button(L("删除"), role: .destructive) { onDelete() }
        } message: {
            Text(Lf("“%@”的所有格子内容将被删除。", preset.localizedName))
        }
        .alert(L("取消文件夹？"), isPresented: $showRemoveFolderConfirm) {
            Button(L("取消"), role: .cancel) {}
            Button(L("取消文件夹"), role: .destructive) { removeFolder() }
        } message: {
            Text(L("文件夹内的所有子格内容都会被删除，可用 ⌘Z 撤销。"))
        }
        .alert(L("减少文件夹容量？"), isPresented: $showFolderResizeConfirm) {
            Button(L("取消"), role: .cancel) { pendingFolderLayout = nil }
            Button(L("减少容量"), role: .destructive) {
                if let request = pendingFolderLayout {
                    applyFolderLayout(request)
                }
            }
        } message: {
            Text(L("超出新容量的已设置子格将被删除，可用 ⌘Z 撤销。"))
        }
        .sheet(item: $dynamicSheet) { sheet in
            switch sheet {
            case .format(let kind):
                DynamicFormatSheet(kind: kind) { pattern in
                    insertDynamicToken(kind: kind, format: pattern)
                }
            case .calculator:
                DynamicCalculatorSheet { expression in
                    textEditorController.insert("{calc:\(expression)}")
                }
            }
        }
    }

    /// Menu content for inserting date/time/calculator placeholders. Each
    /// sample is rendered with the current date and locale so the chosen
    /// format is immediately obvious.
    @ViewBuilder
    private var dynamicContentMenu: some View {
        ForEach(DynamicDateKind.allCases) { kind in
            Menu(kind.title) {
                ForEach(kind.presetFormats, id: \.self) { pattern in
                    Button("\(DynamicText.sample(kind: kind, format: pattern))  ·  \(pattern)") {
                        insertDynamicToken(kind: kind, format: pattern)
                    }
                }
                Divider()
                Button(L("自定义格式…")) {
                    dynamicSheet = .format(kind)
                }
            }
        }
        Divider()
        Button(L("光标位置（{|}）")) {
            textEditorController.insert("{|}")
        }
        Menu(L("计算器")) {
            Button(L("每次填入时输入算式")) {
                textEditorController.insert("{calc}")
            }
            Button(L("固定算式…")) {
                dynamicSheet = .calculator
            }
        }
    }

    private func insertDynamicToken(kind: DynamicDateKind, format: String) {
        let trimmed = format.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = trimmed.isEmpty ? kind.defaultFormat : trimmed
        textEditorController.insert("{\(kind.token):\(pattern)}")
    }

    private var header: some View {
        HStack(spacing: 12) {
            PresetIconView(bundleID: preset.bundleID, size: 28)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
            VStack(alignment: .leading, spacing: 2) {
                if preset.isGlobal {
                    Text(preset.localizedName)
                        .font(.system(size: 19, weight: .bold))
                } else {
                    TextField(L("预设名称"), text: Binding(
                        get: { preset.name },
                        set: { newValue in
                            guard preset.name != newValue else { return }
                            var updated = preset
                            updated.name = newValue
                            preset = updated
                        }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 19, weight: .bold))
                    .frame(maxWidth: 260)
                    .help(L("点击修改预设名称"))
                }
                Text(preset.isGlobal ? L("当没有匹配到应用预设时使用") : (preset.bundleID ?? ""))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                model.undoPresetEdit()
            } label: {
                Label(L("撤销"), systemImage: "arrow.uturn.backward")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .disabled(!model.canUndo)
            .help(L("撤销上一步格子调整（⌘Z）"))
            Button {
                model.redoPresetEdit()
            } label: {
                Label(L("重做"), systemImage: "arrow.uturn.forward")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .disabled(!model.canRedo)
            .help(L("重做上一步格子调整（⇧⌘Z）"))
            Button {
                compactCurrentContainer()
            } label: {
                Label(L("整理空位"), systemImage: "arrow.up.to.line")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .help(L("把已设置的格子移到前面，空位放到最后"))
            if !preset.isGlobal {
                Button {
                    showDeleteConfirm = true
                } label: {
                    Label(L("删除预设"), systemImage: "trash")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            }
        }
    }

    private var folderLayoutEditor: some View {
        let capacity = readSlot().effectiveFolderCapacity
        let columns = readSlot().effectiveFolderColumns
        let rows = (capacity + columns - 1) / columns

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(L("文件夹排布"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(Lf("%d 列 × %d 行 · %d 格", columns, rows, capacity))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                ForEach([2, 3, 4], id: \.self) { size in
                    let selected = capacity == size * size && columns == size
                    Button {
                        requestFolderLayout(capacity: size * size, columns: size)
                    } label: {
                        Text("\(size) × \(size)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.82))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Color.accentColor : Color.primary.opacity(0.055))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                Stepper(value: folderCapacityBinding, in: 1...SlotContent.maxFolderCapacity) {
                    HStack(spacing: 4) {
                        Text(L("容量"))
                        Text("\(capacity)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                    .font(.system(size: 11))
                }
                .controlSize(.small)
                Spacer(minLength: 0)
                Stepper(value: folderColumnsBinding, in: 1...min(SlotContent.maxFolderColumns, capacity)) {
                    HStack(spacing: 4) {
                        Text(L("列数"))
                        Text("\(columns)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                    .font(.system(size: 11))
                }
                .controlSize(.small)
            }

            Text(L("容量 1–16，列数 1–4，行数自动计算。面板中只显示已设置的子格，剩余空位会自动隐藏并紧凑排列。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var rootDragPayload: (Int) -> String? {
        { index in
            guard preset.slots[safe: index]?.isConfigured == true else { return nil }
            return PresetDragPayload.root(index).token
        }
    }

    private func childDragPayload(folderPath: [Int]) -> (Int) -> String? {
        { itemIndex in
            guard let folder = preset.content(at: folderPath), folder.isFolder,
                  folder.folderItems?[safe: itemIndex]?.isConfigured == true else { return nil }
            return PresetDragPayload(path: folderPath + [itemIndex])?.token
        }
    }

    private func requestFolderLayout(capacity: Int, columns: Int) {
        let folder = readSlot()
        guard folder.isFolder else { return }
        let newCapacity = min(max(capacity, 1), SlotContent.maxFolderCapacity)
        let newColumns = min(max(columns, 1), min(SlotContent.maxFolderColumns, newCapacity))
        guard newCapacity != folder.effectiveFolderCapacity
            || newColumns != folder.effectiveFolderColumns else { return }
        let items = folder.folderItems ?? []
        if newCapacity < items.count, items.dropFirst(newCapacity).contains(where: \.isConfigured) {
            pendingFolderLayout = FolderLayoutRequest(capacity: newCapacity, columns: newColumns)
            showFolderResizeConfirm = true
            return
        }
        applyFolderLayout(FolderLayoutRequest(capacity: newCapacity, columns: newColumns))
    }

    private func applyFolderLayout(_ request: FolderLayoutRequest) {
        let folder = readSlot()
        guard folder.isFolder else { return }
        var updated = folder
        var items = updated.folderItems ?? []
        if items.count > request.capacity {
            items = Array(items.prefix(request.capacity))
        }
        while items.count < request.capacity {
            items.append(.empty)
        }
        updated.folderItems = items
        updated.folderCapacity = request.capacity
        updated.folderColumns = request.columns
        if activePath.count == 1 {
            if let item = selectedFolderItem, item >= request.capacity {
                selectedFolderItem = nil
                selectedSubfolderItem = nil
            }
        } else if activePath.count == 2 {
            if let item = selectedSubfolderItem, item >= request.capacity {
                selectedSubfolderItem = nil
            }
        }
        pendingFolderLayout = nil
        model.recordPresetUndo()
        writeSlot(updated)
    }

    private func handleDrop(token: String, targetPath: [Int]) -> Bool {
        guard let payload = PresetDragPayload(token: token) else { return false }
        var updated = preset
        guard updated.drop(payload, on: targetPath) else { return false }
        if updated.slots != preset.slots {
            model.recordPresetUndo()
            preset = updated
        }
        select(path: targetPath)
        return true
    }

    private func select(path: [Int]) {
        guard let rootIndex = path.first else { return }
        selectedSlot = rootIndex
        selectedFolderItem = path.count >= 2 ? path[1] : nil
        selectedSubfolderItem = path.count >= 3 ? path[2] : nil
    }

    private func compactCurrentContainer() {
        var updated = preset
        if activePath.count == 3, let folderItem = activeFolderItem {
            let folderPath = [safeSlot, folderItem]
            updated.compactFolder(at: folderPath)
            guard updated.slots != preset.slots else { return }
            model.recordPresetUndo()
            preset = updated
            selectedSubfolderItem = updated.content(at: folderPath)?.visibleFolderIndices.first
        } else if activePath.count == 2 {
            let folderPath = [safeSlot]
            updated.compactFolder(at: folderPath)
            guard updated.slots != preset.slots else { return }
            model.recordPresetUndo()
            preset = updated
            selectedFolderItem = updated.content(at: folderPath)?.visibleFolderIndices.first
            selectedSubfolderItem = nil
        } else {
            updated.compactRootSlots()
            guard updated.slots != preset.slots else { return }
            model.recordPresetUndo()
            preset = updated
            selectedFolderItem = nil
            selectedSubfolderItem = nil
        }
    }

    private var slotEditor: some View {
        let slot = readSlot()
        let index = safeSlot
        let numberKey: String? = geometry.numberKeys.indices.contains(index) ? geometry.numberKeys[index] : nil
        let folderItemIndex = activeFolderItem
        let subfolderItemIndex = activeSubfolderItem
        let canBecomeFolder = activePath.count <= SlotContent.maxFolderDepth

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                if let folderItemIndex {
                    if let subfolderItemIndex {
                        Button {
                            selectedFolderItem = nil
                            selectedSubfolderItem = nil
                        } label: {
                            Label(L("文件夹"), systemImage: "chevron.left")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        Button {
                            selectedSubfolderItem = nil
                        } label: {
                            Text(Lf("子格 %d", folderItemIndex + 1))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        Text("›")
                            .foregroundStyle(.tertiary)
                        Text(Lf("子格 %d", subfolderItemIndex + 1))
                            .font(.system(size: 14, weight: .bold))
                    } else {
                        Button {
                            selectedFolderItem = nil
                        } label: {
                            Label(L("文件夹"), systemImage: "chevron.left")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        Text(Lf("子格 %d", folderItemIndex + 1))
                            .font(.system(size: 14, weight: .bold))
                    }
                } else {
                    Text(rootSlot.isFolder ? Lf("文件夹 · 第 %d 格", index + 1) : Lf("格子 %d", index + 1))
                        .font(.system(size: 14, weight: .bold))
                    if let numberKey {
                        Text(L("数字键"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        KeycapView(text: numberKey, fontSize: 11)
                    }
                }
                Spacer()
                if activePath.count >= 2,
                   let parent = preset.content(at: Array(activePath.dropLast())), parent.isFolder {
                    Text(Lf("已设置 %d / %d", parent.visibleFolderItems.count, parent.effectiveFolderCapacity))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    Text(Lf("共 %d 个格子", slotCount))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                if slot.isFolder {
                    Label(
                        activePath.count == 1
                            ? L("文件夹 · 最多嵌套 2 层")
                            : L("第 2 层文件夹 · 不可再嵌套"),
                        systemImage: "folder.fill"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    Spacer()
                    Button(L("取消文件夹…")) {
                        showRemoveFolderConfirm = true
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                } else if canBecomeFolder {
                    Label(L("普通格子"), systemImage: "circle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        convertToFolder()
                    } label: {
                        Label(L("设为文件夹"), systemImage: "folder.badge.plus")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                } else {
                    Label(L("最深层子格 · 不能再设为文件夹"), systemImage: "circle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.accentColor.opacity(slot.isFolder ? 0.09 : 0.04))
            )

            if slot.isFolder {
                folderLayoutEditor
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(slot.isFolder ? L("文件夹图标") : L("图标"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                IconPickerView(icon: iconBinding)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L("图标文字"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(slot.label.count)/12")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
                TextField(L("显示在图标上的短文字（可选）"), text: labelBinding)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                Text(L("最多 12 个字符，只用于在面板上辨认格子，不会填入应用。"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if slot.isFolder {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(Color.accentColor)
                        Text(L("这是文件夹，不会直接填入文字"))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    Text(L("在左侧预览中点击任意子格，即可设置该子格的图标、图标文字和填入内容。文件夹最多嵌套 2 层：顶层文件夹里的子格可以再设为文件夹，第 2 层文件夹里的子格不能再设为文件夹。"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("面板中只显示已设置的子格，未使用的空位会自动隐藏并紧凑排列；拖动可排序，也可以把子格拖到根格子上移出文件夹。"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 4) {
                        KeycapView(text: "→", fontSize: 11)
                        KeycapView(text: "↩", fontSize: 11)
                        KeycapView(text: "Esc", fontSize: 11)
                        Text(L("进入 / 返回文件夹"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.035))
                )
            } else {
                Divider()

                HStack(spacing: 10) {
                    Text(L("格子类型"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("", selection: isActionBinding) {
                        Text(L("填入文字")).tag(false)
                        Text(L("按键动作")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 180)
                }

                if slot.isAction {
                    actionEditor
                    Divider()
                    actionShortcutSection
                } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(L("填入的文字"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Menu {
                            dynamicContentMenu
                        } label: {
                            Label(L("动态内容"), systemImage: "sparkles")
                                .font(.system(size: 11))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help(L("插入日期、时间或计算器，填入时自动计算"))
                    }
                    SlotTextEditor(text: textBinding, controller: textEditorController)
                        .frame(minHeight: 96, maxHeight: 132)
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(nsColor: .textBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                    let preview = DynamicText.render(slot.text)
                    if DynamicText.requiresCalculatorInput(slot.text) {
                        Text(L("含 {calc}：在面板中选中该格后按 Return 输入算式，结果会与其余文字一起填入。"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if preview != slot.text {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("填入预览（按填入时的时间计算）"))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(preview)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(6)
                                .textSelection(.enabled)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.035))
                        )
                    }
                    Text(L("支持多行文字：按 Return 换行，也可以把光标移到需要的位置后点「插入换行」。"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("在文字中加入 {|} 可指定填入后光标停留的位置；「填入后」可选择紧接着自动按下的按键。"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            Text(L("填入后"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Picker("", selection: postInsertBinding) {
                                ForEach(PostInsertAction.allCases) { action in
                                    Text(action.title).tag(action)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }
                        .help(L("填入文字后，自动在目标应用按下所选按键"))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(L("填入快捷键"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if slotShortcutRecorder.isRecording {
                                HStack(spacing: 5) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text(L("正在录制"))
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                        HStack(spacing: 10) {
                            if let shortcut = slot.shortcut {
                                ShortcutKeycaps(shortcut: shortcut, fontSize: 13)
                            } else {
                                Text(L("未设置"))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if slotShortcutRecorder.isRecording {
                                Button(L("取消录制")) {
                                    slotShortcutRecorder.cancel()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            } else {
                                Button(L("录制快捷键")) {
                                    startRecordingSlotShortcut()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            if slot.shortcut != nil {
                                Button(L("清除")) {
                                    slotShortcutRecorder.cancel()
                                    var updated = readSlot()
                                    guard updated.shortcut != nil else { return }
                                    model.recordPresetUndo()
                                    updated.shortcut = nil
                                    writeSlot(updated)
                                }
                                .buttonStyle(.borderless)
                                .font(.system(size: 11))
                            }
                        }
                        if slotShortcutRecorder.isRecording {
                            Text(L("请按下新的组合键…按 Esc 取消。"))
                                .font(.system(size: 10))
                                .foregroundStyle(Color.accentColor)
                        } else {
                            Text(L("按下后直接填入此格子的文字，无需打开面板。需要包含一个普通按键（功能键除外时需带 ⌘ / ⌃ / ⌥ 之一）。"))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if slot.shortcut != nil, slot.trimmedText.isEmpty {
                            Text(L("这个格子还没有「填入的文字」：按下快捷键会直接透传给当前应用，不会由 Slot 填入。"))
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let hint = slotShortcutRecorder.hint {
                            Text(hint)
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                        }
                    }
                    HStack(spacing: 10) {
                        Text(Lf("%d 字 · %d 行", slot.text.count, lineCount))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            textEditorController.insertNewline()
                        } label: {
                            Label(L("插入换行"), systemImage: "return")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.borderless)
                        .disabled(slot.text.isEmpty)
                        Button(L("清空文字")) {
                            var updated = readSlot()
                            guard !updated.text.isEmpty else { return }
                            model.recordPresetUndo()
                            updated.text = ""
                            writeSlot(updated)
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11))
                    }
                }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: 340, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var isActionBinding: Binding<Bool> {
        Binding(
            get: { readSlot().isAction },
            set: { newValue in
                var updated = readSlot()
                guard updated.isAction != newValue else { return }
                actionRecorder.cancel()
                model.recordPresetUndo()
                if newValue {
                    if updated.action == nil {
                        updated.action = KeyAction(steps: [])
                    }
                } else {
                    updated.action = nil
                }
                writeSlot(updated)
            }
        )
    }

    private var actionSteps: [Shortcut] {
        readSlot().action?.steps ?? []
    }

    private var actionEditor: some View {
        let steps = actionSteps
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(L("按键序列"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if actionRecorder.isRecording {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L("正在录制"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    Button(L("取消录制")) {
                        actionRecorder.cancel()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else {
                    Button(L("添加一步")) {
                        startRecordingActionStep()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(steps.count >= 8)
                }
            }
            if steps.isEmpty {
                Text(L("还没有按键步骤。点击「添加一步」并按下组合键，例如 ⌘/ 或 ⇧⌥F。"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(spacing: 8) {
                            Text(Lf("第 %d 步", index + 1))
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .leading)
                            ShortcutKeycaps(shortcut: step, fontSize: 13)
                            Spacer(minLength: 0)
                            if !actionRecorder.isRecording {
                                Button(L("删除")) {
                                    removeActionStep(at: index)
                                }
                                .buttonStyle(.borderless)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.035))
                        )
                    }
                }
            }
            if let hint = actionRecorder.hint {
                Text(hint)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
            Text(L("选中该格子或按下它的填入快捷键时，会依次向当前应用发送这些按键。例如 ⌘/ 切换注释、⇧⌥F 格式化文档；多步用于 ⌘K → ⌘C 这类组合命令。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actionShortcutSection: some View {
        let shortcut = readSlot().shortcut
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(L("填入快捷键"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if slotShortcutRecorder.isRecording {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L("正在录制"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            HStack(spacing: 10) {
                if let shortcut {
                    ShortcutKeycaps(shortcut: shortcut, fontSize: 13)
                } else {
                    Text(L("未设置"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if slotShortcutRecorder.isRecording {
                    Button(L("取消录制")) {
                        slotShortcutRecorder.cancel()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else {
                    Button(L("录制快捷键")) {
                        startRecordingSlotShortcut()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                if shortcut != nil {
                    Button(L("清除")) {
                        slotShortcutRecorder.cancel()
                        var updated = readSlot()
                        guard updated.shortcut != nil else { return }
                        model.recordPresetUndo()
                        updated.shortcut = nil
                        writeSlot(updated)
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                }
            }
            if slotShortcutRecorder.isRecording {
                Text(L("请按下新的组合键…按 Esc 取消。"))
                    .font(.system(size: 10))
                    .foregroundStyle(Color.accentColor)
            } else {
                Text(L("按下后直接向当前应用发送此格子的按键动作，无需打开面板。需要包含一个普通按键（功能键除外时需带 ⌘ / ⌃ / ⌥ 之一）。"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let hint = slotShortcutRecorder.hint {
                Text(hint)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        }
    }

    private func startRecordingActionStep() {
        slotShortcutRecorder.cancel()
        actionRecorder.start(model: model) { shortcut in
            guard shortcut.keyCode != nil else {
                actionRecorder.hint = L("按键步骤需要包含一个普通按键")
                return
            }
            addActionStep(shortcut)
        }
    }

    private func addActionStep(_ shortcut: Shortcut) {
        var updated = readSlot()
        var action = updated.action ?? KeyAction(steps: [])
        guard action.steps.count < 8 else { return }
        model.recordPresetUndo()
        action.steps.append(shortcut)
        updated.action = action
        writeSlot(updated)
    }

    private func removeActionStep(at index: Int) {
        var updated = readSlot()
        guard var action = updated.action, action.steps.indices.contains(index) else { return }
        model.recordPresetUndo()
        action.steps.remove(at: index)
        updated.action = action
        writeSlot(updated)
    }

    private func convertToFolder() {
        guard activePath.count <= SlotContent.maxFolderDepth else { return }
        var updated = readSlot()
        guard !updated.isFolder else { return }
        updated.folderItems = (0..<SlotContent.defaultFolderCapacity).map { _ in .empty }
        updated.folderCapacity = SlotContent.defaultFolderCapacity
        updated.folderColumns = SlotContent.defaultFolderColumns
        if updated.trimmedIcon.isEmpty || updated.icon == "circle.fill" || updated.icon == "square.dashed" {
            updated.icon = "folder.fill"
        }
        selectedSubfolderItem = nil
        model.recordPresetUndo()
        writeSlot(updated)
    }

    private func removeFolder() {
        var updated = readSlot()
        guard updated.isFolder else { return }
        updated.folderItems = nil
        updated.folderCapacity = nil
        updated.folderColumns = nil
        if updated.icon == "folder.fill" {
            updated.icon = "circle.fill"
        }
        selectedSubfolderItem = nil
        model.recordPresetUndo()
        writeSlot(updated)
    }

    private func startRecordingSlotShortcut() {
        actionRecorder.cancel()
        slotShortcutRecorder.start(model: model) { newShortcut in
            guard newShortcut.keyCode != nil else {
                slotShortcutRecorder.hint = L("格子快捷键需要包含一个普通按键")
                return
            }
            if newShortcut == model.settings.shortcut || newShortcut == model.settings.captureShortcut {
                slotShortcutRecorder.hint = L("不能与呼出面板或保存文字的快捷键相同")
                return
            }
            let currentPresetID = preset.id
            let currentPath = activePath
            if model.directSlotShortcuts().contains(where: { item in
                item.shortcut == newShortcut
                    && !(item.presetID == currentPresetID && item.path == currentPath)
            }) {
                slotShortcutRecorder.hint = L("该快捷键已被其他格子使用")
                return
            }
            var updated = readSlot()
            guard updated.shortcut != newShortcut else { return }
            model.recordPresetUndo()
            updated.shortcut = newShortcut
            writeSlot(updated)
        }
    }

    private func applyEditRequestIfNeeded() {
        guard let request = model.settingsEditRequest, request.presetID == preset.id else { return }
        selectedSlot = request.path.first ?? 0
        selectedFolderItem = request.path.count >= 2 ? request.path[1] : nil
        selectedSubfolderItem = request.path.count >= 3 ? request.path[2] : nil
        validateSelection()
        DispatchQueue.main.async {
            if model.settingsEditRequest?.id == request.id {
                model.settingsEditRequest = nil
            }
        }
    }

    /// Clear child selections that no longer exist after switching the root
    /// slot or changing the preset. Valid selection paths are preserved so a
    /// drag that moves focus into a new branch can select the drop target.
    private func validateSelection() {
        guard let slot = preset.slots[safe: safeSlot], slot.isFolder else {
            selectedFolderItem = nil
            selectedSubfolderItem = nil
            return
        }
        guard let folderItem = selectedFolderItem,
              let child = slot.folderItems?[safe: folderItem] else {
            selectedFolderItem = nil
            selectedSubfolderItem = nil
            return
        }
        if let subfolderItem = selectedSubfolderItem,
           (!child.isFolder || child.folderItems?[safe: subfolderItem] == nil) {
            selectedSubfolderItem = nil
        }
    }

    private func clampSlot() {
        let count = max(slotCount, 1)
        if selectedSlot >= count {
            selectedSlot = count - 1
        } else if selectedSlot < 0 {
            selectedSlot = 0
        }
    }
}

/// Routes ⌘Z / ⇧⌘Z to the preset undo stack when the preset editor is on
/// screen and the focused text view has no edit of its own to undo.
private struct PresetUndoKeyMonitor: NSViewRepresentable {
    @ObservedObject var model: AppModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.view = view
        context.coordinator.install()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.model = model
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.uninstall()
    }

    final class Coordinator {
        var model: AppModel
        weak var view: NSView?
        private var monitor: Any?

        init(model: AppModel) {
            self.model = model
        }

        func install() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }

        func uninstall() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard event.window === view?.window,
                  event.charactersIgnoringModifiers?.lowercased() == "z" else { return event }
            let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
            switch modifiers {
            case [.command, .shift]:
                if textViewCanUndo(redo: true) { return event }
                guard model.canRedo else { return event }
                model.redoPresetEdit()
                return nil
            case [.command]:
                if textViewCanUndo(redo: false) { return event }
                guard model.canUndo else { return event }
                model.undoPresetEdit()
                return nil
            default:
                return event
            }
        }

        /// Text fields and the slot editor use the window's undo manager; only
        /// when they have nothing left to undo does the shortcut fall through
        /// to structural preset undo.
        private func textViewCanUndo(redo: Bool) -> Bool {
            guard let textView = view?.window?.firstResponder as? NSTextView,
                  let undoManager = textView.undoManager else { return false }
            return redo ? undoManager.canRedo : undoManager.canUndo
        }
    }
}

// MARK: - Shortcut

private struct DynamicFormatSheet: View {
    let kind: DynamicDateKind
    let onInsert: (String) -> Void
    @State private var format: String
    @Environment(\.dismiss) private var dismiss

    init(kind: DynamicDateKind, onInsert: @escaping (String) -> Void) {
        self.kind = kind
        self.onInsert = onInsert
        _format = State(initialValue: kind.defaultFormat)
    }

    private var trimmedFormat: String {
        format.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var effectiveFormat: String {
        trimmedFormat.isEmpty ? kind.defaultFormat : trimmedFormat
    }

    private var preview: String {
        DynamicText.format(Date(), pattern: effectiveFormat)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Lf("自定义%@格式", kind.title))
                .font(.system(size: 15, weight: .bold))
            TextField(L("格式（例如 yyyy-MM-dd）"), text: $format)
                .textFieldStyle(.roundedBorder)
            Text(L("占位符：yyyy 年、MM 月、dd 日、HH 时（24 小时制）、hh 时（12 小时制）、mm 分、ss 秒、EEEE 星期、a 上午 / 下午。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(L("预览"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(preview)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
            HStack {
                Spacer()
                Button(L("取消")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L("插入")) {
                    onInsert(effectiveFormat)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

private struct DynamicCalculatorSheet: View {
    let onInsert: (String) -> Void
    @State private var expression = ""
    @Environment(\.dismiss) private var dismiss

    private var trimmed: String {
        expression.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var result: String? {
        guard !trimmed.isEmpty else { return nil }
        return DynamicText.calculate(trimmed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("固定算式"))
                .font(.system(size: 15, weight: .bold))
            TextField(L("表达式，例如 (1200 + 300) * 0.8"), text: $expression)
                .textFieldStyle(.roundedBorder)
            Text(L("支持 + - * / ^、括号和百分号 %，例如 1200*0.8 或 2^10。计算会在每次填入时重新进行。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(L("计算结果"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                if let result {
                    Text(result)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .textSelection(.enabled)
                } else {
                    Text(trimmed.isEmpty ? "—" : L("表达式无效"))
                        .font(.system(size: 12))
                        .foregroundStyle(trimmed.isEmpty ? Color.secondary : Color.red)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
            HStack {
                Spacer()
                Button(L("取消")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L("插入")) {
                    onInsert(trimmed)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(result == nil)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

struct ShortcutSettingsView: View {
    @ObservedObject var model: AppModel
    @StateObject private var recorder = ShortcutRecorder()
    @StateObject private var captureRecorder = ShortcutRecorder()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                shortcutCard
                captureCard
                tipCard
            }
            .padding(28)
            .frame(maxWidth: 700, alignment: .leading)
        }
        .onDisappear {
            recorder.cancel()
            captureRecorder.cancel()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("快捷键"))
                .font(.system(size: 19, weight: .bold))
            Text(L("设置呼出面板和保存选中文字的全局快捷键。"))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var recordButton: some View {
        if recorder.isRecording {
            Button(L("取消录制")) {
                recorder.cancel()
            }
            .buttonStyle(.bordered)
        } else {
            Button(L("录制新快捷键")) {
                captureRecorder.cancel()
                recorder.start(model: model) { newShortcut in
                    if newShortcut == model.settings.captureShortcut {
                        recorder.hint = L("不能与保存文字的快捷键相同")
                        return
                    }
                    model.settings.shortcut = newShortcut
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var shortcutCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L("当前快捷键"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if recorder.isRecording {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L("正在录制"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }

            HStack(spacing: 16) {
                ShortcutKeycaps(shortcut: model.settings.shortcut, fontSize: 19)
                Spacer()
                recordButton
            }

            if recorder.isRecording {
                Text(L("请按下新的组合键…纯修饰键快捷键请松开后生效，按 Esc 取消。"))
                    .font(.system(size: 11))
                    .foregroundStyle(Color.accentColor)
            } else {
                Text(L("默认是 ⌃⇧。纯修饰键快捷键至少需要两个修饰键（例如 ⌃⇧、⌥⌘）；带普通按键的快捷键至少需要 ⌘、⌃ 或 ⌥ 中的一个。"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let hint = recorder.hint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }

            Divider()

            HStack {
                Button(L("恢复默认（⌃⇧）")) {
                    recorder.cancel()
                    model.settings.shortcut = .defaultShortcut
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                Spacer()
                Text(L("快捷键对所有应用生效"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    recorder.isRecording ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.06),
                    lineWidth: recorder.isRecording ? 1.5 : 1
                )
        )
    }

    @ViewBuilder
    private var captureRecordButton: some View {
        if captureRecorder.isRecording {
            Button(L("取消录制")) {
                captureRecorder.cancel()
            }
            .buttonStyle(.bordered)
        } else {
            Button(L("录制新快捷键")) {
                recorder.cancel()
                captureRecorder.start(model: model) { newShortcut in
                    if newShortcut == model.settings.shortcut {
                        captureRecorder.hint = L("不能与呼出面板的快捷键相同")
                        return
                    }
                    model.settings.captureShortcut = newShortcut
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var captureCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L("保存选中文字"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if captureRecorder.isRecording {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L("正在录制"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }

            HStack(spacing: 16) {
                if let shortcut = model.settings.captureShortcut {
                    ShortcutKeycaps(shortcut: shortcut, fontSize: 19)
                } else {
                    Text(L("未设置"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                captureRecordButton
            }

            if captureRecorder.isRecording {
                Text(L("请按下新的组合键…纯修饰键快捷键请松开后生效，按 Esc 取消。"))
                    .font(.system(size: 11))
                    .foregroundStyle(Color.accentColor)
            } else {
                Text(L("按下后会把当前应用里选中的文字（取不到时用剪贴板文字）保存到匹配预设的第一个空位；不会修改剪贴板。"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let hint = captureRecorder.hint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }

            Divider()

            HStack {
                Button(L("清除快捷键")) {
                    captureRecorder.cancel()
                    model.settings.captureShortcut = nil
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .disabled(model.settings.captureShortcut == nil)
                Spacer()
                Text(L("可选；不设置则只使用手动添加入口"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    captureRecorder.isRecording ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.06),
                    lineWidth: captureRecorder.isRecording ? 1.5 : 1
                )
        )
    }

    private var tipCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 13))
                .foregroundStyle(.yellow)
            Text(L("如果快捷键没有反应，请先在「权限与使用」页面开启辅助功能权限。系统保留的快捷键可能无法被 Slot 使用，换一个组合即可。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }
}

final class ShortcutRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    @Published var hint: String?

    private weak var model: AppModel?
    private var monitor: Any?
    private var closeObserver: NSObjectProtocol?
    private var candidateFlags: CGEventFlags?
    private var onCaptured: ((Shortcut) -> Void)?

    private static let functionKeys: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111,
        105, 107, 113, 106, 64, 79, 80, 90
    ]

    func start(model: AppModel, onCaptured: @escaping (Shortcut) -> Void) {
        cancel()
        self.model = model
        self.onCaptured = onCaptured
        self.hint = nil
        self.candidateFlags = nil
        self.isRecording = true
        model.isRecordingShortcut = true

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, self.isRecording else { return event }
            return self.handle(event)
        }
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.cancel()
            }
        }
    }

    func cancel() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
            self.closeObserver = nil
        }
        if isRecording {
            isRecording = false
        }
        model?.isRecordingShortcut = false
        candidateFlags = nil
        onCaptured = nil
    }

    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
        model?.isRecordingShortcut = false
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        if event.type == .keyDown {
            if event.keyCode == 53 {
                cancel()
                return nil
            }
            let flags = Shortcut.cgFlags(from: event.modifierFlags)
            let isFunction = Self.functionKeys.contains(event.keyCode)
            let hasNonShift = flags.contains(.maskCommand) || flags.contains(.maskControl) || flags.contains(.maskAlternate)
            guard hasNonShift || (isFunction && (flags.isEmpty || flags == .maskShift)) else {
                hint = L("请至少使用 ⌘、⌃ 或 ⌥ 中的一个修饰键（功能键除外）")
                return nil
            }
            let label = Self.keyLabel(for: event)
            let shortcut = Shortcut(keyCode: event.keyCode, modifiers: flags.rawValue, keyLabel: label)
            finish(shortcut)
            return nil
        }

        if event.type == .flagsChanged {
            let flags = Shortcut.cgFlags(from: event.modifierFlags)
            if !flags.isEmpty {
                candidateFlags = (candidateFlags ?? []).union(flags)
            } else if let candidate = candidateFlags {
                candidateFlags = nil
                let normalized = candidate.intersection(Shortcut.modifierMask)
                let count = Shortcut(keyCode: nil, modifiers: normalized.rawValue, keyLabel: nil).modifierSymbols.count
                if count >= 2 {
                    finish(Shortcut(keyCode: nil, modifiers: normalized.rawValue, keyLabel: nil))
                } else {
                    hint = L("纯修饰键快捷键至少需要两个键（例如 ⌃⇧）")
                }
            }
            return nil
        }

        return event
    }

    private func finish(_ shortcut: Shortcut) {
        let callback = onCaptured
        cancel()
        callback?(shortcut)
    }

    private static func keyLabel(for event: NSEvent) -> String {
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
            if let characters = event.charactersIgnoringModifiers?.uppercased(), !characters.isEmpty,
               characters.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) {
                return characters
            }
            return "Key\(event.keyCode)"
        }
    }
}

// MARK: - Permission

struct PermissionSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("权限与使用"))
                        .font(.system(size: 19, weight: .bold))
                    Text(L("Slot 是一个菜单栏应用，所有功能都在本机完成。"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                LanguageChooser(model: model)
                permissionCard
                clipboardCard
                launchAtLoginCard
                backupCard
                usageCard
            }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
        }
    }

    private var clipboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.accentColor.opacity(0.12))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("剪贴板"))
                        .font(.system(size: 15, weight: .bold))
                    Text(L("粘贴后恢复原剪贴板"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { model.settings.restoreClipboard },
                    set: { model.settings.restoreClipboard = $0 }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel(L("粘贴后恢复原剪贴板"))
            }

            Text(L("默认开启：选格填入后，剪贴板保持原样，不会留下填入的文字。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(L("关闭后，选格文字会留在剪贴板，方便手动粘贴（未开启辅助功能权限时也可用这种方式）。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var launchAtLoginCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "power")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.accentColor.opacity(0.12))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("开机自动启动"))
                        .font(.system(size: 15, weight: .bold))
                    Text(L("登录 macOS 后自动启动 Slot"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { model.launchAtLoginActive },
                    set: { model.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel(L("开机自动启动"))
            }

            Text(L("需要把 Slot.app 放在「应用程序」文件夹。若移动了应用，请重新开启。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if model.launchAtLoginNeedsApproval {
                HStack(spacing: 8) {
                    Text(L("已注册，但还需要你在系统设置的「登录项」中允许 Slot。"))
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(L("打开登录项设置")) {
                        model.openLoginItemsSettings()
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                }
            }

            if let error = model.launchAtLoginError {
                Text(Lf("无法更新开机启动设置：%@", error))
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .onAppear { model.refreshLaunchAtLogin() }
    }

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("设置备份"))
                .font(.system(size: 15, weight: .bold))
            Text(L("所有设置都保存在本机。可以导出为 JSON 文件备份，也可以从备份文件恢复。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(L("导出设置…")) {
                    SettingsTransfer.export(from: model)
                }
                .buttonStyle(.bordered)
                Button(L("导入设置…")) {
                    SettingsTransfer.importSettings(into: model)
                }
                .buttonStyle(.bordered)
                Spacer()
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var permissionCard: some View {
        let trusted = model.accessibilityTrusted
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((trusted ? Color.green : Color.orange).opacity(0.15))
                    Image(systemName: trusted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(trusted ? Color.green : Color.orange)
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(L("辅助功能权限"))
                        .font(.system(size: 15, weight: .bold))
                    Text(trusted ? L("已授权，全局快捷键和自动粘贴可用") : L("尚未授权"))
                        .font(.system(size: 12))
                        .foregroundStyle(trusted ? Color.green : Color.orange)
                }
                Spacer()
                Text(trusted ? L("已开启") : L("未开启"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(trusted ? Color.green : Color.orange)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill((trusted ? Color.green : Color.orange).opacity(0.12))
                    )
            }

            Text(L("Slot 需要辅助功能权限来监听全局快捷键，并在你选择格子后向当前应用发送 ⌘V 自动粘贴文字。授权后即时生效，无需重启应用。"))
                .font(.system(size: 12))
                .foregroundStyle(.primary.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button(L("请求辅助功能权限")) {
                    model.requestAccessibilityPermission()
                }
                .buttonStyle(.borderedProminent)

                Button(L("打开系统设置")) {
                    model.openAccessibilitySettings()
                }
                .buttonStyle(.bordered)

                Button(L("重新检测")) {
                    model.refreshPermissions()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                Spacer()
            }

            if !trusted {
                Text(L("未授权时仍可通过菜单栏图标打开面板；默认不会改动剪贴板。关闭「粘贴后恢复原剪贴板」后，选格文字会留在剪贴板，可手动粘贴。"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var usageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("快速上手"))
                .font(.system(size: 15, weight: .bold))

            usageRow(title: L("呼出 / 收起面板"), content: {
                ShortcutKeycaps(shortcut: model.settings.shortcut, fontSize: 12)
            })
            usageRow(title: L("移动高亮"), content: {
                HStack(spacing: 4) {
                    KeycapView(text: "←", fontSize: 12)
                    KeycapView(text: "↑", fontSize: 12)
                    KeycapView(text: "↓", fontSize: 12)
                    KeycapView(text: "→", fontSize: 12)
                }
            })
            usageRow(title: L("数字键直接填入"), content: {
                Text(L("布局不超过 10 个格子时可用；3×3 对应小键盘排列"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            })
            usageRow(title: L("确认并填入"), content: {
                HStack(spacing: 4) {
                    KeycapView(text: "Space", fontSize: 12)
                    KeycapView(text: "↩", fontSize: 12)
                    Text(L("或点击格子"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            })
            usageRow(title: L("使用文件夹"), content: {
                Text(L("悬停或方向键移到文件夹即展开；按 → / ↩ 进入，Esc 返回"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            })
            usageRow(title: L("隐藏面板"), content: {
                KeycapView(text: "Esc", fontSize: 12)
            })

            Divider()

            Text(L("不同应用会自动匹配专属预设，没有匹配时使用全局预设。所有设置自动保存在本机。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private func usageRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 156, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Language chooser

struct LanguageChooser: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("界面语言"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(AppLanguage.allCases) { language in
                        let selected = model.settings.language == language
                        Button {
                            model.applyLanguage(language)
                        } label: {
                            Text(language.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.8))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(selected ? Color.accentColor : Color.primary.opacity(0.06))
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text(L("语言更改会立即生效。"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}
