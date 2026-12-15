import Foundation

enum IconPickerMode: String, CaseIterable, Identifiable {
    case symbols
    case emoji

    var id: String { rawValue }

    var title: String {
        switch self {
        case .symbols: return "SF Symbols"
        case .emoji: return "Emoji"
        }
    }
}

struct IconCandidate: Identifiable, Hashable {
    let icon: String
    let name: String
    let keywords: String

    var id: String { icon }

    var searchableText: String {
        "\(icon) \(name) \(keywords)"
    }
}

struct IconGroup: Identifiable {
    let id: String
    let titleKey: String
    let keywords: String
    let candidates: [IconCandidate]

    var title: String { L(titleKey) }

    var searchableText: String {
        "\(titleKey) \(title) \(keywords)"
    }
}

/// A larger, searchable icon library used by the icon picker. SF Symbol names
/// are kept to symbols available on macOS 13 so every candidate renders.
enum IconLibrary {
    static let symbolGroups: [IconGroup] = [
        symbols("communication", "沟通", "chat message mail phone 消息 聊天 邮件 电话 通讯", [
            "bubble.left.fill", "bubble.right.fill", "bubble.left.and.bubble.right.fill",
            "text.bubble.fill", "ellipsis.bubble.fill", "message.fill", "message.badge.fill",
            "phone.fill", "phone.down.fill", "phone.arrow.up.right.fill", "phone.arrow.down.left.fill",
            "video.fill", "video.slash.fill", "mic.fill", "mic.slash.fill",
            "envelope.fill", "envelope.open.fill", "paperplane.fill", "paperplane",
            "at", "camera.fill", "camera.viewfinder", "qrcode",
            "wifi", "antenna.radiowaves.left.and.right", "personalhotspot", "shareplay"
        ]),
        symbols("feedback", "反馈与确认", "ok yes no check close feedback 确认 完成 对 错 取消", [
            "hand.thumbsup.fill", "hand.thumbsup", "hand.thumbsdown.fill", "hand.thumbsdown",
            "checkmark", "checkmark.circle.fill", "checkmark.seal.fill", "checkmark.square.fill",
            "xmark", "xmark.circle.fill", "xmark.square.fill",
            "exclamationmark.circle.fill", "exclamationmark.triangle.fill", "exclamationmark.bubble.fill",
            "questionmark.circle.fill", "questionmark.bubble.fill",
            "info.circle.fill", "plus.circle.fill", "minus.circle.fill", "plus", "minus"
        ]),
        symbols("emotion", "表情与人物", "people person smile happy face 人物 表情 开心 团队", [
            "face.smiling.fill", "face.smiling", "face.dashed.fill",
            "person.fill", "person.2.fill", "person.3.fill", "person.crop.circle.fill",
            "person.crop.circle.badge.plus", "person.crop.circle.badge.checkmark",
            "person.crop.circle.badge.exclamationmark", "person.crop.circle.badge.questionmark",
            "figure.wave", "hand.wave.fill", "hand.raised.fill", "hand.raised.slash.fill",
            "hands.sparkles.fill", "hands.clap.fill", "hands.and.sparkles.fill",
            "brain.head.profile", "eyes", "eye.fill", "eye.slash.fill"
        ]),
        symbols("work", "工作与办公", "work office document note list todo 工作 办公 文档 笔记 清单 待办", [
            "briefcase.fill", "building.fill", "building.2.fill", "laptopcomputer", "desktopcomputer",
            "keyboard.fill", "printer.fill", "scanner", "doc.fill", "doc.text.fill", "doc.on.doc.fill",
            "doc.on.clipboard", "note.text", "note.text.badge.plus", "checklist",
            "list.bullet", "list.number", "list.bullet.rectangle.fill", "square.and.pencil",
            "pencil", "pencil.tip", "highlighter", "paperclip", "link", "folder.fill", "folder"
        ]),
        symbols("decoration", "标记与收藏", "mark star heart flag bookmark pin tag 标记 收藏 星标 爱心 旗帜 置顶", [
            "star.fill", "star", "star.circle.fill", "star.square.fill", "sparkles", "sparkle",
            "heart.fill", "heart", "heart.circle.fill", "heart.text.square.fill",
            "flag.fill", "flag.checkered", "bookmark.fill", "bookmark",
            "bell.fill", "bell.badge.fill", "pin.fill", "pin.slash.fill", "tag.fill", "tag",
            "rosette", "medal.fill", "crown.fill", "trophy.fill", "seal.fill"
        ]),
        symbols("time", "时间与提醒", "time clock calendar reminder 时间 时钟 日历 提醒 稍后 等待", [
            "clock.fill", "clock", "clock.badge.checkmark.fill", "clock.badge.exclamationmark.fill",
            "timer", "stopwatch.fill", "alarm.fill", "hourglass", "hourglass.bottomhalf.filled",
            "calendar", "calendar.badge.clock", "calendar.badge.plus", "calendar.badge.exclamationmark",
            "calendar.circle.fill", "deskclock.fill", "sunrise.fill", "sunset.fill", "moonrise.fill"
        ]),
        symbols("files", "文件与归档", "file archive inbox trash box storage 文件 归档 收件箱 删除 盒子", [
            "archivebox.fill", "archivebox", "tray.fill", "tray.full.fill", "tray.and.arrow.down.fill",
            "tray.and.arrow.up.fill", "tray.2.fill", "trash.fill", "trash", "trash.slash.fill",
            "externaldrive.fill", "internaldrive.fill", "opticaldisc.fill", "sdcard.fill",
            "shippingbox.fill", "cube.fill", "cube.box.fill", "rectangle.stack.fill", "square.stack.3d.up.fill"
        ]),
        symbols("media", "图片与影音", "photo image video music movie audio camera 图片 照片 视频 音乐 相机 电影", [
            "photo.fill", "photo.on.rectangle", "photo.on.rectangle.angled", "photo.stack.fill",
            "photo.fill.on.rectangle.fill", "rectangle.on.rectangle", "rectangle.on.rectangle.angled",
            "film.fill", "film", "play.fill", "play.circle.fill", "play.rectangle.fill",
            "pause.fill", "pause.circle.fill", "stop.fill", "stop.circle.fill",
            "backward.fill", "forward.fill", "backward.end.fill", "forward.end.fill",
            "speaker.wave.2.fill", "speaker.slash.fill", "music.note", "music.note.list",
            "headphones", "tv.fill", "display", "play.tv.fill"
        ]),
        symbols("tools", "工具与效率", "tool settings edit search idea 工具 设置 编辑 搜索 灵感 效率", [
            "gearshape.fill", "gearshape.2.fill", "wrench.and.screwdriver.fill", "hammer.fill",
            "scissors", "paintbrush.fill", "paintpalette.fill", "ruler.fill", "slider.horizontal.3",
            "switch.2", "power", "lightbulb.fill", "lightbulb", "flashlight.on.fill",
            "magnifyingglass", "doc.text.magnifyingglass", "wand.and.stars", "wand.and.rays",
            "key.fill", "lock.fill", "lock.open.fill", "lock.shield.fill", "shield.fill",
            "checkmark.shield.fill", "exclamationmark.shield.fill"
        ]),
        symbols("business", "商务与财务", "business money shop cart pay chart finance 商务 购物 付款 图表 财务", [
            "cart.fill", "bag.fill", "gift.fill", "ticket.fill", "creditcard.fill", "banknote.fill",
            "dollarsign.circle.fill", "yensign.circle.fill", "eurosign.circle.fill",
            "chart.bar.fill", "chart.bar.xaxis", "chart.line.uptrend.xyaxis", "chart.pie.fill",
            "chart.xyaxis.line", "rectangle.inset.filled", "videoprojector.fill", "briefcase.circle.fill",
            "building.columns.fill", "scalemass.fill", "percent"
        ]),
        symbols("weather", "天气与自然", "weather nature sun moon cloud rain snow wind 天气 自然 太阳 月亮 云 雨 雪 风", [
            "sun.max.fill", "sun.max", "sun.min.fill", "sun.haze.fill", "sun.dust.fill",
            "moon.fill", "moon.stars.fill", "moon.circle.fill",
            "cloud.fill", "cloud.sun.fill", "cloud.moon.fill", "cloud.rain.fill",
            "cloud.bolt.fill", "cloud.bolt.rain.fill", "cloud.snow.fill", "cloud.fog.fill",
            "cloud.rainbow.half.fill", "wind", "tornado", "tropicalstorm", "hurricane",
            "thermometer.sun.fill", "thermometer.snowflake", "snowflake", "umbrella.fill",
            "drop.fill", "flame.fill", "bolt.fill"
        ]),
        symbols("plants", "植物与户外", "plant leaf tree flower nature outdoor 植物 树叶 树 花 户外 露营", [
            "leaf.fill", "leaf", "tree.fill", "tree", "leaf.circle.fill", "camera.macro",
            "mountain.2.fill", "mountain.2", "water.waves", "beach.umbrella.fill",
            "tent.fill", "tent.2.fill", "binoculars.fill", "map.fill", "map", "safari.fill",
            "location.fill", "location.circle.fill", "mappin.and.ellipse", "globe", "globe.americas.fill",
            "globe.asia.australia.fill"
        ]),
        symbols("travel", "出行与家居", "travel home car plane house 出行 家居 交通 飞机 汽车 房子", [
            "airplane", "airplane.departure", "airplane.arrival", "airplane.circle.fill",
            "car.fill", "bus.fill", "tram.fill", "bicycle", "scooter", "fuelpump.fill",
            "house.fill", "house", "bed.double.fill", "sofa.fill", "lamp.desk.fill",
            "door.left.hand.open", "key.horizontal.fill", "parkingsign.circle.fill"
        ]),
        symbols("food", "饮食与生活", "food drink coffee tea food life 饮食 咖啡 茶 食物 生活", [
            "cup.and.saucer.fill", "mug.fill", "takeoutbag.and.cup.and.straw.fill", "fork.knife",
            "birthday.cake.fill", "carrot.fill", "popcorn.fill", "wineglass.fill", "frying.pan.fill",
            "figure.run", "figure.walk", "dumbbell.fill", "sportscourt.fill", "gamecontroller.fill"
        ]),
        symbols("arrows", "方向与动作", "arrow direction move back next up down 方向 箭头 返回 下一步 移动", [
            "arrow.up", "arrow.down", "arrow.left", "arrow.right", "arrow.up.right", "arrow.down.left",
            "arrow.up.left", "arrow.down.right", "arrow.left.arrow.right", "arrow.up.arrow.down",
            "arrow.clockwise", "arrow.counterclockwise", "arrow.uturn.backward", "arrow.uturn.forward",
            "arrowshape.turn.up.left.fill", "arrowshape.turn.up.right.fill",
            "chevron.left", "chevron.right", "chevron.up", "chevron.down", "chevron.up.chevron.down",
            "arrowtriangle.left.fill", "arrowtriangle.right.fill", "arrowtriangle.up.fill", "arrowtriangle.down.fill"
        ]),
        symbols("numbers", "数字与字母", "number letter keypad shortcut 数字 字母 序号 快捷键", [
            "number", "number.circle.fill", "number.square.fill", "0.circle.fill", "1.circle.fill",
            "2.circle.fill", "3.circle.fill", "4.circle.fill", "5.circle.fill", "6.circle.fill",
            "7.circle.fill", "8.circle.fill", "9.circle.fill",
            "a.circle.fill", "b.circle.fill", "c.circle.fill", "d.circle.fill", "e.circle.fill",
            "f.circle.fill", "g.circle.fill", "h.circle.fill", "i.circle.fill", "j.circle.fill",
            "k.circle.fill", "l.circle.fill", "m.circle.fill", "n.circle.fill", "o.circle.fill",
            "p.circle.fill", "q.circle.fill", "r.circle.fill", "s.circle.fill", "t.circle.fill",
            "u.circle.fill", "v.circle.fill", "w.circle.fill", "x.circle.fill", "y.circle.fill",
            "z.circle.fill"
        ])
    ]

