import Foundation

struct AppEntry {
    let id: String
    let name: String
    let url: URL
    let isUtility: Bool
    let categoryType: String?
    fileprivate let terms: Set<String>
    fileprivate let initials: Set<String>

    init(id: String, name: String, url: URL, isUtility: Bool = false, categoryType: String? = nil) {
        self.id = id
        self.name = name
        self.url = url
        self.isUtility = isUtility
        self.categoryType = categoryType

        // Transliteration happens once on the scanning queue, never while typing.
        var names = Set([name, url.deletingPathExtension().lastPathComponent])
        names.formUnion(AppCatalog.aliases[id.lowercased()] ?? [])
        var terms = Set<String>()
        var initials = Set<String>()
        for text in names {
            terms.insert(AppCatalog.fold(text))
            var latin = text
            if text.unicodeScalars.contains(where: { (0x3400...0x9FFF).contains($0.value) }) {
                // The system transliterator reads 乐 as lè even in 音乐.
                let corrected = text.replacingOccurrences(of: "音乐", with: " yin yue ")
                latin = corrected.applyingTransform(.mandarinToLatin, reverse: false) ?? text
                terms.insert(AppCatalog.fold(latin))
            }
            let words = latin.split { !$0.isLetter && !$0.isNumber }
            if words.count > 1 {
                initials.insert(AppCatalog.fold(String(words.compactMap(\.first))))
                // Keep an embedded acronym intact, e.g. QQ音乐 also accepts "qqyy".
                let short = words.map { $0.allSatisfy(\.isUppercase) ? $0 : $0.prefix(1) }.joined()
                initials.insert(AppCatalog.fold(short))
            }
        }
        self.terms = terms
        self.initials = initials
    }
}

enum AppCatalog {
    // File names are stable across system languages. Unlisted Apple tools join “其他”.
    private static let mainApps = [
        "App Store", "Safari", "Mail", "Contacts", "Calendar", "Reminders", "Notes",
        "FaceTime", "Messages", "Maps", "FindMy", "Photo Booth", "Photos", "Preview",
        "Music", "Podcasts", "TV", "VoiceMemos", "Books", "Stocks", "Home",
        "Weather", "Clock", "Calculator", "Freeform", "Shortcuts", "Passwords", "System Settings",
        "iPhone Mirroring", "Image Playground", "Journal", "Games", "Phone", "QuickTime Player"
    ]
    private static let commonTools = [
        "Terminal", "Activity Monitor", "Disk Utility", "Screenshot", "TextEdit", "Dictionary",
        "Font Book", "Image Capture", "Time Machine"
    ]
    private static let excludedIDs: Set<String> = [
        "com.xiaochouti.launcher", "com.apple.launchpad.launcher", "com.apple.apps.launcher",
        "com.apple.campo" // The second Siri launcher has the same visible name and icon.
    ]
    fileprivate static let aliases: [String: [String]] = [
        "com.apple.safari": ["浏览器"], "com.apple.appstore": ["应用商店"],
        "com.apple.systempreferences": ["系统设置", "系统偏好设置", "设置"],
        "com.apple.terminal": ["终端", "命令行"], "com.apple.activitymonitor": ["活动监视器"],
        "com.apple.calculator": ["计算器"], "com.apple.notes": ["备忘录"],
        "com.apple.mobilesms": ["短信"], "com.apple.photos": ["相册"],
        "com.apple.screenshot.launcher": ["截图"], "com.apple.music": ["音乐"],
        "com.apple.ical": ["日历"], "com.apple.addressbook": ["通讯录"],
        "com.google.chrome": ["Chrome", "谷歌浏览器"], "com.tencent.xinwechat": ["微信"],
        "com.baidu.netdisk": ["百度网盘"], "com.tencent.meeting": ["腾讯会议"],
        "com.netease.163music": ["网易云音乐"], "com.tencent.qqmusicmac": ["QQ音乐"],
        "com.bilibili.bilibilipc": ["B站", "bilibili"], "com.lemon.lvpro": ["剪映"],
        "com.blackmagic-design.davinciresolve": ["达芬奇"], "com.adobe.photoshop": ["PS"],
        "com.adobe.lightroomclassiccc7": ["LR"], "com.microsoft.vscode": ["VS Code"],
        "com.openai.codex": ["Codex"]
    ]

