import AppKit
import SwiftUI

struct OnboardingPillButtonStyle: ButtonStyle {
    var secondary: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.white.opacity(secondary ? 0.90 : 1.0))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        secondary
                            ? Color.white.opacity(configuration.isPressed ? 0.15 : 0.10)
                            : Color(red: 0.39, green: 0.47, blue: 1.0).opacity(configuration.isPressed ? 0.8 : 1.0)
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(secondary ? Color.white.opacity(0.18) : Color.white.opacity(0.12), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    let onFinish: (Bool) -> Void

    @State private var page: Int
    @State private var direction = 1
    @State private var keyMonitor: Any?

    private let pageCount = 5

    init(model: AppModel, initialPage: Int = 0, onFinish: @escaping (Bool) -> Void) {
        self.model = model
        self.onFinish = onFinish
        _page = State(initialValue: min(max(initialPage, 0), 4))
    }

    var body: some View {
        ZStack {
            backgroundView

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(L("语言"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.45))
                    ForEach(AppLanguage.allCases) { language in
                        let selected = model.settings.language == language
                        Button {
                            model.applyLanguage(language)
                        } label: {
                            Text(language.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(selected ? Color.white : Color.white.opacity(0.55))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(selected ? Color.white.opacity(0.18) : Color.clear)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(Color.white.opacity(selected ? 0.38 : 0.14), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Button(L("跳过")) {
                        onFinish(false)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.55))
                }
                .padding(.leading, 22)
                .padding(.trailing, 22)
                .padding(.top, 10)
                .frame(height: 44)

                ZStack {
                    currentPage
                        .id(page)
                        .transition(pageTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                bottomBar
            }
        }
        .frame(width: 780, height: 520)
        .preferredColorScheme(.dark)
        .gesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    if value.translation.width < -60 {
                        goNext()
                    } else if value.translation.width > 60 {
                        goPrev()
                    }
                }
        )
        .onAppear {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
                guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return event }
                if event.keyCode == 123 {
                    goPrev()
                    return nil
                }
                if event.keyCode == 124 {
                    goNext()
                    return nil
                }
                return event
            }
        }
        .onDisappear {
            if let keyMonitor {
                NSEvent.removeMonitor(keyMonitor)
                self.keyMonitor = nil
            }
        }
    }

    private var backgroundView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.075, green: 0.085, blue: 0.16),
                    Color(red: 0.045, green: 0.05, blue: 0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(red: 0.36, green: 0.46, blue: 1.0).opacity(0.22))
                .frame(width: 430, height: 430)
                .blur(radius: 95)
                .offset(x: -240, y: -190)
            Circle()
                .fill(Color(red: 0.58, green: 0.36, blue: 0.96).opacity(0.18))
                .frame(width: 390, height: 390)
                .blur(radius: 95)
                .offset(x: 260, y: 210)
        }
    }

    private var pageTransition: AnyTransition {
        let insertionEdge: Edge = direction >= 0 ? .trailing : .leading
        let removalEdge: Edge = direction >= 0 ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge).combined(with: .opacity),
            removal: .move(edge: removalEdge).combined(with: .opacity)
        )
    }

    @ViewBuilder
    private var currentPage: some View {
        switch page {
        case 0:
            welcomePage
        case 1:
            usagePage
        case 2:
            layoutPage
        case 3:
            permissionPage
        default:
            readyPage
        }
    }

    private var bottomBar: some View {
        HStack {
            Button(L("上一步")) {
                goPrev()
            }
            .buttonStyle(OnboardingPillButtonStyle(secondary: true))
            .opacity(page == 0 ? 0 : 1)
            .disabled(page == 0)

            Spacer()

            HStack(spacing: 7) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Button {
                        go(to: index)
                    } label: {
                        Capsule(style: .continuous)
                            .fill(index == page ? Color.white.opacity(0.92) : Color.white.opacity(0.22))
                            .frame(width: index == page ? 18 : 6, height: 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            if page == pageCount - 1 {
                Button(L("完成")) {
                    onFinish(false)
                }
                .buttonStyle(OnboardingPillButtonStyle())
            } else {
                Button(L("下一步")) {
                    goNext()
                }
                .buttonStyle(OnboardingPillButtonStyle())
            }
        }
        .padding(.horizontal, 36)
        .padding(.bottom, 26)
    }

    // MARK: - Pages

    private var welcomePage: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.39, green: 0.47, blue: 1.0), Color(red: 0.60, green: 0.36, blue: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(17), spacing: 8), count: 3), spacing: 8) {
                    ForEach(0..<9, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color.white.opacity(index == 4 ? 1.0 : 0.34))
                            .frame(width: 17, height: 17)
                    }
                }
            }
            .frame(width: 108, height: 108)
            .shadow(color: Color(red: 0.40, green: 0.45, blue: 1.0).opacity(0.45), radius: 24, y: 10)

            Text("Slot")
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(L("把常用文字，放在指尖。"))
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.84))

            Text(L("一个呼之即来的小面板：按下快捷键，选中格子，文字立刻填入你正在使用的应用。"))
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.50))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 460)
            Spacer()
        }
        .padding(.bottom, 8)
    }

    private var usagePage: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(L("呼出 · 选择 · 填入"))
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                Text(L("键盘和鼠标都能完成整个流程。"))
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.52))
            }

            VStack(spacing: 0) {
                usageRow(
                    title: L("呼出 / 收起面板"),
                    detail: L("默认快捷键，可在设置中修改"),
                    keycaps: AnyView(ShortcutKeycaps(shortcut: model.settings.shortcut, fontSize: 12, tint: .white))
                )
                Divider().overlay(Color.white.opacity(0.08))
                usageRow(
                    title: L("移动高亮"),
                    detail: L("按空格方向移动选择"),
                    keycaps: AnyView(
                        HStack(spacing: 4) {
                            KeycapView(text: "←", fontSize: 12, tint: .white)
                            KeycapView(text: "↑", fontSize: 12, tint: .white)
                            KeycapView(text: "↓", fontSize: 12, tint: .white)
                            KeycapView(text: "→", fontSize: 12, tint: .white)
                        }
                    )
                )
                Divider().overlay(Color.white.opacity(0.08))
                usageRow(
                    title: L("数字键直接填入"),
                    detail: L("布局不超过 10 个格子时可用；3×3 对应小键盘"),
                    keycaps: AnyView(
                        HStack(spacing: 4) {
                            KeycapView(text: "1", fontSize: 12, tint: .white)
                            KeycapView(text: "2", fontSize: 12, tint: .white)
                            KeycapView(text: "…", fontSize: 12, tint: .white)
                            KeycapView(text: "0", fontSize: 12, tint: .white)
                        }
                    )
                )
                Divider().overlay(Color.white.opacity(0.08))
                usageRow(
                    title: L("确认并填入"),
                    detail: L("回车、空格或鼠标点击格子"),
                    keycaps: AnyView(
                        HStack(spacing: 4) {
                            KeycapView(text: "Space", fontSize: 12, tint: .white)
                            KeycapView(text: "↩", fontSize: 12, tint: .white)
                        }
                    )
                )
                Divider().overlay(Color.white.opacity(0.08))
                usageRow(
                    title: L("隐藏面板"),
                    detail: L("不填入任何内容"),
                    keycaps: AnyView(KeycapView(text: "Esc", fontSize: 12, tint: .white))
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(.horizontal, 52)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func usageRow(title: String, detail: String, keycaps: AnyView) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundStyle(Color.white.opacity(0.45))
            }
            Spacer(minLength: 12)
            keycaps
        }
        .padding(.vertical, 10)
    }

    private var layoutPage: some View {
        VStack(spacing: 18) {
            VStack(spacing: 5) {
                Text(L("两种布局，随心切换"))
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                Text(L("在设置页中随时调整布局、配色和每个格子的内容；还可以添加图标文字，并把格子设为文件夹（最多嵌套 2 层）。"))
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.52))
            }

            HStack(spacing: 18) {
                layoutCard(title: L("矩形布局"), subtitle: L("1×1 至 4×4"), diagram: AnyView(miniGridDiagram))
                layoutCard(title: L("圆形布局"), subtitle: L("中心格子 + 0–9 个环绕圆点"), diagram: AnyView(miniCircleDiagram))
            }

            Text(L("面板背景完全透明，圆点直接浮在桌面上。\n不同应用自动匹配专属预设，没有匹配时使用全局预设。"))
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.56))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 2)
        }
        .padding(.top, 6)
    }

    private func layoutCard(title: String, subtitle: String, diagram: AnyView) -> some View {
        VStack(spacing: 8) {
            diagram
                .frame(width: 116, height: 116)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundStyle(Color.white.opacity(0.45))
        }
        .padding(.vertical, 16)
        .frame(width: 260, height: 200)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var miniGridDiagram: some View {
        let icons = ["hand.thumbsup.fill", "checkmark", "heart.fill", "clock.fill", "bubble.left.fill", "hand.raised.fill", "bolt.fill", "moon.stars.fill", "face.smiling.fill"]
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 3), spacing: 8) {
            ForEach(0..<9, id: \.self) { index in
                ZStack {
                    Circle()
                        .fill(Color(red: 0.96, green: 0.96, blue: 0.97))
                    Image(systemName: icons[index])
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color(red: 0.09, green: 0.09, blue: 0.10))
                }
                    .frame(width: 24, height: 24)
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
            }
        }
    }

    private var miniCircleDiagram: some View {
        ZStack {
            ForEach(0..<6, id: \.self) { index in
                let angle = (-90.0 + Double(index) * 60.0) * Double.pi / 180.0
                Circle()
                    .fill(Color(red: 0.96, green: 0.96, blue: 0.97))
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: ["hand.thumbsup.fill", "checkmark", "heart.fill", "clock.fill", "bubble.left.fill", "bolt.fill"][index])
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color(red: 0.09, green: 0.09, blue: 0.10))
                    )
                    .offset(x: 44 * CGFloat(cos(angle)), y: 44 * CGFloat(sin(angle)))
            }
            ZStack {
                Circle()
                    .fill(Color(red: 0.96, green: 0.96, blue: 0.97))
                Image(systemName: "star.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(red: 0.08, green: 0.08, blue: 0.09))
            }
                .frame(width: 26, height: 26)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        }
        .frame(width: 110, height: 110)
    }

    private var permissionPage: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            ZStack {
                Circle()
                    .fill(Color(red: 0.39, green: 0.47, blue: 1.0).opacity(0.18))
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Color(red: 0.60, green: 0.67, blue: 1.0))
            }
            .frame(width: 78, height: 78)

            Text(L("开启辅助功能权限"))
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)

            Text(L("Slot 需要这项权限来监听全局快捷键，并在你选择格子后自动发送 ⌘V 粘贴文字。授权后即时生效，无需重启。"))
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.60))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(maxWidth: 480)

            HStack(spacing: 7) {
                Circle()
                    .fill(model.accessibilityTrusted ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Text(model.accessibilityTrusted ? L("已授权，可以自动粘贴") : L("尚未授权"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(model.accessibilityTrusted ? Color.green : Color.orange)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill((model.accessibilityTrusted ? Color.green : Color.orange).opacity(0.12))
            )

            HStack(spacing: 10) {
                Button(L("请求辅助功能权限")) {
                    model.requestAccessibilityPermission()
                }
                .buttonStyle(OnboardingPillButtonStyle())

                Button(L("打开系统设置")) {
                    model.openAccessibilitySettings()
                }
                .buttonStyle(OnboardingPillButtonStyle(secondary: true))
            }
            .padding(.top, 4)

            Text(L("未授权时仍可通过菜单栏图标打开面板；默认不会改动剪贴板。关闭「粘贴后恢复原剪贴板」后，选格文字会留在剪贴板，可手动粘贴。"))
                .font(.system(size: 10))
                .foregroundStyle(Color.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 40)
    }

    private var readyPage: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.39, green: 0.47, blue: 1.0), Color(red: 0.60, green: 0.36, blue: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "checkmark")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 78, height: 78)
            .shadow(color: Color(red: 0.40, green: 0.45, blue: 1.0).opacity(0.4), radius: 20, y: 8)

            Text(L("准备就绪"))
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                Text(L("按下"))
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white.opacity(0.6))
                ShortcutKeycaps(shortcut: model.settings.shortcut, fontSize: 14, tint: .white)
                Text(L("呼出面板"))
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white.opacity(0.6))
            }

            Text(L("你可以在设置中调整布局、配色、图标文字、文件夹、每个应用的预设和快捷键。"))
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.48))
                .multilineTextAlignment(.center)

            Button(L("打开设置")) {
                onFinish(true)
            }
            .buttonStyle(OnboardingPillButtonStyle(secondary: true))
            .padding(.top, 2)
            Spacer()
        }
    }

    // MARK: - Navigation

    private func goNext() {
        if page < pageCount - 1 {
            direction = 1
            withAnimation(.easeInOut(duration: 0.28)) {
                page += 1
            }
        } else {
            onFinish(false)
        }
    }

    private func goPrev() {
        guard page > 0 else { return }
        direction = -1
        withAnimation(.easeInOut(duration: 0.28)) {
            page -= 1
        }
    }

    private func go(to target: Int) {
        guard target != page, target >= 0, target < pageCount else { return }
        direction = target > page ? 1 : -1
        withAnimation(.easeInOut(duration: 0.28)) {
            page = target
        }
    }
}
