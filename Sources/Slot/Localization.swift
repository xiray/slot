import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case chinese
    case english

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chinese: return "中文"
        case .english: return "English"
        }
    }

    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        return preferred.hasPrefix("en") ? .english : .chinese
    }
}

enum L10n {
    static var language: AppLanguage = .chinese

    private static let english: [String: String] = [
        // Layout / shapes
        "矩形": "Rectangle",
        "圆形": "Circle",

        // Menu
        "设置…": "Settings…",
        "隐藏 Slot": "Hide Slot",
        "退出 Slot": "Quit Slot",
        "编辑": "Edit",
        "撤销": "Undo",
        "重做": "Redo",
        "剪切": "Cut",
        "复制": "Copy",
        "粘贴": "Paste",
        "全选": "Select All",
        "打开面板": "Open Panel",
        "打开面板（%@）": "Open Panel (%@)",
        "⚠︎ 辅助功能权限未开启…": "⚠︎ Accessibility permission is off…",
        "新手引导": "Onboarding",
        "Slot 设置": "Slot Settings",
        "欢迎使用 Slot": "Welcome to Slot",

        // Permission alert
        "Slot 需要辅助功能权限": "Slot needs Accessibility permission",
        "全局快捷键和自动粘贴需要辅助功能权限。如果应用刚更新或重新安装，请在「系统设置 → 隐私与安全性 → 辅助功能」中重新开启 Slot。未授权时仍可从菜单栏打开面板，但无法自动填入文字。": "Global shortcuts and auto-paste require Accessibility permission. If the app was recently updated or reinstalled, please re-enable Slot in System Settings → Privacy & Security → Accessibility. Without permission, you can still open the panel from the menu bar, but text can't be inserted automatically.",
        "打开系统设置": "Open System Settings",
        "稍后": "Later",
        "不再提示": "Don't show again",

        // Toasts
        "这个格子还没有设置文字": "This slot has no text yet",
        "已复制到剪贴板（开启辅助功能权限后可自动粘贴）": "Copied to clipboard (enable Accessibility to auto-paste)",
        "已复制到剪贴板": "Copied to clipboard",
        "需要开启辅助功能权限才能自动填入，剪贴板未改动": "Accessibility permission is needed to auto-paste; the clipboard was left unchanged.",
        "没有可填入的应用，剪贴板未改动": "No app to paste into; the clipboard was left unchanged.",
        "目标应用没有响应，未填入文字": "The target app didn't respond; nothing was inserted.",
        "剪贴板已变化，未自动填入": "The clipboard changed, so nothing was pasted.",
        "无法写入剪贴板，未填入文字": "Couldn't write to the clipboard; nothing was inserted.",
        "填入预览（按填入时的时间计算）": "Insert preview (computed when inserted)",

        // Dynamic content
        "日期": "Date",
        "时间": "Time",
        "日期时间": "Date & Time",
        "动态内容": "Dynamic",
        "插入日期、时间或计算器，填入时自动计算": "Insert a date, time, or calculator that updates when inserted",
        "自定义格式…": "Custom Format…",
        "每次填入时输入算式": "Enter an expression each time",
        "固定算式…": "Fixed Expression…",
        "固定算式": "Fixed Expression",
        "含 {calc}：在面板中选中该格后按 Return 输入算式，结果会与其余文字一起填入。": "Contains {calc}: select this slot in the panel and press Return to enter an expression; the result is inserted together with the surrounding text.",
        "输入算式，例如 (1200 + 300) * 0.8": "Enter an expression, e.g. (1200 + 300) * 0.8",
        "Return 填入 · Esc 取消": "Return to insert · Esc to cancel",
        "支持 + - * / ^、括号和百分号 %": "Supports + - * / ^, parentheses, and percent %",
        "自定义%@格式": "Custom %@ Format",
        "格式（例如 yyyy-MM-dd）": "Format (e.g. yyyy-MM-dd)",
        "占位符：yyyy 年、MM 月、dd 日、HH 时（24 小时制）、hh 时（12 小时制）、mm 分、ss 秒、EEEE 星期、a 上午 / 下午。": "Placeholders: yyyy year, MM month, dd day, HH hour (24-hour), hh hour (12-hour), mm minute, ss second, EEEE weekday, a AM/PM.",
        "预览": "Preview",
        "插入": "Insert",
        "计算器": "Calculator",
        "表达式，例如 (1200 + 300) * 0.8": "Expression, e.g. (1200 + 300) * 0.8",
        "支持 + - * / ^、括号和百分号 %，例如 1200*0.8 或 2^10。计算会在每次填入时重新进行。": "Supports + - * / ^, parentheses, and percent %, e.g. 1200*0.8 or 2^10. The calculation runs again each time the slot is inserted.",
        "计算结果": "Result",
        "表达式无效": "Invalid expression",
        "无": "None",
        "填入后": "After insert",
        "填入文字后，自动在目标应用按下所选按键": "Press this key in the target app right after inserting the text",
        "在文字中加入 {|} 可指定填入后光标停留的位置；「填入后」可选择紧接着自动按下的按键。": "Add {|} to the text to choose where the caret lands after insertion; After insert picks a key to press right afterwards.",
        "光标位置（{|}）": "Cursor position ({|})",

        // Panel search / recent
        "搜索格子（图标文字或填入文字）…": "Search slots (label or text)…",
        "Esc 返回": "Esc to go back",
        "还没有最近使用的格子，输入关键词开始搜索": "No recent slots yet — type to search",
        "没有匹配的格子": "No matching slots",
        "最近使用": "Recently Used",
        "↑↓ 选择 · Return 填入 · Esc 返回": "↑↓ to select · Return to insert · Esc to go back",
        "未命名格子": "Untitled slot",

        // Save selected text / clipboard as slot
        "保存选中文字": "Save Selected Text",
        "把剪贴板文字存为格子": "Save Clipboard Text as Slot",
        "没有选中的文字或可用的剪贴板文字": "No selected text or clipboard text is available",
        "当前预设没有空闲格子，无法保存": "The current preset has no free slot to save into",
        "已保存到「%@」第 %d 格": "Saved to “%@”, slot %d",
        "已保存到「%@」第 %d 格（当前布局未显示）": "Saved to “%@”, slot %d (hidden by the current layout)",
        "设置呼出面板和保存选中文字的全局快捷键。": "Set the global shortcuts for opening the panel and saving selected text.",
        "不能与保存文字的快捷键相同": "Must differ from the save-text shortcut",
        "不能与呼出面板的快捷键相同": "Must differ from the open-panel shortcut",
        "按下后会把当前应用里选中的文字（取不到时用剪贴板文字）保存到匹配预设的第一个空位；不会修改剪贴板。": "Saves the text selected in the current app (or the clipboard text as a fallback) into the first free slot of the matched preset; the clipboard is never modified.",
        "清除快捷键": "Clear Shortcut",
        "可选；不设置则只使用手动添加入口": "Optional; leave unset to use only the manual entry",
        "未设置": "Not set",
        "预设名称": "Preset Name",
        "点击修改预设名称": "Click to rename this preset",
        "编辑此格子…": "Edit This Slot…",
        "置顶": "Pin",
        "取消置顶": "Unpin",
        "从最近使用中移除": "Remove from Recents",
        "选择应用后会自动复制全局预设，可再单独修改；同一应用可添加多套预设。": "Choosing an app copies the global preset, which you can customize afterwards. An app can have several presets.",
        "填入快捷键": "Insert Shortcut",
        "录制快捷键": "Record Shortcut",
        "清除": "Clear",
        "请按下新的组合键…按 Esc 取消。": "Press the new shortcut… Esc to cancel.",
        "格子快捷键需要包含一个普通按键": "A slot shortcut must include a regular key",
        "不能与呼出面板或保存文字的快捷键相同": "Must differ from the open-panel and save-text shortcuts",
        "该快捷键已被其他格子使用": "This shortcut is already used by another slot",
        "按下后直接填入此格子的文字，无需打开面板。需要包含一个普通按键（功能键除外时需带 ⌘ / ⌃ / ⌥ 之一）。": "Press to insert this slot's text directly without opening the panel. Requires a regular key (with ⌘, ⌃, or ⌥, unless it is a function key).",
        "调整对象": "Apply To",
        "全局默认": "Global Defaults",
        "已单独设置 %d 项": "%d custom overrides",
        "跟随全局默认": "Using global defaults",
        "全部跟随全局": "Follow Global Defaults",
        "每个预设可以单独覆盖布局、格子数量、配色与面板大小；未单独设置的项跟随全局默认。选择「全局默认」会修改所有预设的初始值。": "Each preset can override its layout, slot count, colors, and panel size; anything not overridden follows the global defaults. Choosing Global Defaults edits the initial values for all presets.",
        "跟随全局设置": "Follow Global Setting",
        "当前预览 · %@": "Preview · %@",
        "在上方切换「调整对象」，可以为全局默认或任意应用预设分别设置这些选项。": "Switch Apply To above to configure these options for the global defaults or any app preset separately.",
        "跟随全局配色": "Follow Global Colors",
        "这个格子还没有「填入的文字」：按下快捷键会直接透传给当前应用，不会由 Slot 填入。": "This slot has no text to insert: its shortcut passes through to the current app instead of being handled by Slot.",

        // Onboarding
        "语言": "Language",
        "跳过": "Skip",
        "上一步": "Back",
        "完成": "Done",
        "下一步": "Next",
        "把常用文字，放在指尖。": "Your favorite phrases, right at your fingertips.",
        "一个呼之即来的小面板：按下快捷键，选中格子，文字立刻填入你正在使用的应用。": "A panel that appears the moment you need it: press the shortcut, pick a slot, and your text is inserted into the app you're using.",
        "呼出 · 选择 · 填入": "Open · Choose · Insert",
        "键盘和鼠标都能完成整个流程。": "You can do everything with keyboard or mouse.",
        "呼出 / 收起面板": "Open / close panel",
        "默认快捷键，可在设置中修改": "Default shortcut; change it in Settings",
        "移动高亮": "Move highlight",
        "按空格方向移动选择": "Move in the arrow-key direction",
        "数字键直接填入": "Insert with number keys",
        "布局不超过 10 个格子时可用；3×3 对应小键盘": "Available with 10 slots or fewer; 3×3 matches the numpad",
        "确认并填入": "Confirm & insert",
        "回车、空格或鼠标点击格子": "Press Return/Space or click a slot",
        "隐藏面板": "Hide panel",
        "不填入任何内容": "Insert nothing",
        "两种布局，随心切换": "Two layouts, your choice",
        "在设置页中随时调整布局、配色和每个格子的内容。": "Adjust layout, colors, and every slot in Settings anytime.",
        "矩形布局": "Rectangle layout",
        "1×1 至 4×4": "1×1 to 4×4",
        "圆形布局": "Circle layout",
        "中心格子 + 0–9 个环绕圆点": "Center slot + 0–9 surrounding circles",
        "面板背景完全透明，圆点直接浮在桌面上。\n不同应用自动匹配专属预设，没有匹配时使用全局预设。": "The panel background is fully transparent, with circles floating over your desktop.\nEach app matches its own preset automatically, falling back to the global preset.",
        "开启辅助功能权限": "Enable Accessibility permission",
        "Slot 需要这项权限来监听全局快捷键，并在你选择格子后自动发送 ⌘V 粘贴文字。授权后即时生效，无需重启。": "Slot needs this permission to listen for global shortcuts and send ⌘V after you pick a slot. It takes effect immediately, with no restart needed.",
        "已授权，可以自动粘贴": "Granted — auto-paste is ready",
        "尚未授权": "Not granted yet",
        "请求辅助功能权限": "Request Accessibility Permission",
        "未授权时仍可通过菜单栏图标打开面板；默认不会改动剪贴板。关闭「粘贴后恢复原剪贴板」后，选格文字会留在剪贴板，可手动粘贴。": "Without permission you can still open the panel from the menu bar. The clipboard is left unchanged by default; turn off Restore the clipboard after pasting to leave the slot text on the clipboard for manual pasting.",
        "准备就绪": "You're all set",
        "按下": "Press",
        "呼出面板": "to open the panel",
        "你可以在设置中调整布局、配色、每个应用的预设和快捷键。": "You can adjust layout, colors, per-app presets, and shortcuts in Settings.",
        "打开设置": "Open Settings",

        // Settings tabs & sidebar
        "外观与布局": "Appearance",
        "预设与格子": "Presets & Slots",
        "快捷键": "Shortcut",
        "权限与使用": "Permissions & Help",
        "快速填入预设文字": "Quick text insertion",
        "界面语言": "Interface language",

        // Settings: appearance
        "布局": "Layout",
        "面板背景始终透明。矩形为 1×1 至 4×4 网格；圆形布局中心为可填写格子，周围有 0 至 9 个环绕圆点。": "The panel background is always transparent. Rectangle: 1×1 to 4×4 grid. Circle: an editable center slot with 0–9 surrounding circles.",
        "网格大小": "Grid size",
        "数字键": "Number keys",
        "方向键": "Arrow keys",
        "环绕圆点数量（中心格子固定包含）": "Surrounding circles (center slot is always included)",
        "共 %d 个可填写的格子（含中心）": "%d editable slots (including center)",
        "1×1 至 4×4 网格": "1×1 to 4×4 grid",
        "面板大小": "Panel size",
        "小": "Small",
        "大": "Large",
        "恢复默认（100%）": "Reset to 100%",
        "当前预览": "Preview",
        "%@ · %d 个格子": "%@ · %d slots",
        "可用（3×3 对应小键盘）": "Available (3×3 uses numpad layout)",
        "格子超过 10 个，使用方向键选择": "More than 10 slots — use arrow keys",
        "按空间方向移动高亮": "Move the highlight spatially",
        "布局不超过 10 个格子时可用；3×3 对应小键盘排列": "Available with 10 slots or fewer; 3×3 matches the numpad",
        "中心位置": "Center",
        "中心格子始终存在": "Center slot is always present",
        "中间格子即中心": "Middle cell is the center",
        "偶数网格以几何中心对齐": "Even grids are geometrically centered",
        "面板背景": "Panel background",
        "完全透明，直接浮在当前桌面之上": "Fully transparent, floating over your desktop",
        "可以使用右侧「预设与格子」为每个应用单独设置图标和文字。": "Use the Presets & Slots tab to set icons and text per app.",
        "配色": "Colors",
        "恢复默认配色": "Reset colors",
        "格子背景": "Slot background",
        "图标颜色": "Icon color",
        "高亮 / 选中": "Highlight / selected",

        // Settings: presets
        "添加应用预设…": "Add App Preset…",
        "未匹配应用时使用": "Used when no app matches",
        "选择一个预设": "Select a preset",
        "点击圆点编辑图标与文字": "Click a circle to edit its icon and text",
        "删除应用预设？": "Delete app preset?",
        "取消": "Cancel",
        "删除": "Delete",
        "“%@”的所有格子内容将被删除。": "All slot contents in “%@” will be deleted.",
        "当没有匹配到应用预设时使用": "Used when no app-specific preset matches",
        "删除预设": "Delete Preset",
        "格子 %d": "Slot %d",
        "共 %d 个格子": "%d slots",
        "图标": "Icon",
        "SF Symbol 名称或 Emoji": "SF Symbol name or Emoji",
        "常用图标": "Common icons",
        "或选择 Emoji": "Or pick an Emoji",
        "填入的文字": "Text to insert",
        "%d 字": "%d characters",
        "清空文字": "Clear text",
        // Settings: shortcut
        "设置呼出和收起面板的全局快捷键。": "Set the global shortcut to open and close the panel.",
        "录制新快捷键": "Record New Shortcut",
        "取消录制": "Cancel Recording",
        "当前快捷键": "Current shortcut",
        "正在录制": "Recording",
        "请按下新的组合键…纯修饰键快捷键请松开后生效，按 Esc 取消。": "Press the new shortcut… release modifier-only shortcuts to confirm, or press Esc to cancel.",
        "默认是 ⌃⇧。纯修饰键快捷键至少需要两个修饰键（例如 ⌃⇧、⌥⌘）；带普通按键的快捷键至少需要 ⌘、⌃ 或 ⌥ 中的一个。": "Default is ⌃⇧. Modifier-only shortcuts need at least two modifiers (e.g. ⌃⇧, ⌥⌘); key combinations need ⌘, ⌃, or ⌥.",
        "恢复默认（⌃⇧）": "Reset to ⌃⇧",
        "快捷键对所有应用生效": "Works in all apps",
        "如果快捷键没有反应，请先在「权限与使用」页面开启辅助功能权限。系统保留的快捷键可能无法被 Slot 使用，换一个组合即可。": "If the shortcut doesn't work, enable Accessibility in Permissions & Help first. Shortcuts reserved by macOS may be unavailable; try another combination.",
        "请至少使用 ⌘、⌃ 或 ⌥ 中的一个修饰键（功能键除外）": "Use at least one of ⌘, ⌃, or ⌥ (function keys excluded)",
        "纯修饰键快捷键至少需要两个键（例如 ⌃⇧）": "Modifier-only shortcuts need at least two keys (e.g. ⌃⇧)",
        "已更新快捷键。": "Shortcut updated.",

        // Settings: permissions & help
        "Slot 是一个菜单栏应用，所有功能都在本机完成。": "Slot is a menu bar app. Everything runs locally on your Mac.",
        "辅助功能权限": "Accessibility Permission",
        "已授权，全局快捷键和自动粘贴可用": "Granted — global shortcuts and auto-paste are available",
        "已开启": "On",
        "未开启": "Off",
        "Slot 需要辅助功能权限来监听全局快捷键，并在你选择格子后向当前应用发送 ⌘V 自动粘贴文字。授权后即时生效，无需重启应用。": "Slot needs Accessibility permission to listen for global shortcuts and send ⌘V to the current app after you pick a slot. It takes effect immediately, with no restart.",
        "重新检测": "Check Again",
        "快速上手": "Quick Start",
        "或点击格子": "or click a slot",
        "不同应用会自动匹配专属预设，没有匹配时使用全局预设。所有设置自动保存在本机。": "Each app matches its own preset automatically, falling back to the global preset. All settings are saved locally.",
        "语言更改会立即生效。": "Language changes take effect immediately.",

        // App picker
        "添加应用预设": "Add App Preset",
        "选择应用后会自动复制全局预设，可再单独修改。": "The global preset will be copied; you can customize it afterwards.",
        "搜索应用名称或 Bundle ID": "Search app name or Bundle ID",
        "正在查找应用…": "Looking for apps…",
        "没有找到匹配的应用，可在下方手动输入 Bundle ID": "No matching app found. You can enter a Bundle ID below.",
        "已添加": "Added",
        "手动输入": "Enter manually",
        "Bundle ID（例如 com.example.app）": "Bundle ID (e.g. com.example.app)",
        "显示名称（可选）": "Display name (optional)",
        "添加": "Add",

        // Clipboard
        "剪贴板": "Clipboard",
        "粘贴后恢复原剪贴板": "Restore the clipboard after pasting",
        "默认开启：选格填入后，剪贴板保持原样，不会留下填入的文字。": "On by default: after inserting a slot, the clipboard stays as it was and does not keep the inserted text.",
        "关闭后，选格文字会留在剪贴板，方便手动粘贴（未开启辅助功能权限时也可用这种方式）。": "When off, the slot text stays on the clipboard for manual pasting (this also works without Accessibility permission).",

        // Launch at login
        "开机自动启动": "Launch at Login",
        "登录 macOS 后自动启动 Slot": "Start Slot automatically after you log in to macOS",
        "需要把 Slot.app 放在「应用程序」文件夹。若移动了应用，请重新开启。": "Keep Slot.app in your Applications folder. If you move the app, turn this on again.",
        "已注册，但还需要你在系统设置的「登录项」中允许 Slot。": "Registered — you still need to allow Slot in System Settings → General → Login Items.",
        "打开登录项设置": "Open Login Items Settings",
        "无法更新开机启动设置：%@": "Couldn't update Launch at Login: %@",

        // Settings backup
        "设置备份": "Settings Backup",
        "所有设置都保存在本机。可以导出为 JSON 文件备份，也可以从备份文件恢复。": "All settings are stored on this Mac. Export them to a JSON file for backup, or restore them from a backup file.",
        "导出设置…": "Export Settings…",
        "导入设置…": "Import Settings…",
        "导出设置": "Export Settings",
        "导入设置": "Import Settings",
        "导出": "Export",
        "导入": "Import",
        "设置已导出": "Settings exported",
        "设置已导入": "Settings imported",
        "导出设置失败": "Export failed",
        "导入设置失败": "Import failed",
        "导入设置？": "Import settings?",
        "导入将替换当前的语言、布局、配色、快捷键和全部预设。": "Importing will replace the current language, layout, colors, shortcut, and all presets.",
        "文件不是有效的 Slot 设置文件。": "This isn't a valid Slot settings file.",
        "好": "OK",

        // Multi-line slot text
        "%d 字 · %d 行": "%d characters · %d lines",
        "插入换行": "Insert Line Break",
        "支持多行文字：按 Return 换行，也可以把光标移到需要的位置后点「插入换行」。": "Multi-line text is supported: press Return to add a line break, or place the cursor where you want it and click Insert Line Break.",

        // Panel preset titles
        "全局预设": "Global Preset",
        " · 应用预设": " · App Preset",

        // Icon picker, captions, and folders
        "图标文字": "Icon caption",
        "显示在图标上的短文字（可选）": "Short caption shown on the icon (optional)",
        "最多 12 个字符，只用于在面板上辨认格子，不会填入应用。": "Up to 12 characters. It helps you recognize the slot in the panel and is not inserted into the app.",
        "点击圆点编辑图标、图标文字与填入内容": "Click a circle to edit its icon, caption, and inserted text",
        "点击子格编辑；文件夹不可嵌套": "Click a child slot to edit it; folders cannot be nested",
        "搜索图标名称或关键词": "Search icon names or keywords",
        "共 %d 个候选图标": "%d candidate icons",
        "没有匹配的图标，可调整关键词或直接输入图标名称。": "No matching icons. Try another keyword or enter an icon name directly.",
        "清空图标": "Clear icon",
        "文件夹": "Folder",
        "文件夹内容": "Folder contents",
        "文件夹图标": "Folder icon",
        "文件夹 · 第 %d 格": "Folder · slot %d",
        "文件夹 · 最多嵌套 2 层": "Folder · up to 2 nested levels",
        "第 2 层文件夹 · 不可再嵌套": "Level 2 folder · no deeper nesting",
        "最深层子格 · 不能再设为文件夹": "Deepest-level item · cannot be a folder",
        "子格 %d": "Item %d",
        "共 %d 个子格": "%d items",
        "单层文件夹 · 最多 16 个子格": "One-level folder · up to 16 items",
        "普通格子": "Regular slot",
        "设为文件夹": "Make Folder",
        "取消文件夹": "Remove Folder",
        "取消文件夹…": "Remove Folder…",
        "取消文件夹？": "Remove this folder?",
        "文件夹内的所有子格内容都会被删除，可用 ⌘Z 撤销。": "All items inside this folder will be deleted. You can undo this with ⌘Z.",
        "这是文件夹，不会直接填入文字": "This is a folder and does not insert text directly",
        "在左侧预览中点击任意子格，即可设置该子格的图标、图标文字和填入内容。文件夹只展开一层，子格不能再设为文件夹。": "Click any item in the preview to set its icon, caption, and inserted text. A folder expands only one level; items inside it cannot be folders.",
        "在左侧预览中点击任意子格，即可设置该子格的图标、图标文字和填入内容。文件夹最多嵌套 2 层：顶层文件夹里的子格可以再设为文件夹，第 2 层文件夹里的子格不能再设为文件夹。": "Click any item in the preview to set its icon, caption, and inserted text. Folders can be nested up to two levels: an item in a top-level folder can be made a folder, but items in a level-2 folder cannot.",
        "进入 / 返回文件夹": "Enter / leave folder",
        "→ / ↩ 进入 · Esc 返回": "→ / ↩ enter · Esc back",
        "文件夹面板大小": "Folder card size",
        "独立于主面板大小，只影响展开后的 4×4 文件夹卡片。文件夹卡片会在文件夹所在方位就近展开，并自动保持在屏幕内。": "Independent of the main panel size; affects only the expanded 4×4 folder card. The card opens beside the folder on its side of the panel and stays on-screen.",
        "在文件夹所在方位就近展开，大小可独立调整": "Opens beside the folder on its side of the panel; size is adjustable",
        "文件夹排布": "Folder layout",
        "%d 列 × %d 行 · %d 格": "%d columns × %d rows · %d slots",
        "容量": "Capacity",
        "列数": "Columns",
        "容量 1–16，列数 1–4，行数自动计算。面板中只显示已设置的子格，剩余空位会自动隐藏并紧凑排列。": "Capacity 1–16, columns 1–4; rows are calculated automatically. The panel shows only configured children and automatically hides and compacts unused slots.",
        "单层文件夹 · 容量与排布可自定义": "One-level folder · custom capacity and layout",
        "已设置 %d / %d": "%d / %d configured",
        "列数 × 行数 · 已设置 / 容量": "Columns × rows · configured / capacity",
        "面板中只显示已设置的子格，未使用的空位会自动隐藏并紧凑排列；拖动可排序，也可以把子格拖到根格子上移出文件夹。": "The panel shows only configured children; unused slots are hidden and compacted. Drag to reorder, or drag a child onto a root slot to move it out of the folder.",
        "点击编辑 · 拖动排序 · 可拖到文件夹中": "Click to edit · drag to reorder · drop onto a folder to move",
        "点击编辑 · 拖动排序 · 文件夹不可嵌套": "Click to edit · drag to reorder · folders cannot be nested",
        "点击编辑 · 拖动排序 · 文件夹最多嵌套 2 层": "Click to edit · drag to reorder · folders nest up to 2 levels",
        "整理空位": "Compact",
        "把已设置的格子移到前面，空位放到最后": "Move configured slots to the front and unused placeholders to the end",
        "撤销上一步格子调整（⌘Z）": "Undo the last slot change (⌘Z)",
        "重做上一步格子调整（⇧⌘Z）": "Redo the last slot change (⇧⌘Z)",
        "减少文件夹容量？": "Reduce folder capacity?",
        "减少容量": "Reduce Capacity",
        "超出新容量的已设置子格将被删除，可用 ⌘Z 撤销。": "Configured children beyond the new capacity will be deleted. You can undo this with ⌘Z.",
        "这个文件夹还没有设置内容": "This folder has no configured items yet",
        "使用文件夹": "Using folders",
        "悬停或方向键移到文件夹即展开；按 → / ↩ 进入，Esc 返回": "Hover over a folder or move the arrow-key highlight to it to expand; press → / ↩ to enter and Esc to go back.",
        "在设置页中随时调整布局、配色和每个格子的内容；还可以添加图标文字，并把格子设为单层文件夹。": "Adjust the layout, colors, and every slot in Settings; you can also add icon captions and turn a slot into a one-level folder.",
        "在设置页中随时调整布局、配色和每个格子的内容；还可以添加图标文字，并把格子设为文件夹（最多嵌套 2 层）。": "Adjust the layout, colors, and every slot in Settings; you can also add icon captions and turn a slot into a folder (folders can nest up to two levels).",
        "你可以在设置中调整布局、配色、图标文字、文件夹、每个应用的预设和快捷键。": "You can adjust the layout, colors, icon captions, folders, per-app presets, and shortcuts in Settings.",

        // Icon library category titles
        "沟通": "Communication",
        "反馈与确认": "Feedback & Confirm",
        "表情与人物": "Smileys & People",
        "工作与办公": "Work & Office",
        "标记与收藏": "Marks & Favorites",
        "时间与提醒": "Time & Reminders",
        "文件与归档": "Files & Archive",
        "图片与影音": "Photos & Media",
        "工具与效率": "Tools & Productivity",
        "商务与财务": "Business & Finance",
        "天气与自然": "Weather & Nature",
        "植物与户外": "Plants & Outdoors",
        "出行与家居": "Travel & Home",
        "饮食与生活": "Food & Life",
        "方向与动作": "Directions & Actions",
        "数字与字母": "Numbers & Letters",
        "表情": "Smileys",
        "手势": "Gestures",
        "符号与强调": "Symbols & Emphasis",
        "工作": "Work",
        "自然": "Nature",
        "生活与庆祝": "Life & Celebration",
        "出行": "Travel",
        "数字与方向": "Numbers & Directions"
    ]

    static func localized(_ key: String) -> String {
        switch language {
        case .chinese:
            return key
        case .english:
            return english[key] ?? key
        }
    }
}

func L(_ key: String) -> String {
    L10n.localized(key)
}

func Lf(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: L10n.localized(key), arguments: arguments)
}
