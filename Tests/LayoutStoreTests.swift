import Foundation

// swiftc Sources/LayoutStore.swift Tests/LayoutStoreTests.swift -o /tmp/layout-tests && /tmp/layout-tests
@main
enum LayoutStoreTests {
    static func main() {
        let suite = "LayoutStoreTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let ids = ["a", "b", "c", "d", "e", "f"]
        let tools = ["e", "c", "f", "uninstalled"]
        var store = LayoutStore(defaults: defaults)
        store.sync(ids: ids + ["", "  ", "a", "c"], utilities: tools)
        let original = store.tiles
        precondition(original.map(\.appIDs) == [["a"], ["b"], ["c", "e", "f"], ["d"]])
        let folder = original[2].id
        precondition(original[2].isFolder && original[2].name == "其他")
        store.sync(ids: [], utilities: [])
        precondition(store.tiles == original)

        store.move("a", to: 2)
        precondition(store.tiles.map(\.id) == ["b", folder, "a", "d"])
        store.move(folder, to: .min)
        store.rename(folder, to: " 常用工具 \n")
        store.rename(folder, to: "  ")
        store.setColor(folder, to: "quantum")
        store.setColor(folder, to: "   ")
        precondition(store.tiles[0].color == nil)
        store.setColor(folder, to: "quantum")
        store.reorder("c", in: folder, to: .max)
        store.group("b", onto: folder)
        precondition(store.tiles[0].appIDs == ["e", "f", "c", "b"])
        store.group("a", onto: "d")
        let second = store.tiles[1].id
        precondition(store.tiles[1].name == "文件夹" && store.tiles[1].appIDs == ["d", "a"])
        store.group("e", onto: second)
        store.extract("d", to: 1)
        store.hide("f")
        store.hide("f")

        let expected = store.tiles
        store = LayoutStore(defaults: defaults)
        store.sync(ids: ids.reversed(), utilities: tools)
        precondition(store.tiles == expected && store.tiles[0].name == "常用工具" && store.tiles[0].color == "quantum")
        precondition(store.tiles.map(\.appIDs) == [["c", "b"], ["d"], ["a", "e"]])
        precondition(store.hiddenIDs == ["f"])
        store.group("a", onto: second)
        store.hide(second)
        store.extract("d", to: 0)
        store.restore("a")
        precondition(store.tiles == expected)

        store.extract("c", to: 100)
        store.hide("e")
        precondition(store.tiles == ["b", "d", "a", "c"].map(Tile.init(appID:)))
        store.restore("f")
        store.restoreAll()
        precondition(store.tiles.map(\.id) == ["b", "d", "a", "c", "f", "e"])
        precondition(store.hiddenIDs.isEmpty)
        store.hide("a")
        store.sync(ids: ids, utilities: tools)
        store.reset()
        precondition(store.tiles.map(\.appIDs) == original.map(\.appIDs))
        precondition(store.hiddenIDs.isEmpty)

        store.hide("d")
        store.sync(ids: ["x", "f", "b", "a", "y"], utilities: ["f"])
        precondition(store.tiles.map(\.id) == ["a", "b", "f", "x", "y"])
        precondition(store.hiddenIDs.isEmpty)
        for item in store.tiles { store.hide(item.id) }
        store = LayoutStore(defaults: defaults)
        store.sync(ids: ["x", "f", "b", "a", "y"], utilities: [])
        precondition(store.tiles.isEmpty && store.hiddenIDs == ["a", "b", "f", "x", "y"])

        // Duplicate IDs and colliding folder IDs must not produce duplicate cells.
        let damaged = """
        {"hiddenIDs":["b","b"],"tiles":[
          {"id":"c","name":"","appIDs":["a","b","a","c"]},
          {"id":"d","name":"旧名称","appIDs":["d","c"]},
          {"id":"d","name":"常用","appIDs":["e","f"]}
        ]}
        """
        defaults.set(Data(damaged.utf8), forKey: "launchpad.layout.v1")
        store = LayoutStore(defaults: defaults)
        store.sync(ids: ids, utilities: tools)
        precondition(store.hiddenIDs == ["b"])
        precondition(store.tiles.map(\.appIDs) == [["a", "c"], ["d"], ["e", "f"]])
        precondition(store.tiles.map(\.name) == ["文件夹", "", "常用"])
        precondition(Set(store.tiles.filter(\.isFolder).map(\.id) + ids).count == ids.count + 2)
        defaults.set(Data("invalid JSON".utf8), forKey: "launchpad.layout.v1")
        store = LayoutStore(defaults: defaults)
        store.sync(ids: ids, utilities: tools)
        precondition(store.tiles.map(\.appIDs) == original.map(\.appIDs))
        testBatchOperations(defaults: defaults)
        testUndoBackupAndOrganize()
        print("LayoutStore tests passed")
    }