    static let emojiGroups: [IconGroup] = [
        emojis("emoji-smileys", "表情", "smile happy face laugh sad cry angry 表情 开心 笑 难过 哭 生气", [
            "😀", "😃", "😄", "😁", "😆", "😅", "😂", "🤣", "😊", "😇", "🙂", "🙃",
            "😉", "😌", "😍", "🥰", "😘", "😗", "😙", "😚", "😋", "😛", "😝", "😜",
            "🤪", "🤨", "🧐", "🤓", "😎", "🥳", "😏", "😒", "😞", "😔", "😟", "😕",
            "🙁", "☹️", "😣", "😖", "😫", "😩", "🥺", "😢", "😭", "😤", "😠", "😡",
            "🤬", "🤯", "😳", "🥵", "🥶", "😱", "😨", "😰", "😥", "😓", "🤗", "🤔",
            "🤭", "🤫", "🤥", "😶", "😐", "😑", "😬", "🙄", "😯", "😦", "😧", "😮",
            "😲", "🥱", "😴", "🤤", "😪", "😵", "🤐", "🥴", "🤢", "🤮", "🤧", "😷",
            "🤒", "🤕"
        ]),
        emojis("emoji-gestures", "手势", "hand gesture ok thanks wave clap 手势 点赞 好的 感谢 挥手 鼓掌", [
            "👍", "👎", "👌", "✌️", "🤞", "🤟", "🤘", "🤙", "👈", "👉", "👆", "👇",
            "☝️", "✋", "🤚", "🖐️", "🖖", "👋", "🤝", "🙏", "💪", "🦾", "🫶", "👏",
            "🙌", "👐", "🤲", "🫰", "🫱", "🫲"
        ]),
        emojis("emoji-marks", "符号与强调", "mark symbol check heart fire sparkle 符号 强调 爱心 对勾 火焰 闪光", [
            "❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❣️", "💕",
            "💞", "💓", "💗", "💖", "💘", "💝", "💟", "✨", "⭐", "🌟", "💫", "🔥",
            "💥", "💯", "✅", "☑️", "✔️", "❌", "❎", "❗", "❓", "‼️", "⁉️", "💤",
            "💬", "💭", "‼️", "🔔", "🔕", "🔒", "🔓", "🔑"
        ]),
        emojis("emoji-work", "工作", "work office document calendar mail folder 工作 办公 文档 日历 邮件 文件夹", [
            "💼", "📁", "📂", "📄", "📃", "📑", "📊", "📈", "📉", "📅", "📆", "🗓️",
            "📌", "📍", "📎", "🖇️", "🔗", "📝", "✏️", "🖊️", "🖥️", "💻", "⌨️", "🖨️",
            "📱", "☎️", "📞", "📧", "📨", "📩", "📤", "📥", "🛠️", "⚙️", "💡", "🔦",
            "🧭", "⏰", "⌛", "⏳", "🧹", "🧽", "📋", "🗂️", "🗃️", "🗄️", "📇", "📐", "📏"
        ]),
        emojis("emoji-nature", "自然", "nature weather sun moon cloud rain snow star 自然 天气 太阳 月亮 云 雨 雪", [
            "☀️", "🌤️", "⛅", "🌥️", "☁️", "🌦️", "🌧️", "⛈️", "🌩️", "🌨️", "❄️", "☃️",
            "⛄", "🌬️", "💨", "🌪️", "🌈", "☔", "⚡", "🌊", "🌙", "🌛", "🌜", "🌝",
            "🌞", "🌱", "🌿", "🍀", "🍁", "🍂", "🌷", "🌹", "🌻", "🌼", "🌸", "🌵",
            "🌴", "🌳", "🌲", "🍄", "🌍", "🌎", "🌏", "🗺️", "🏔️", "🌋", "🏝️", "🏖️"
        ]),
        emojis("emoji-objects", "生活与庆祝", "celebrate gift party coffee food 庆祝 礼物 派对 咖啡 食物 生活", [
            "🎉", "🎊", "🎈", "🎁", "🎀", "🏆", "🥇", "🥈", "🥉", "🎯", "🎮", "🕹️",
            "🎨", "🎬", "🎵", "🎶", "🎧", "📷", "📸", "🎥", "📺", "📻", "☕", "🍵",
            "🧋", "🍺", "🍻", "🎂", "🍰", "🍎", "🍊", "🍋", "🍉", "🍇", "🍓", "🍒",
            "🍑", "🥝", "🍕", "🍔", "🍟", "🍣", "🍜", "🥗", "🍿", "🥂"
        ]),
        emojis("emoji-travel", "出行", "travel car plane house 出行 交通 飞机 汽车 房子", [
            "🚀", "✈️", "🛫", "🛬", "🚗", "🚕", "🚙", "🚌", "🚎", "🏎️", "🚓", "🚑",
            "🚒", "🚐", "🚚", "🚛", "🚜", "🛵", "🏍️", "🚲", "🛴", "🚶", "🏃", "🏠",
            "🏡", "🏢", "🏥", "🏦", "🏨", "🏫", "⛪", "🧳", "🎒"
        ]),
        emojis("emoji-symbols", "数字与方向", "number direction play stop 数字 方向 播放 停止 返回", [
            "1️⃣", "2️⃣", "3️⃣", "4️⃣", "5️⃣", "6️⃣", "7️⃣", "8️⃣", "9️⃣", "0️⃣", "🔟", "🔢",
            "▶️", "⏸️", "⏹️", "⏺️", "⏭️", "⏮️", "⏩", "⏪", "🔼", "🔽", "➡️", "⬅️",
            "⬆️", "⬇️", "↗️", "↘️", "↙️", "↖️", "↩️", "↪️", "🔄", "🔃", "🔁", "🔀"
        ])
    ]

