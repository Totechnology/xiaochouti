import Foundation

/// 100 distinct short lines spoken by the drawer pet.
enum PetQuotes {
    static let all: [String] = [
        // 1–15: 见面打招呼 & 抽屉日常
        "嗨，抽屉一开我就精神啦！",
        "我把你的图标都擦得亮晶晶咯。",
        "欢迎回来，今天找哪个小应用？",
        "偷偷伸个懒腰，刚刚眯了一小会儿。",
        "你拉抽屉的声音比门铃还悦耳。",
        "我就住在这个小角落，随时待命。",
        "桌面上风太大，还是抽屉里暖和。",
        "今天抽屉里也没灰尘，满分！",
        "点开就能遇见我，是不是很划算？",
        "嘘，我正在数屏幕上有多少颗像素。",
        "刚刚在玻璃墙上哈了口气画了只猫。",
        "听见快捷键一响，我立刻弹了起来！",
        "这个小格子采光不错，毛玻璃超好看。",
        "每次开门，都像收到一封小来信。",
        "你一出现，右边这一条就亮起来啦。",

        // 16–30: 干饭 & 投喂（每天 5 次吃饱）
        "咔嚓咔嚓，能量小饼干真酥脆！",
        "哇，开抽屉投喂时间到！",
        "这口星光小鱼干甜度刚刚好。",
        "谢谢投喂，小肚子正在咕噜冒泡。",
        "吃一口点心，干劲直接加满格！",
        "嚼嚼嚼……刚才是不是掉渣在缝里了？",
        "今天的零食份量很足，开心打滚。",
        "好香好香，是不是奶油味代码饼？",
        "把小碗舔干净，一点能量也不浪费。",
        "饱饱的肚子最适合发呆和守抽屉。",
        "五顿打卡就像收集五颗小星星。",
        "吃到开心时，耳朵会自动抖两下哦。",
        "这顿饭我给五星好评，下次还来！",
        "小饼干入口即化，心情也跟着软啦。",
        "有你每天惦记着喂我，真幸福。",

        // 31–45: 互动撒娇 & 俏皮
        "哎呀，被你戳到痒痒肉啦！",
        "再摸一下脑袋，我可以给你眨眨眼。",
        "双击我一下，表演个原地蹦高高！",
        "轻轻拍就好，我其实超级软乎乎。",
        "耳朵尖有点红？那是玻璃反光啦。",
        "别一直盯着我看，我会害羞缩回去。",
        "刚才眼神是不是跟着你的鼠标跑了？",
        "点这么快，小脑袋都要转出星星啦。",
        "给你比个心，虽然我爪子圆圆的。",
        "要是觉得无聊，随时来逗我玩呀。",
        "摸头技能冷却为零，欢迎无限续杯。",
        "你一靠近，我的小尾巴就藏不住了。",
        "哈！刚才被我抓到你在偷偷点我。",
        "不许拿我的小食盆当按钮按哦。",
        "再夸一句，我就开心到冒泡泡啦。",

        // 46–60: 温暖陪伴 & 休息提醒
        "忙完这一阵，记得喝口温水呀。",
        "眼睛酸了吗？眨眨眼看看远处吧。",
        "肩膀放轻松一点，别偷偷耸起来。",
        "就算进度慢一点，也已经在往前走了。",
        "深呼吸三秒，烦恼先锁进抽屉底。",
        "写完这行记得伸个大大的懒腰。",
        "今天也很棒，哪怕只做成了一件小事。",
        "累了就停下来两分钟，我陪你喘口气。",
        "别忘了站起来走几步，给膝盖放个假。",
        "遇到卡壳别急，换杯水回来就有灵感。",
        "你的专注力超酷，但也别透支自己哦。",
        "把没急事的标签页关掉，脑袋会轻很多。",
        "保持自己的节奏，不用和任何人赶时间。",
        "难搞的问题可以先拆成两个小步骤。",
        "休息不是偷懒，是在给明天充电。",

        // 61–75: 整理癖 & 小抽屉冷知识
        "把常用软件放前面，能省不少步子。",
        "换个毛玻璃颜色，心情也跟着焕新。",
        "左右滑一滑，感受一下回弹的小弹簧！",
        "文件夹里也能拖动排队，超听话的。",
        "打几个拼音首字母，找应用飞一样快。",
        "按住图标拖进另一个，就能变出新家。",
        "批量移动功能很适合一口气大扫除。",
        "我喜欢整整齐齐排好队的图标方阵。",
        "透明玻璃下面藏着你最爱的桌面壁纸。",
        "点开小抽屉不用慌，Esc 一秒就能收起。",
        "每一个小文件夹里都住着一套小工具。",
        "听说爱整理抽屉的人运气都不会差。",
        "页面太多别怕，底部小圆点可以直达。",
        "刚扫过一遍，所有应用都乖乖在位。",
        "拖到屏幕边停一下，就能跨页搬家咯。",

        // 76–90: 奇思妙想 & 治愈碎碎念
        "云朵飘过窗外的时候，像一块棉花糖。",
        "我怀疑数据线打结都是半夜自己练的。",
        "如果心情有配色，今天是极光冰蓝色。",
        "偶尔发呆三分钟，大脑会自动整理缓存。",
        "键盘敲得哒哒响，听起来像在下小雨。",
        "一束光线落在毛玻璃上会变成碎钻。",
        "你最常打开的那个应用，肯定特别厉害。",
        "把小目标塞进兜里，一步步拿出来打勾。",
        "生活偶尔会卡顿，但重启后总是顺滑的。",
        "我猜你待会儿会打开一个超有用的软件。",
        "有些灵感就爱在倒水的时候突然冒出来。",
        "宇宙那么大，能挤进这个抽屉真巧呀。",
        "风轻云淡的时候，最适合做点喜欢的事。",
        "把皱起的眉头抚平，世界会亮一度哦。",
        "希望下一个弹出来的窗口都是好消息。",

        // 91–100: 元气打气 & 小惊喜
        "叮！今日份好运已悄悄投递进抽屉。",
        "哇哦，你刚才切换页面的手速好丝滑。",
        "今天也要好好吃饭，不准只喂我呀！",
        "不管忙不忙，记得留十分钟给自己。",
        "你打开的不是启动台，是小小加油站。",
        "我给这台 Mac 的主人投了满分一票。",
        "收集齐一百句悄悄话，你就是隐藏冠军！",
        "有好想法就先记下来，别让它溜走啦。",
        "闪闪发光的日子，往往藏在普通小事里。",
        "不管什么时候唤出我，我都在这儿等你。"
    ]
}