    private static func testUndoBackupAndOrganize() {
        let suite = "LayoutStoreTests.Undo." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let ids = ["com.example.vscode", "com.example.sketch", "com.example.pages", "com.example.vlc",
                   "com.example.wechat", "com.example.cleaner", "g", "h"]
        let store = LayoutStore(defaults: defaults)
        store.sync(ids: ids, utilities: ["com.example.cleaner"])
        let baseline = store.tiles

        // Multi-step undo/redo including cover and color.
        store.move("g", to: 0)
        precondition(store.canUndo && !store.canRedo)
        store.group("com.example.vscode", onto: "g")
        let folderID = store.tiles[0].id
        store.rename(folderID, to: "写代码")
        store.setColor(folderID, to: "quantum")
        store.setCover(folderID, to: "emoji:💻")
        precondition(store.tiles[0].cover == "emoji:💻")
        let customized = store.tiles

        // No-op mutation does not add an undo entry.
        store.setCover(folderID, to: "emoji:💻")
        store.rename(folderID, to: "写代码")

        for _ in 0..<5 { precondition(store.undo()) }
        precondition(!store.canUndo)
        precondition(store.tiles == baseline)
        precondition(store.canRedo)
        for _ in 0..<5 { precondition(store.redo()) }
        precondition(!store.canRedo && store.tiles == customized)
        precondition(LayoutStore(defaults: defaults).tiles == customized)

        // Dissolve is a single undoable step and preserves cover before/after.
        store.dissolve(folderID)
        precondition(!store.tiles.contains(where: { $0.id == folderID }))
        precondition(store.undo())
        precondition(store.tiles == customized && store.tiles[0].cover == "emoji:💻")
        store.dissolve(folderID)
        _ = store.undo()

        // Partial batch split must keep cover on surviving folder.
        store.group("h", onto: folderID)
        let bigger = store.tiles.first { $0.id == folderID }!.id
        store.setCover(bigger, to: "symbol:hammer.fill")
        _ = store.moveBatch(["com.example.vscode"], to: .max)
        if let survivor = store.tiles.first(where: { $0.id == bigger }) {
            precondition(survivor.cover == "symbol:hammer.fill")
        }

        // Snapshots dedupe, cap at 15, and survive reload.
        let snapSuite = "LayoutStoreTests.Snap." + UUID().uuidString
        let snapDefaults = UserDefaults(suiteName: snapSuite)!
        defer { snapDefaults.removePersistentDomain(forName: snapSuite) }
        let snapStore = LayoutStore(defaults: snapDefaults)
        snapStore.sync(ids: ids, utilities: [])
        snapStore.createSnapshot(reason: "第一次")
        snapStore.createSnapshot(reason: "重复不应入列")
        precondition(snapStore.snapshots.count == 1)
        var pos = snapStore.tiles.firstIndex(where: { $0.id == "g" })!
        for i in 1...20 {
            let next = (pos + 1) % ids.count
            snapStore.move("g", to: next)
            pos = snapStore.tiles.firstIndex(where: { $0.id == "g" })!
            snapStore.createSnapshot(reason: "快照 \(i)")
        }
        precondition(snapStore.snapshots.count == 15)
        precondition(LayoutStore(defaults: snapDefaults).snapshots.count == 15)

        // Export / import roundtrip preserves cover + color and supports undo of the import itself.
        let exportStore = LayoutStore(defaults: defaults)
        exportStore.sync(ids: ids, utilities: [])
        let exported = try! exportStore.makeExportData(name: "测试布局", appVersion: "1.6")
        let exportedTiles = exportStore.tiles
        exportStore.reset()
        let result = try! exportStore.importData(exported)
        precondition(result.missingApps == 0 && result.matchedApps == exportedTiles.flatMap(\.appIDs).count)
        precondition(exportStore.tiles == exportedTiles)
        let lastTopID = exportStore.tiles.last!.id
        exportStore.move(lastTopID, to: 0)
        let movedState = exportStore.tiles
        precondition(movedState != exportedTiles)
        _ = try! exportStore.importData(exported)
        precondition(exportStore.tiles == exportedTiles)
        precondition(exportStore.undo() && exportStore.tiles == movedState, "undo must restore layout before import")
        precondition(exportStore.redo() && exportStore.tiles == exportedTiles)

        // Import skips uninstalled apps and keeps installed apps missing from the file.
        let beforeImportTiles = exportStore.tiles
        let missingJSON = """
        {"format":"xiaochouti.layout","version":1,"exportedAt":"2026-12-29T03:00:00Z",
         "tiles":[{"id":"folder:x","name":"开发","appIDs":["com.example.vscode","com.gone.app"],"color":"aurora","cover":"emoji:💻"}],
         "hiddenIDs":[]}
        """
        let imp = try! exportStore.importData(Data(missingJSON.utf8))
        precondition(imp.missingApps == 1)
        precondition(!exportStore.tiles.flatMap(\.appIDs).contains("com.gone.app"))
        precondition(Set(beforeImportTiles.flatMap(\.appIDs)).subtracting(exportStore.tiles.flatMap(\.appIDs)).isEmpty)
        precondition(exportStore.undo())
        precondition(exportStore.tiles == beforeImportTiles)

        // Smart organize: keepExistingFolders leaves custom folders alone and groups loose apps at front.
        let orgSuite = "LayoutStoreTests.Organize." + UUID().uuidString
        let orgDefaults = UserDefaults(suiteName: orgSuite)!
        defer { orgDefaults.removePersistentDomain(forName: orgSuite) }
        let orgStore = LayoutStore(defaults: orgDefaults)
        let all = ["v1", "v2", "m1", "m2", "m3", "m4", "k1", "k2", "x1"]
        orgStore.sync(ids: all, utilities: [])
        orgStore.group("k1", onto: "k2")
        let keptFolderID = orgStore.tiles.first { $0.appIDs.contains("k1") }!.id
        orgStore.rename(keptFolderID, to: "我的保留夹")
        orgStore.setColor(keptFolderID, to: "sunset")
        orgStore.setCover(keptFolderID, to: "emoji:🎮")
        orgStore.group("m4", onto: keptFolderID)
        let customMembers = orgStore.tiles.first { $0.id == keptFolderID }!.appIDs

        let buckets = [
            OrganizeBucket(id: "dev", title: "开发工具", emoji: "💻", color: "aurora", appIDs: ["v1", "v2"]),
            OrganizeBucket(id: "media", title: "影音娱乐", emoji: "🎬", color: "nebula", appIDs: ["m1", "m2", "m3", "m4"]),
            OrganizeBucket(id: "office", title: "办公效率", emoji: "📄", color: "quantum", appIDs: ["x1"])
        ]
        let res = orgStore.applySmartOrganize(buckets: buckets, selected: ["dev", "media", "office"],
                                              keepExistingFolders: true, snapshotBefore: true)
        precondition(res.folders == 2 && res.apps == 5) // v1,v2 + m1,m2,m3 (m4 stays in custom folder); x1 single skipped
        let organizedTiles = orgStore.tiles
        precondition(organizedTiles[0].name == "开发工具" && organizedTiles[0].appIDs == ["v1", "v2"])
        precondition(organizedTiles[0].cover == "emoji:💻" && organizedTiles[0].color == "aurora")
        precondition(organizedTiles[1].name == "影音娱乐" && organizedTiles[1].appIDs == ["m1", "m2", "m3"])
        let keptAfter = organizedTiles.first { $0.id == keptFolderID }!
        precondition(keptAfter.appIDs == customMembers && keptAfter.color == "sunset" && keptAfter.cover == "emoji:🎮")
        precondition(organizedTiles.contains(Tile(appID: "x1")))
        precondition(orgStore.snapshots.first?.reason == "智能整理前")
        precondition(orgStore.undo() && orgStore.redo())
        precondition(orgStore.tiles == organizedTiles)

        // Re-running smart organize merges into existing category folder instead of duplicating it.
        let again = orgStore.applySmartOrganize(buckets: buckets, selected: ["dev"], keepExistingFolders: true)
        precondition(again.folders == 1) // "开发工具" moved to front block; no new duplicate
        precondition(orgStore.tiles.filter { $0.name == "开发工具" }.count == 1)

        // keepExistingFolders = false pulls category members out of user folders into clean category folders.
        let replaced = orgStore.applySmartOrganize(buckets: buckets, selected: ["media"], keepExistingFolders: false)
        precondition(replaced.folders == 1)
        let mediaTile = orgStore.tiles.first { $0.name == "影音娱乐" }!
        precondition(mediaTile.appIDs.contains("m4") && mediaTile.appIDs.count == 4)
        let customNow = orgStore.tiles.first { $0.id == keptFolderID }
        precondition(customNow == nil || !customNow!.appIDs.contains("m4"))
    }

