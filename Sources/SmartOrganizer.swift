import Foundation

struct OrganizerCategory: Hashable {
    let id: String
    let title: String
    let emoji: String
    let color: String
}

/// Pure-Foundation, offline app classifier. Order: user override > strong name/bundle rules > Info.plist category > utility > other.
enum SmartOrganizer {
    static let dev = OrganizerCategory(id: "dev", title: "开发工具", emoji: "💻", color: "aurora")
    static let design = OrganizerCategory(id: "design", title: "设计创作", emoji: "🎨", color: "sunset")
    static let office = OrganizerCategory(id: "office", title: "办公效率", emoji: "📄", color: "quantum")
    static let media = OrganizerCategory(id: "media", title: "影音娱乐", emoji: "🎬", color: "nebula")
    static let social = OrganizerCategory(id: "social", title: "社交通讯", emoji: "💬", color: "aurora")
    static let tools = OrganizerCategory(id: "tools", title: "系统工具", emoji: "🛠️", color: "titanium")
    static let other = OrganizerCategory(id: "other", title: "其他应用", emoji: "📦", color: "titanium")

    static let categories: [OrganizerCategory] = [dev, design, office, media, social, tools]
    static let allCategories: [OrganizerCategory] = categories + [other]

    static func category(for id: String) -> OrganizerCategory {
        allCategories.first { $0.id == id } ?? other
    }

    static let overridesKey = "organizer.categoryOverrides"

    static func loadOverrides(from defaults: UserDefaults = .standard) -> [String: String] {
        defaults.dictionary(forKey: overridesKey) as? [String: String] ?? [:]
    }

    static func saveOverride(_ categoryID: String?, appID: String, defaults: UserDefaults = .standard) {
        var map = loadOverrides(from: defaults)
        if let categoryID {
            map[appID.lowercased()] = categoryID
        } else {
            map.removeValue(forKey: appID.lowercased())
        }
        defaults.set(map, forKey: overridesKey)
    }

    private struct Rule {
        let category: String
        let bundles: [String]
        let words: [String]
    }