    static func groups(for mode: IconPickerMode) -> [IconGroup] {
        switch mode {
        case .symbols: return symbolGroups
        case .emoji: return emojiGroups
        }
    }

    static func candidateCount(for mode: IconPickerMode) -> Int {
        groups(for: mode).reduce(0) { $0 + $1.candidates.count }
    }

    static func filteredGroups(for mode: IconPickerMode, query: String) -> [IconGroup] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return groups(for: mode) }
        return groups(for: mode).compactMap { group in
            if group.searchableText.localizedCaseInsensitiveContains(needle) {
                return group
            }
            let matches = group.candidates.filter {
                $0.searchableText.localizedCaseInsensitiveContains(needle)
            }
            guard !matches.isEmpty else { return nil }
            return IconGroup(id: group.id, titleKey: group.titleKey, keywords: group.keywords, candidates: matches)
        }
    }

    private static func symbols(_ id: String, _ title: String, _ keywords: String, _ names: [String]) -> IconGroup {
        IconGroup(
            id: id,
            titleKey: title,
            keywords: keywords,
            candidates: names.map { IconCandidate(icon: $0, name: $0, keywords: "") }
        )
    }

    private static func emojis(_ id: String, _ title: String, _ keywords: String, _ values: [String]) -> IconGroup {
        var seen = Set<String>()
        let candidates = values.compactMap { value -> IconCandidate? in
            guard seen.insert(value).inserted else { return nil }
            return IconCandidate(icon: value, name: value, keywords: keywords)
        }
        return IconGroup(id: id, titleKey: title, keywords: keywords, candidates: candidates)
    }
}