    private static func testBatchOperations(defaults: UserDefaults) {
        let ids = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]
        let store = LayoutStore(defaults: defaults)
        store.sync(ids: ids, utilities: ["c", "d", "e", "f"])
        store.reset()
        store.hide("j")
        let original = store.tiles
        let tools = original[2].id

        // An invalid selection or destination must not extract a subset of the apps.
        precondition(store.moveBatch(["j", "stale"], to: 0) == nil)
        precondition(store.groupBatch(["j", "d"], into: nil) == nil)
        precondition(store.groupBatch(["a", "b"], into: "missing") == nil)
        precondition(store.groupBatch(["a", "b", tools], into: nil) == nil)
        precondition(store.groupBatch(["b", tools], into: tools) == nil)
        precondition(store.reorderBatch(["a", "b"], in: tools, to: 0) == nil)
        precondition(store.reorderBatch(["d"], in: "missing", to: 1) == nil)
        precondition(store.tiles == original)

        precondition(store.reorderBatch(["a", "f", "d"], in: tools, to: .max) == 2)
        precondition(store.tiles[2].appIDs == ["c", "e", "d", "f"])
        precondition(store.reorderBatch(["f", "d"], in: tools, to: .min) == 0)
        precondition(store.tiles[2].appIDs == ["d", "f", "c", "e"])