    static func scan() -> [AppEntry] {
        let fm = FileManager.default
        let roots = [
            URL(fileURLWithPath: "/System/Applications"),
            URL(fileURLWithPath: "/Applications"),
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        ]
        var urls: [URL] = []
        for root in roots {
            guard let files = fm.enumerator(at: root, includingPropertiesForKeys: [],
                                           options: [.skipsHiddenFiles, .skipsPackageDescendants])
            else { continue }
            for case let url as URL in files {
                // Include vendor/suite/product folders without crawling large data trees.
                if files.level >= 4 { files.skipDescendants() }
                guard url.pathExtension.lowercased() == "app" else { continue }
                files.skipDescendants()
                urls.append(url)
            }
        }
        // Safari's link in /Applications can be marked hidden. Keychain Access moved in macOS 15.
        urls.append(URL(fileURLWithPath: "/Applications/Safari.app"))
        urls.append(URL(fileURLWithPath: "/System/Library/CoreServices/Applications/Keychain Access.app"))

        var seen = Set<String>()
        var ranked: [(entry: AppEntry, order: Int)] = []
        // Stable selection for duplicated installations, including symlinks.
        for url in urls.sorted(by: { $0.path < $1.path }) {
            let resolved = url.resolvingSymlinksInPath()
            let stem = resolved.deletingPathExtension().lastPathComponent
            guard stem != "小抽屉", let bundle = Bundle(url: resolved),
                  let info = bundle.infoDictionary, bundle.executableURL != nil else { continue }
            let id = bundle.bundleIdentifier.flatMap { $0.isEmpty ? nil : $0 } ?? "path:" + resolved.path
            let key = id.lowercased()
            guard !excludedIDs.contains(key) else { continue }

            let system = resolved.path.hasPrefix("/System/") && key.hasPrefix("com.apple.")
            if !system && isSupportTool(stem.lowercased(), info: info) { continue }
            guard seen.insert(key).inserted else { continue }

            let display = fm.displayName(atPath: resolved.path)
            let title = display.lowercased().hasSuffix(".app") ? String(display.dropLast(4)) : display
            let primary = system ? mainApps.firstIndex(of: stem) : nil
            let isUtility = system && primary == nil
            let app = AppEntry(id: id, name: title.isEmpty ? stem : title, url: resolved,
                               isUtility: isUtility, categoryType: info["LSApplicationCategoryType"] as? String)
            let toolOrder = commonTools.firstIndex(of: stem) ?? commonTools.count
            let order = primary ?? (isUtility ? mainApps.count + toolOrder : Int.max)
            ranked.append((app, order))
        }

        return ranked.sorted { lhs, rhs in
            if lhs.order != rhs.order { return lhs.order < rhs.order }
            let result = lhs.entry.name.localizedStandardCompare(rhs.entry.name)
            return result == .orderedSame ? lhs.entry.id < rhs.entry.id : result == .orderedAscending
        }.map(\.entry)
    }

    private static func isSupportTool(_ name: String, info: [String: Any]) -> Bool {
        if name.hasPrefix("uninstall") || name.hasSuffix("uninstaller") || name.hasPrefix("卸载") {
            return true
        }
        // LSUIElement also covers user-facing menu-bar apps. Plists may encode flags
        // as booleans, integers or strings.
        func enabled(_ key: String) -> Bool {
            (info[key] as? NSNumber)?.boolValue ?? (info[key] as? NSString)?.boolValue ?? false
        }
        if info["LSApplicationCategoryType"] != nil { return false }
        return enabled("LSBackgroundOnly") || (enabled("LSUIElement") &&
            (name.hasSuffix("helper") || name.hasSuffix("agent") || name.hasSuffix("applicationmanager")))
    }

    fileprivate static func fold(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
        return folded.filter { $0.isLetter || $0.isNumber }
    }

    static func search(_ query: String, in entries: [AppEntry]) -> [AppEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let isFileName = trimmed.count > 4 && trimmed.lowercased().hasSuffix(".app")
        let key = fold(isFileName ? String(trimmed.dropLast(4)) : trimmed)
        guard !key.isEmpty else {
            return trimmed.isEmpty ? entries : []
        }
        // Equal scores preserve the input order, including a user's own arrangement.
        var groups = Array(repeating: [AppEntry](), count: 5)
        for app in entries {
            if app.terms.contains(key) {
                groups[0].append(app)
            } else if app.initials.contains(key) {
                groups[1].append(app)
            } else if app.terms.contains(where: { $0.hasPrefix(key) }) {
                groups[2].append(app)
            } else if app.initials.contains(where: { $0.hasPrefix(key) }) {
                groups[3].append(app)
            } else if app.terms.contains(where: { $0.contains(key) }) {
                groups[4].append(app)
            }
        }
        return groups.flatMap { $0 }
    }
}