/// Persists daily feeding progress (5 opens/day = full) and a non-repeating 100-quote deck.
final class PetStateStore {
    static let dailyGoal = 5
    private static let defaultsKey = "drawer.pet.v1"

    struct OpenResult: Equatable {
        let fed: Bool
        let justFull: Bool
        let isFull: Bool
        let fedCount: Int
        let quote: String
    }

    private struct Snapshot: Codable, Equatable {
        var dayKey: String
        var fedCount: Int
        var deck: [Int]
        var lastQuoteIndex: Int?
        var totalVisits: Int
        var petsCount: Int
    }

    private let defaults: UserDefaults
    private let quotes: [String]
    private var state: Snapshot

    var fedCount: Int { state.fedCount }
    var isFull: Bool { state.fedCount >= Self.dailyGoal }
    var totalVisits: Int { state.totalVisits }
    var petsCount: Int { state.petsCount }

    init(defaults: UserDefaults = .standard, quotes: [String] = PetQuotes.all, now: Date = Date()) {
        self.defaults = defaults
        self.quotes = quotes
        let today = Self.dayKey(for: now)
        if let data = defaults.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            var seen = Set<Int>()
            let cleanDeck = decoded.deck.filter { quotes.indices.contains($0) && seen.insert($0).inserted }
            let cleanLast = decoded.lastQuoteIndex.flatMap { quotes.indices.contains($0) ? $0 : nil }
            let cleanFed = decoded.dayKey == today ? max(0, min(Self.dailyGoal, decoded.fedCount)) : 0
            state = Snapshot(dayKey: today, fedCount: cleanFed, deck: cleanDeck,
                             lastQuoteIndex: cleanLast,
                             totalVisits: max(0, decoded.totalVisits),
                             petsCount: max(0, decoded.petsCount))
        } else {
            state = Snapshot(dayKey: today, fedCount: 0, deck: [], lastQuoteIndex: nil, totalVisits: 0, petsCount: 0)
        }
        save()
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func syncDay(now: Date = Date()) {
        let today = Self.dayKey(for: now)
        if state.dayKey != today {
            state.dayKey = today
            state.fedCount = 0
            save()
        }
    }

    @discardableResult
    func recordOpen(now: Date = Date()) -> OpenResult {
        syncDay(now: now)
        state.totalVisits += 1
        var fed = false
        var justFull = false
        if state.fedCount < Self.dailyGoal {
            state.fedCount += 1
            fed = true
            justFull = state.fedCount == Self.dailyGoal
        }
        let quote = drawQuote(saveAfter: false)
        save()
        return OpenResult(fed: fed, justFull: justFull, isFull: isFull, fedCount: state.fedCount, quote: quote)
    }

    @discardableResult
    func interact(now: Date = Date()) -> String {
        syncDay(now: now)
        state.petsCount += 1
        let quote = drawQuote(saveAfter: false)
        save()
        return quote
    }

    private func drawQuote(saveAfter: Bool) -> String {
        guard !quotes.isEmpty else { return "" }
        if state.deck.isEmpty {
            var next = Array(quotes.indices)
            next.shuffle()
            // Avoid repeating the exact previous quote across the deck boundary.
            if next.count > 1, next.last == state.lastQuoteIndex {
                next.swapAt(0, next.count - 1)
            }
            state.deck = next
        }
        let index = state.deck.removeLast()
        state.lastQuoteIndex = index
        if saveAfter { save() }
        return quotes[index]
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