        // The first selected item is inside an existing folder that retains two members.
        let new = store.groupBatch(["h", "c", "d"], into: nil)!
        precondition(store.tiles.map(\.appIDs) == [["a"], ["b"], ["d","c","h"], ["f","e"], ["g"], ["i"]])
        precondition(store.tiles[2].name == "文件夹" && store.tiles[2].id == new)
        precondition(store.tiles[3].name == "其他" && store.tiles[3].id == tools)
        precondition(store.groupBatch([tools, "i"], into: new) == nil)

        // Selecting a folder and a child together keeps the entire folder intact.
        precondition(store.moveBatch([tools, "e", "c", "g"], to: .max) == 4)
        precondition(store.tiles.map(\.id) == ["a", "b", new, "i", "c", tools, "g"])
        precondition(store.tiles[5].appIDs == ["f", "e"])
        precondition(store.groupBatch(["d", "h"], into: new) == new)
        precondition(store.groupBatch(["d", "f", "a", "g"], into: new) == new)
        precondition(store.tiles.map(\.appIDs) == [["b"], ["d","h","a","f","g"], ["i"], ["c"], ["e"]])
        precondition(store.groupBatch(["e"], into: new) == new)
        precondition(store.moveBatch(["h", "d", "b", "i"], to: .min) == 0)
        precondition(store.tiles.map(\.id) == ["b", "d", "h", "i", new, "c"])
        precondition(store.tiles[4].appIDs == ["a", "f", "g", "e"])
        precondition(LayoutStore(defaults: defaults).tiles == store.tiles)

        // Selecting every child individually removes the emptied folder.
        precondition(store.moveBatch(["g", "e", "a", "b", "f"], to: 1) == 1)
        precondition(store.tiles.map(\.id) == ["d", "b", "a", "f", "g", "e", "h", "i", "c"])
        precondition(store.moveBatch(Set(ids), to: .max) == 0)
        let saved = LayoutStore(defaults: defaults)
        precondition(saved.tiles == store.tiles && saved.hiddenIDs == ["j"])
        precondition((saved.tiles.flatMap(\.appIDs) + saved.hiddenIDs).sorted() == ids)

        // Partial extraction keeping >=2 members preserves folder color.
        store.group("b", onto: "a")
        let colored = store.tiles.first(where: { $0.isFolder })!.id
        store.group("c", onto: colored)
        store.setColor(colored, to: "sunset")
        precondition(store.moveBatch(["c"], to: .max) != nil)
        precondition(store.tiles.first(where: { $0.id == colored })?.color == "sunset")
        precondition(LayoutStore(defaults: defaults).tiles.first(where: { $0.id == colored })?.color == "sunset")
    }
}