    private static let rules: [Rule] = [
        Rule(category: dev.id,
             bundles: ["com.microsoft.vscode", "com.jetbrains", "org.jetbrains",
                       "com.google.android.studio", "com.sublimetext", "com.sublimehq.sublimetext", "org.eclipse",
                       "com.apple.dt.xcode", "com.github", "org.git-scm", "com.docker", "io.docker", "com.tinyappiterm",
                       "com.googlecode.iterm2", "dev.warp.warp", "com.postmanlabs.mac", "com.todesktop.230313mzl4w4u92",
                       "com.openai.codex", "com.cursor", "com.todesktop.cursor", "io.dbeaver", "com.oracle.sqldeveloper",
                       "com.charlesproxy", "com.proxyman.nslocal", "org.wireshark", "com.macports", "org.homebrew"],
             words: ["xcode", "vscode", "cursor", "iterm", "warp", "terminal", "终端", "docker", "postman",
                     "sublime", "intellij", "pycharm", "goland", "clion", "webstorm", "rider", "datagrip", "appcode",
                     "android studio", "eclipse", "sourcetree", "fork", "tower", "dbeaver", "codex", "code runner",
                     "开发者工具", "微信开发者工具", "hbuilder", "deveco", "android sdk", "simulator", "模拟器",
                     "proxyman", "charles", "wireshark", "cyberduck", "transmit", "filezilla", "code", "编程", "git"]),
        Rule(category: design.id,
             bundles: ["com.adobe.photoshop", "com.adobe.lightroom", "com.adobe.illustrator", "com.adobe.premierepro",
                       "com.adobe.aftereffects", "com.adobe.indesign", "com.adobe.bridge",
                       "com.blackmagic-design.davinciresolve", "com.figma", "com.bohemiancoding.sketch",
                       "com.apple.finalcutpro", "com.apple.motion", "com.lemon.lvpro", "com.canva", "org.blenderfoundation"],
             words: ["photoshop", "lightroom", "illustrator", "indesign", "figma", "sketch", "affinity", "canva",
                     "可画", "inkscape", "blender", "cinema 4d", "c4d", "after effects", "aftereffects", "premiere",
                     "final cut", "finalcut", "剪映", "capcut", "达芬奇", "davinci", "resolve", "像素蛋糕", "醒图",
                     "美图", "procreate", "krita", "medibang", "principle", "framer", "mastergo", "即时设计", "蓝湖",
                     "lunacy", "acorn", "pixelmator", "luminar", "capture one", "captureone", "coreldraw", "rhino",
                     "犀牛", "sketchup", "草图大师", "autocad", "cad", "zbrush", "maya", "nuke", "绘画", "设计"]),
        Rule(category: office.id,
             bundles: ["com.microsoft.word", "com.microsoft.excel", "com.microsoft.powerpoint", "com.microsoft.outlook",
                       "com.microsoft.teams", "com.microsoft.onenote", "com.kingsoft.wpsoffice", "cn.wps",
                       "com.apple.iwork.pages", "com.apple.iwork.numbers", "com.apple.iwork.keynote",
                       "com.google.chrome", "org.mozilla.firefox", "com.microsoft.edgemac", "company.thebrowser.browser",
                       "com.brave.browser", "com.apple.safari", "com.quark.browser", "com.apple.stocks", "com.apple.books",
                       "com.notion.id", "md.obsidian", "com.evernote", "com.yinxiang", "com.tinyspeck.slackmacgap",
                       "com.electron.lark", "com.ss.feishu", "com.alibaba.dingtalkmac", "com.tencent.wework",
                       "com.tencent.meeting", "us.zoom.xos", "com.cisco.webexmeetings", "com.baidu.netdisk",
                       "com.alibabacloud.drive", "com.aliyundrive", "com.quark.desktop", "com.todoist", "com.culturedcode.things"],
             words: ["word", "excel", "powerpoint", "wps", "office", "pages", "numbers", "keynote", "notion",
                     "obsidian", "evernote", "印象笔记", "craft", "飞书", "lark", "钉钉", "dingtalk", "企业微信",
                     "wework", "腾讯会议", "zoom", "webex", "teams", "会议", "网盘", "云盘", "baidu.netdisk",
                     "onedrive", "dropbox", "googledrive", "google drive", "坚果云", "todoist", "things", "omnifocus",
                     "滴答清单", "trello", "linear", "asana", "notability", "goodnotes", "marginnote", "pdf",
                     "acrobat", "deepl", "欧路词典", "有道词典", "翻译", "calendly", "mindnode", "xmind", "幕布", "flomo",
                     "chrome", "firefox", "safari", "browser", "浏览器"]),
        Rule(category: social.id,
             bundles: ["com.tencent.xinwechat", "com.tencent.qq", "com.tencent.tim", "com.tencent.qqbroker",
                       "org.whispersystems.signal-desktop", "net.whatsapp.whatsapp", "ru.keepcoder.telegram",
                       "org.telegram.desktop", "com.hnc.discord", "com.tinyspeck.slackmacgap", "com.facebook.archon"],
             words: ["wechat", "微信", "qq", "tim", "whatsapp", "telegram", "signal", "discord", "slack", "line",
                     "instagram", "facebook", "twitter", "微博", "weibo", "reddit", "kook", "yy语音", "陌陌", "探探",
                     "小红书", "即刻"]),
        Rule(category: media.id,
             bundles: ["com.apple.music", "com.apple.tv", "com.apple.podcasts", "com.apple.quicktimeplayerx",
                       "com.netease.163music", "com.tencent.qqmusicmac", "com.spotify.client", "com.bilibili.bilibilipc",
                       "tv.danmaku.bilibilihd", "com.qiyi.player", "com.tencent.qqlive", "com.youku.mac",
                       "org.videolan.vlc", "com.colliderli.iina", "io.mpv", "com.plexapp.plexmediaplayer",
                       "org.obsproject.obs-studio", "com.valvesoftware.steam", "com.epicgames.epicgameslauncher",
                       "com.bytedance.douyin", "com.ss.android.ugc"],
             words: ["抖音", "douyin", "西瓜视频", "网易爆米花", "音乐", "music", "spotify", "网易云", "qq音乐", "酷狗", "酷我", "咪咕", "喜马拉雅", "播客",
                     "bilibili", "哔哩哔哩", "b站", "爱奇艺", "腾讯视频", "优酷", "芒果", "vlc", "iina", "mpv",
                     "infuse", "plex", "emby", "jellyfin", "quicktime", "potplayer", "obs", "直播", "steam",
                     "epic games", "wegame", "minecraft", "原神", "genshin", "游戏", "game", "retroarch", "openemu",
                     "汽水音乐", "网易云音乐", "cubase", "pro tools", "protools", "logic pro", "ableton", "fl studio",
                     "studio one", "nuendo", "reaper", "melodyne", "audacity", "izotope"]),
        Rule(category: tools.id,
             bundles: ["com.apple.systempreferences", "com.apple.terminal", "com.apple.activitymonitor",
                       "com.apple.diskutility", "com.apple.keychainaccess", "com.apple.console", "com.apple.airportutility",
                       "com.agilebits.onepassword7", "com.1password.1password", "com.bitwarden.desktop",
                       "com.apple.calculator", "com.apple.clock", "com.apple.weather", "com.apple.findmy", "com.apple.home",
                       "org.hammerspoon.hammerspoon", "org.pqrs.karabiner-elements.settings", "com.bettertouchtool",
                       "com.runningwithcrayons.alfred", "com.raycast.macos", "app.parallels.desktop.console",
                       "com.utmapp.utm", "com.vmware.fusion", "org.virtualbox.app.virtualbox", "io.tailscale.ipn.macos",
                       "com.wireguard.macos", "com.sindresorhus.hyperduck"],
             words: ["alfred", "raycast", "cleanmymac", "appcleaner", "app cleaner", "清理", "卸载", "uninstall",
                     "istat", "bartender", "hidden bar", "magnet", "rectangle", "moom", "hammerspoon", "karabiner",
                     "bettertouchtool", "utm", "parallels", "vmware", "virtualbox", "虚拟机", "1password", "bitwarden",
                     "keepass", "密码", "password", "surge", "clash", "v2ray", "sing-box", "shadowrocket", "stash",
                     "quantumult", "mihomo", "tailscale", "wireguard", "zerotier", "加速器", "代理", "keka", "bandizip",
                     "betterzip", "the unarchiver", "解压", "压缩", "downie", "permute", "handbrake", "transnomino",
                     "filezilla", "监控", "monitor", "磁盘", "disk", "驱动", "driver", "fan", "风扇", "电池", "battery",
                     "snipaste", "截图", "远程", "remote desktop"])
    ]

