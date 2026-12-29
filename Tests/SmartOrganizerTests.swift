import Foundation

@main
enum SmartOrganizerTests {
    static func main() {
        func classify(_ id: String, _ name: String, file: String = "", cat: String? = nil, util: Bool = false,
                      overrides: [String: String] = [:]) -> String {
            let filename = file.isEmpty ? (name + ".app") : file
            return SmartOrganizer.classify(id: id, name: name, filename: filename,
                                           categoryType: cat, isUtility: util, overrides: overrides)
        }

        precondition(classify("com.tencent.xinWeChat", "微信") == "social")
        precondition(classify("com.tencent.qqmusicmac", "QQ音乐") == "media", "QQ音乐 must be media, not social")
        precondition(classify("com.tencent.qq", "QQ") == "social")
        precondition(classify("com.lemon.lvpro", "剪映专业版") == "design")
        precondition(classify("com.blackmagic-design.davinciresolve", "DaVinci Resolve") == "design")
        precondition(classify("com.microsoft.vscode", "Visual Studio Code") == "dev")
        precondition(classify("com.example.codeeditor", "Code Editor") == "dev")
        precondition(classify("com.apple.Terminal", "终端", util: true) == "dev")
        precondition(classify("com.kingsoft.wpsoffice.mac", "WPS Office") == "office")
        precondition(classify("com.alibaba.dingtalkmac", "钉钉") == "office")
        precondition(classify("com.netease.163music", "网易云音乐") == "media")
        precondition(classify("com.bilibili.bilibilipc", "哔哩哔哩") == "media")
        precondition(classify("com.example.encoded", "EncodeUtility") == "other", "short code token must not match encoded")
        precondition(classify("com.example.mytool", "某工具", cat: "public.app-category.utilities", util: true) == "tools")
        precondition(classify("com.example.unknown", "神秘软件", cat: "public.app-category.unknown") == "other")
        precondition(classify("com.adobe.photoshop", "Adobe Photoshop", overrides: ["com.adobe.photoshop": "office"]) == "office")

        let infos: [(id: String, name: String, filename: String, categoryType: String?, isUtility: Bool)] = [
            ("com.microsoft.vscode", "VS Code", "Visual Studio Code.app", nil, false),
            ("com.tencent.xinwechat", "微信", "WeChat.app", nil, false),
            ("com.unknown.app", "小众应用", "Unknown.app", nil, false)
        ]
        let buckets = SmartOrganizer.buildBuckets(entries: infos, overrides: [:])
        precondition(buckets["dev"] == ["com.microsoft.vscode"])
        precondition(buckets["social"] == ["com.tencent.xinwechat"])
        precondition(buckets["other"] == ["com.unknown.app"])

        print("SmartOrganizer tests passed")
    }
}
