# Slot

Slot 是一个 macOS 菜单栏小工具：按下全局快捷键呼出面板，用鼠标或键盘选中格子，就能把预设文字快速填入当前应用的文本框。

## 功能

- **两种布局**
  - 矩形：1×1 到 4×4 的圆形按钮网格
  - 圆形：中心格子 + 0–9 个环绕圆点（默认 8 个环绕圆点 + 中心格）
- **全局快捷键**：默认 `⌃⇧`（Control + Shift），可在设置中录制修改
- **透明背景**：面板没有底板或容器，圆点直接悬浮在当前桌面/应用之上
- **多种选择方式**
  - 鼠标悬停高亮、点击填入
  - 方向键按空间方向移动高亮
  - 数字键直接填入（不超过 10 个格子时；3×3 对应小键盘排列）
  - `Space` / `Return` 填入当前高亮，`Esc` 隐藏面板
- **面板格子**：浅色圆形按钮 + 深色图标，悬浮/选中时高亮
- **多行文字**：格子文字支持换行，选中后原样填入
- **应用预设**：根据当前使用的应用自动匹配专属预设；没有匹配时使用全局预设
- **平滑动效**：面板显示/隐藏时带缩放与渐隐动画，选中/悬停格子有高亮标记
- **中英文界面**：可在首次启动的新手引导（以及设置页）中随时切换中文 / English
- **开机自动启动**：可在「权限与使用」中开启，登录 macOS 后自动启动
- **设置备份**：把全部设置导出为 JSON 文件，或导入 JSON 恢复
- **剪贴板保护**：默认在自动粘贴后恢复原有剪贴板，不留下填入的文字；可在设置中关闭，改为保留文字在剪贴板
- **设置页**
  - 布局与配色（格子背景、图标颜色、高亮色）
  - 面板大小滑块（60%–150%，默认 100%）
  - 每个格子的图标（SF Symbols 或 Emoji）和填入文字（支持多行，可插入换行）
  - 为任意已安装应用添加独立预设
  - 录制与重置快捷键
  - 剪贴板保护开关（默认粘贴后恢复原剪贴板）、开机自动启动开关、设置导出 / 导入
- **新手引导**：首次启动显示左右翻页式引导，可跳过，也可从菜单栏的「新手引导」重新打开

## 安装与运行

已构建好的应用位于：

```text
build/Slot.app
```

也可以复制到「应用程序」后启动：

```bash
cp -R build/Slot.app /Applications/
open /Applications/Slot.app
```

Slot 是菜单栏应用，不会出现在程序坞中。启动后可在屏幕顶部菜单栏看到 3×3 方格图标。

### 开启辅助功能权限

首次使用请按照新手引导的提示，在「系统设置 → 隐私与安全性 → 辅助功能」中为 **Slot** 开启权限：

- 用于监听全局快捷键（默认 `⌃⇧`）
- 用于选择格子后自动发送 `⌘V` 粘贴文字

授权后即时生效，无需重启应用。未授权时仍可从菜单栏图标打开面板，但无法自动填入文字；默认不会改动剪贴板，可在「权限与使用」中关闭「粘贴后恢复原剪贴板」后，选择格子把文字复制到剪贴板再手动粘贴。

## 从源码构建

需要 macOS 13 及以上版本，并安装 Xcode 命令行工具（Swift 工具链）。

```bash
./scripts/build_app.sh release
```

构建产物为 `build/Slot.app`。项目会使用 `.signing/` 下的本地自签名证书保持一致签名（该目录已加入 `.gitignore`，不会进入版本库）；若该目录不存在则退回 ad-hoc 签名。请把 App 放到稳定路径（例如 `/Applications/Slot.app`）后再授权辅助功能，这样后续重新构建覆盖安装时无需再次授权。

## 数据位置

所有设置保存在本机：

```text
~/Library/Application Support/Slot/settings.json
```

首次启动状态保存在用户默认设置 `com.ray.slot` 中。

## 项目结构

```text
Sources/Slot/
  main.swift                应用入口
  AppDelegate.swift         菜单栏、窗口、主菜单、生命周期
  AppModel.swift            设置模型、持久化、预设匹配、权限状态
  Models.swift              布局/配色/快捷键/预设数据模型与布局几何
  Localization.swift        中英文文案
  LaunchAtLogin.swift       开机自动启动（SMAppService）
  SettingsTransfer.swift    设置导出 / 导入面板
  HotKeyManager.swift       全局快捷键事件监听
  PanelController.swift     面板显示、动画、键盘与鼠标交互
  PanelView.swift           面板 SwiftUI 界面
  SettingsView.swift        设置页四个标签页
  SlotTextEditor.swift      格子文字的多行编辑器
  OnboardingView.swift      新手引导
  AppPickerView.swift       应用选择器
  PasteService.swift        剪贴板与自动粘贴
  Helpers.swift             图标、键帽、Toast 等通用组件
Resources/Info.plist        App 配置
scripts/build_app.sh        构建 .app 包
scripts/make_icon.swift     生成应用图标
```