    private static let categoryTypeMap: [String: String] = [
        "public.app-category.developer-tools": "dev",
        "public.app-category.graphics-design": "design",
        "public.app-category.photography": "design",
        "public.app-category.business": "office",
        "public.app-category.productivity": "office",
        "public.app-category.finance": "office",
        "public.app-category.education": "office",
        "public.app-category.reference": "office",
        "public.app-category.news": "office",
        "public.app-category.medical": "office",
        "public.app-category.lifestyle": "office",
        "public.app-category.food-and-drink": "office",
        "public.app-category.shopping": "office",
        "public.app-category.travel": "office",
        "public.app-category.sports": "office",
        "public.app-category.weather": "tools",
        "public.app-category.navigation": "tools",
        "public.app-category.video": "media",
        "public.app-category.music": "media",
        "public.app-category.entertainment": "media",
        "public.app-category.games": "media",
        "public.app-category.social-networking": "social",
        "public.app-category.utilities": "tools",
        "public.app-category.healthcare-fitness": "tools",
        "public.app-category.books": "office"
    ]

    static func classify(id: String, name: String, filename: String? = nil,
                         categoryType: String? = nil, isUtility: Bool = false,
                         overrides: [String: String] = [:]) -> String {
        let lowerID = id.lowercased()
        if let override = overrides[lowerID], allCategories.contains(where: { $0.id == override }) {
            return override
        }
        let stem = filename ?? (id.hasPrefix("path:") ? String(id.dropFirst(5)) : name)
        let bundle = lowerID.hasPrefix("path:") ? "" : lowerID
        let bundleParts = bundle.split(separator: ".").map(String.init)
        let haystack = (name + " " + (stem as NSString).deletingPathExtension + " " + bundle).lowercased()

        for rule in rules {
            if !bundle.isEmpty && rule.bundles.contains(where: { prefix in
                let p = prefix.lowercased()
                return bundle == p || bundle.hasPrefix(p + ".")
            }) {
                return rule.category
            }
            for word in rule.words {
                if matchesWord(word, in: haystack, tokens: bundleParts + nameTokens(name, stem: stem)) {
                    return rule.category
                }
            }
        }

        if let categoryType, let mapped = categoryTypeMap[categoryType] {
            return mapped
        }
        if isUtility { return tools.id }
        return other.id
    }

    private static func nameTokens(_ name: String, stem: String) -> [String] {
        let combined = name + " " + (stem as NSString).deletingPathExtension
        return combined.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { $0.lowercased() }
    }

    private static func matchesWord(_ word: String, in text: String, tokens: [String]) -> Bool {
        let isASCII = word.unicodeScalars.allSatisfy { $0.isASCII }
        if !isASCII {
            return text.contains(word)
        }
        let lower = word.lowercased()
        if tokens.contains(lower) { return true }
        // Longer ASCII names may be concatenated in file names (e.g. "AdobePhotoshop").
        if lower.count >= 5 { return text.contains(lower) }
        return false
    }

    /// Builds category buckets for all categories including "other". Unchecked categories stay outside.
    static func buildBuckets(entries: [(id: String, name: String, filename: String, categoryType: String?, isUtility: Bool)],
                             overrides: [String: String]) -> [String: [String]] {
        var groups: [String: [String]] = [:]
        for entry in entries {
            let cat = classify(id: entry.id, name: entry.name, filename: entry.filename,
                               categoryType: entry.categoryType, isUtility: entry.isUtility, overrides: overrides)
            groups[cat, default: []].append(entry.id)
        }
        var result: [String: [String]] = [:]
        for cat in allCategories {
            result[cat.id] = groups[cat.id] ?? []
        }
        return result
    }
}
