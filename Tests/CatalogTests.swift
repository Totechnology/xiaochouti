import Foundation

// swiftc Sources/Catalog.swift Tests/CatalogTests.swift -o /tmp/catalog-tests && /tmp/catalog-tests
@main
enum CatalogTests {
    static func main() {
        func app(_ id: String, _ name: String, _ filename: String) -> AppEntry {
            AppEntry(id: id, name: name, url: URL(fileURLWithPath: "/Applications/\(filename).app"))
        }

        let sample = [
            app("com.apple.Maps", "地图", "Maps"),
            app("com.adobe.Photoshop", "Adobe Photoshop", "Adobe Photoshop"),
            app("com.tencent.xinWeChat", "微信", "WeChat"),
            app("com.tencent.QQMusicMac", "QQ音乐", "QQMusic"),
            app("com.apple.Music", "音乐", "Music"),
            app("com.apple.systempreferences", "系统设置", "System Settings"),
            app("test.other", "系统信息", "System Information")
        ]
        func matches(_ query: String) -> [String] {
            AppCatalog.search(query, in: sample).map(\.name)
        }

        precondition(matches("  ") == sample.map(\.name))
        precondition(matches("…").isEmpty && matches("无结果").isEmpty)
        precondition(matches("wei xin") == ["微信"])
        precondition(matches("ＷＸ") == ["微信"])
        precondition(matches("  WeChat.APP ") == ["微信"])
        precondition(matches("音乐") == ["音乐", "QQ音乐"])
        precondition(matches("yinYue") == ["音乐", "QQ音乐"])
        precondition(matches("qqyy") == ["QQ音乐"])
        precondition(matches("PS").first == "Adobe Photoshop")
        precondition(matches("系统") == ["系统设置", "系统信息"])
        precondition(matches("xtsz") == ["系统设置"])
        precondition(matches("偏好") == ["系统设置"])

        // Exercise discovery on this Mac without opening any application.
        let installed = AppCatalog.scan()
        let ids = installed.map { $0.id.lowercased() }
        precondition(Set(ids).count == ids.count)
        precondition(!ids.contains("com.xiaochouti.launcher"))
        precondition(installed.allSatisfy { !$0.name.isEmpty && $0.url.pathExtension.lowercased() == "app" })
        let terminal = installed.first { $0.id == "com.apple.Terminal" }
        precondition(terminal?.isUtility == true)
        if FileManager.default.fileExists(atPath: "/Applications/Safari.app") {
            precondition(ids.contains("com.apple.safari"))
        }
        print("Catalog tests passed (\(installed.count) apps)")
    }
}
