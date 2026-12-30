import AppKit

/// Runs against an offscreen window in a separate test bundle. No clicks are sent to the desktop.
@main
enum LauncherTests {
    static func main() throws {
        _ = NSApplication.shared
        defer {
            if Bundle.main.bundleIdentifier == "com.xiaochouti.LauncherTests" {
                UserDefaults.standard.removePersistentDomain(forName: "com.xiaochouti.LauncherTests")
            }
        }
        let screen = NSScreen.main!
        let size = NSSize(width: 1440, height: 936)
        let frame = NSRect(origin: .zero, size: size)
        let window = DrawerWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let launcher = LauncherView(frame: frame)
        window.contentView = launcher
        window.appearance = NSAppearance(named: .darkAqua)
        launcher.prepare(on: screen)
        let deadline = Date().addingTimeInterval(6)
        while launcher.catalog.isEmpty && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.04))
        }
        precondition(!launcher.catalog.isEmpty)
        launcher.store.reset()
        launcher.reload()
        launcher.layoutSubtreeIfNeeded()
        launcher.recordDrawerOpen()

        let grid = launcher.grid
        precondition(grid.pageCount > 1 && grid.buttons.count == 35)
        precondition(grid.items[0].appIDs.first == "com.apple.AppStore")
        print("Grid \(grid.pageCount) pages. Icon size \(grid.iconSize).")
        func save(_ name:String) throws {
            guard let dest = ProcessInfo.processInfo.environment["PREVIEW_DIR"] else { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
            launcher.layoutSubtreeIfNeeded()
            let bitmap = launcher.bitmapImageRepForCachingDisplay(in: launcher.bounds)!
            launcher.cacheDisplay(in: launcher.bounds, to: bitmap)
            let data = bitmap.representation(using: .png, properties: [:])!
            try data.write(to: URL(fileURLWithPath: dest).appendingPathComponent(name + ".png"))
        }
        try save("Home")
        // No view construction is needed on a warmed page or a quick reversal.
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        let firstPage = grid.buttons
        let warmed = grid.subviews.flatMap(\.subviews).compactMap { $0 as? IconButton }
        precondition(warmed.contains { $0.index == grid.pageSize })
        let nextFirst = warmed.first { $0.index == grid.pageSize }!
        precondition(!nextFirst.isAccessibilityElement())
        if Motion.enabled {
            // Rubber-band overscroll on page 0 stretches progressively (less than 1:1, never zero).
            grid.track(200)
            let stretched = grid.layer?.sublayerTransform.m41 ?? 0
            precondition(stretched > 0 && stretched < 200)
            grid.snapBack()
            precondition(grid.layer?.sublayerTransform.m41 == 0)

            grid.track(-grid.bounds.width * 0.5)
            precondition(grid.layer?.sublayerTransform.m41 == -grid.bounds.width * 0.5)
            try save("Halfway")
            grid.snapBack()
            precondition(grid.layer?.sublayerTransform.m41 == 0)
        }
        grid.go(to: 1)
        precondition(grid.buttons.first === nextFirst)
        precondition(nextFirst.isAccessibilityElement() && !firstPage[0].isAccessibilityElement())
        try save("SecondPage")
        grid.track(100)
        grid.go(to: 0)
        precondition(firstPage.first === grid.buttons.first)
        grid.resetMotion()
        launcher.prepare(on: screen)
        precondition(firstPage.first === grid.buttons.first)
        print("Cached pages, interrupted swipes and window reuse passed")
        var dismissals = 0
        launcher.onDismiss = { dismissals += 1 }
        func backgroundGesture(dx: CGFloat, dy: CGFloat = 0, clicks: Int = 1) {
            let start = CGPoint(x: 55, y: 420)
            func event(_ type: NSEvent.EventType, _ progress: CGFloat) -> NSEvent {
                let point = CGPoint(x: start.x + dx*progress, y: start.y + dy*progress)
                return NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 1 + 0.45 * progress,
                                          windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                                          clickCount: clicks, pressure: 0.6)!
            }
            launcher.hitTest(start)!.mouseDown(with: event(.leftMouseDown, 0))
            precondition(launcher.mousePaging.isTracking)
            if dx != 0 || dy != 0 { window.sendEvent(event(.leftMouseDragged, 0.9)) }
            window.sendEvent(event(.leftMouseUp, 1))
            precondition(!launcher.mousePaging.isTracking)
        }
        backgroundGesture(dx: 0)
        backgroundGesture(dx: 8, dy: -120)
        backgroundGesture(dx: 42)
        precondition(dismissals == 0 && grid.page == 0)
        backgroundGesture(dx: -360)
        precondition(grid.page == 1 && dismissals == 0)
        backgroundGesture(dx: 380)
        precondition(grid.page == 0 && dismissals == 0)
        backgroundGesture(dx: 0, clicks: 2)
        precondition(dismissals == 1)
        print("Background click and mouse paging passed")
        launcher.animateEntrance()
        if Motion.enabled { precondition(grid.layer?.animation(forKey: "drawerTransition") != nil) }
        launcher.resetTransitions()
        let folder = grid.items.first(where: { $0.isFolder })!
        launcher.openFolder(folder)
        if Motion.enabled { precondition(launcher.panel.layer?.animation(forKey: "drawerTransition") != nil) }
        launcher.closeFolder()
        launcher.openFolder(folder)
        RunLoop.current.run(until: Date().addingTimeInterval(0.38))
        precondition(!launcher.panel.isHidden && !launcher.shade.isHidden && launcher.folderID == folder.id)
        precondition(launcher.folderGrid.items.count == folder.appIDs.count)
        // Per-folder glass color updates the open panel and tile without rebuilding unrelated state.
        launcher.setFolderColor("quantum")
        precondition(launcher.panel.theme.id == "quantum" && launcher.folder?.color == "quantum")
        try save("Folder")
        launcher.setFolderColor("nebula")
        try save("FolderNebula")
        launcher.setFolderColor(nil)
        precondition(launcher.panel.theme.id == launcher.glassTheme.id)
        backgroundGesture(dx: -320)
        if launcher.folderGrid.pageCount > 1 { precondition(launcher.folderGrid.page == 1) }
        precondition(grid.page == 0 && launcher.folderID == folder.id)
        launcher.closeFolder()
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        precondition(launcher.panel.isHidden && launcher.shade.isHidden)

        func center(_ button: IconButton) -> CGPoint {
            button.convert(CGPoint(x: button.iconFrame.midX, y: button.iconFrame.midY), to: nil)
        }
        func press(_ button: IconButton, end: CGPoint? = nil) {
            func sample(_ type: NSEvent.EventType, at p: CGPoint) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber,
                                   context: nil, eventNumber: 1, clickCount: 1, pressure: 0.5)!
            }
            let p = center(button)
            precondition(launcher.hitTest(p) === button)
            button.mouseDown(with: sample(.leftMouseDown, at: p))
            if let end { launcher.continuePress(sample(.leftMouseDragged, at: end)) }
            launcher.finishPress(sample(.leftMouseUp, at: end ?? p))
        }

        var opened: String?
        launcher.onLaunch = { opened = $0.id }
        let first = grid.items[0].id, second = grid.items[1].id
        let original = grid.items
        launcher.batch.entry.performClick(nil)
        precondition(launcher.batch.active)
        press(grid.buttons[0])
        press(grid.buttons[1])
        press(grid.buttons[7])
        precondition(launcher.batch.ids.count == 3 && grid.buttons[1].picked == true && opened == nil)
        try save("Batch")
        backgroundGesture(dx: -280)
        precondition(launcher.batch.ids.count == 3 && grid.page == 1)
        press(grid.buttons[0])
        precondition(launcher.batch.ids.count == 4)
        launcher.moveBatchToHome(at: 35)
        precondition(!launcher.batch.active && grid.items[35].id == first && grid.items[36].id == second)
        precondition(grid.items[37].id == original[7].id && grid.items[38].id == original[35].id)
        launcher.toggleBatch()
        press(grid.buttons[0])
        press(grid.buttons[1])
        launcher.batchGroup(into: nil)
        precondition(launcher.folder?.appIDs == [first,second])
        launcher.toggleBatch()
        launcher.pickPage()
        precondition(launcher.batch.ids.count == 2)
        launcher.batchExtract()
        precondition(launcher.folderID == nil && grid.items[35].id == first)
        launcher.store.reset()
        launcher.homePage = 0
        launcher.reload()
        launcher.toggleBatch()
        press(grid.buttons[0])
        press(grid.buttons[1])
        press(grid.buttons[0], end: center(grid.buttons[3]))
        precondition(launcher.folder?.appIDs == [first, second, original[3].id])
        launcher.closeFolder(animated: false)
        launcher.store.reset()
        launcher.reload()
        print("Multi-page and folder batch moves passed")
        press(grid.buttons[0])
        precondition(opened == first)
        press(grid.buttons[1], end: center(grid.buttons[0]))
        precondition(launcher.store.tiles.first?.appIDs == [first, second])
        press(grid.buttons[0])
        precondition(launcher.folderGrid.items.count == 2)
        press(launcher.folderGrid.buttons[1], end: CGPoint(x: 20,y: 30))
        precondition(launcher.folderID == nil && launcher.store.tiles[1].id == second)
        precondition(grid.items.first?.id == first)
        if grid.pageCount > 2 {
            grid.track(-60)
            grid.go(to: 2)
            precondition(grid.buttons.first?.tile.id == grid.items[grid.pageSize * 2].id)
        }
        grid.go(to: 1)
        precondition(launcher.homePage == 1)
        launcher.search.field.stringValue = "zhongduan"
        launcher.updateSearchIfNeeded()
        precondition(grid.items.first?.id == "com.apple.Terminal" && grid.selection == 0)
        try save("Search")
        launcher.clearSearch()
        precondition(grid.page == 1)
        launcher.homePage = 0
        // Verify folder internal drag-and-sort (including left-half drop onto neighbor).
        let folderForSort = launcher.store.tiles.first(where: { $0.isFolder })!
        let origOrder = folderForSort.appIDs
        precondition(origOrder.count >= 3)
        launcher.openFolder(folderForSort)
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        let fBtn0 = launcher.folderGrid.buttons[0]
        let fBtn1 = launcher.folderGrid.buttons[1]
        let leftHalfOfBtn1 = fBtn1.convert(CGPoint(x: fBtn1.bounds.width * 0.25, y: fBtn1.bounds.midY), to: nil)
        press(fBtn0, end: leftHalfOfBtn1)
        precondition(launcher.folder?.appIDs[0] == origOrder[1] && launcher.folder?.appIDs[1] == origOrder[0])
        // Dragging item 2 back to index 0 places it at the front.
        let fBtn2 = launcher.folderGrid.buttons[2]
        press(fBtn2, end: center(launcher.folderGrid.buttons[0]))
        precondition(launcher.folder?.appIDs[0] == origOrder[2])
        launcher.closeFolder(animated: false)
        launcher.store.reset()
        launcher.reload()

        // Regression: dropping an app anywhere in a folder cell (label / edge) must group it
        // instead of falling into reorder preview and sliding the folder out from under the pointer.
        launcher.homePage = 0
        launcher.reload()
        launcher.layoutSubtreeIfNeeded()
        if let folderIdx = grid.items.firstIndex(where: { $0.isFolder }),
           let appIdx = grid.items.firstIndex(where: { !$0.isFolder }),
           folderIdx < grid.pageSize, appIdx < grid.pageSize,
           let folderBtn = grid.buttons.first(where: { $0.index == folderIdx }),
           let appBtn = grid.buttons.first(where: { $0.index == appIdx }) {
            let draggedID = grid.items[appIdx].id
            let targetFolderID = grid.items[folderIdx].id
            // Bottom-right corner of the cell, well outside the old 56%×64% icon core.
            let corner = folderBtn.convert(CGPoint(x: folderBtn.bounds.maxX - 8, y: folderBtn.bounds.maxY - 6), to: nil)
            func synthetic(_ type: NSEvent.EventType, _ p: CGPoint) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: 3,
                                   windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                                   clickCount: 1, pressure: 0.5)!
            }
            let start = center(appBtn)
            appBtn.mouseDown(with: synthetic(.leftMouseDown, start))
            launcher.continuePress(synthetic(.leftMouseDragged, corner))
            precondition(grid.layer?.animation(forKey: "dragShift") == nil)
            if case .group(let target)? = launcher.drag?.drop {
                precondition(target == targetFolderID)
            } else {
                preconditionFailure("Expected folder drop target anywhere in the cell")
            }
            launcher.finishPress(synthetic(.leftMouseUp, corner))
            let movedIntoFolder = launcher.store.tiles.first(where: { $0.id == targetFolderID })?.appIDs.contains(draggedID) ?? false
            precondition(movedIntoFolder)
            launcher.store.reset()
            launcher.reload()
        } else {
            preconditionFailure("Default layout must expose a folder and a loose app on page 1")
        }

        // Verify pet stays in the right margin, clear of closeButton and window edge, and bubble passes clicks through.
        precondition(launcher.pet.hitTest(CGPoint(x: launcher.pet.frame.midX, y: launcher.pet.frame.midY)) === launcher.pet)
        precondition(launcher.pet.bubble.hitTest(CGPoint(x: launcher.pet.bubble.frame.midX, y: launcher.pet.bubble.frame.midY)) == nil)
        let beforePets = launcher.pet.store.petsCount
        let petClick = NSEvent.mouseEvent(with: .leftMouseDown,
                                          location: CGPoint(x: launcher.pet.frame.midX, y: launcher.pet.frame.midY),
                                          modifierFlags: [], timestamp: 2, windowNumber: window.windowNumber,
                                          context: nil, eventNumber: 2, clickCount: 1, pressure: 0.6)!
        launcher.pet.mouseDown(with: petClick)
        precondition(launcher.pet.store.petsCount == beforePets + 1 && !launcher.pet.bubble.isHidden)
        try save("PetInteract")

        for size in [NSSize(width: 1024, height: 640), NSSize(width: 2056, height: 1329), NSSize(width: 3440, height: 1440)] {
            launcher.setFrameSize(size)
            for mode in Density.allCases {
                launcher.density = mode
                launcher.layoutSubtreeIfNeeded()
                launcher.reload()
                for button in grid.buttons {
                    precondition(button.iconFrame.maxY + 16 <= button.frame.height + 1)
                    precondition(grid.bounds.contains(button.frame))
                }
                precondition(launcher.bounds.contains(launcher.pet.frame))
                precondition(launcher.pet.frame.minY >= launcher.closeButton.frame.maxY + 18)
            }
        }
        // MARK: - v1.6 Tests: Undo, Cover, Search Locate, Smart Organize, Backup

        launcher.setFrameSize(frame.size)
        launcher.density = .classic
        launcher.store.autoSnapshotEnabled = true
        launcher.store.reset()
        launcher.homePage = 0
        launcher.clearSearch()
        launcher.reload()

        // 1. Undo/redo restores exact layout via keyboard shortcut ⌘Z.
        let layoutBefore = launcher.store.tiles
        let lastTop = launcher.store.tiles.last!.id
        launcher.store.move(lastTop, to: 0)
        precondition(launcher.store.tiles != layoutBefore)
        func keyEvent(_ code: UInt16, _ flags: NSEvent.ModifierFlags, chars: String) -> NSEvent {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 1,
                             windowNumber: window.windowNumber, context: nil, characters: chars,
                             charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)!
        }
        precondition(launcher.handleKey(keyEvent(6, [.command], chars: "z")))
        precondition(launcher.store.tiles == layoutBefore && launcher.store.canRedo)
        precondition(launcher.handleKey(keyEvent(6, [.command, .shift], chars: "Z")))
        precondition(launcher.store.tiles.first?.id == lastTop)
        launcher.undoLayout()
        print("v1.6 Undo/Redo passed")

        // 2. Folder covers: Emoji, SF Symbol and app thumbnail persist and render on main grid.
        launcher.closeFolder(animated: false)
        let looseBeforeCovers = launcher.store.tiles.filter { !$0.isFolder }.map(\.id)
        if launcher.store.tiles.filter({ $0.isFolder }).count < 3, looseBeforeCovers.count >= 6 {
            launcher.store.group(looseBeforeCovers[1], onto: looseBeforeCovers[0])
            launcher.store.group(looseBeforeCovers[3], onto: looseBeforeCovers[2])
        }
        let coverFolders = Array(launcher.store.tiles.filter { $0.isFolder }.prefix(4))
        let someFolder = coverFolders[0]
        let sampleCovers = ["emoji:🎨", "symbol:hammer.fill", "app:" + someFolder.appIDs[0], "emoji:🎬"]
        let coverNames = ["设计创作", "开发工具", "效率合集", "影音娱乐"]
        let coverColors = ["sunset", "aurora", "quantum", "nebula"]
        for (index, tile) in coverFolders.enumerated() {
            launcher.store.setColor(tile.id, to: coverColors[index])
            launcher.store.rename(tile.id, to: coverNames[index])
            launcher.setFolderCover(tile.id, cover: sampleCovers[index])
            launcher.store.move(tile.id, to: index)
        }
        launcher.homePage = 0
        launcher.reload()
        grid.go(to: 0)
        launcher.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        try save("FolderCovers")
        launcher.setFolderCover(someFolder.id, cover: "emoji:💻")
        precondition(launcher.store.tiles.first { $0.id == someFolder.id }?.cover == "emoji:💻")
        // Cover survives batch move on surviving folders.
        launcher.store.move(someFolder.id, to: 1)
        precondition(launcher.store.tiles.first { $0.id == someFolder.id }?.cover == "emoji:💻")
        print("v1.6 Folder covers passed")

        // 3. Search locate (⌥ Return): jump to page, open folder, select & spotlight child.
        guard let locatedFolder = launcher.store.tiles.first(where: { $0.isFolder && $0.appIDs.count >= 2 }) else {
            fatalError("Expected folder")
        }
        let targetAppID = locatedFolder.appIDs[min(1, locatedFolder.appIDs.count - 1)]
        let targetEntry = launcher.catalog[targetAppID]!
        launcher.homePage = 0
        launcher.search.field.stringValue = targetEntry.name
        launcher.updateSearchIfNeeded()
        precondition(launcher.query == targetEntry.name && launcher.grid.items.contains(where: { $0.id == targetAppID }))
        launcher.grid.selection = launcher.grid.items.firstIndex { $0.id == targetAppID }
        try save("SearchBeforeLocate")
        precondition(launcher.locateSelectedSearchResult())
        precondition(launcher.query.isEmpty && launcher.folderID == locatedFolder.id)
        precondition(launcher.folderGrid.items.first(where: { $0.id == targetAppID })?.id == targetAppID)
        precondition(launcher.folderGrid.selection != nil)
        precondition(launcher.folderGrid.buttons.contains(where: { $0.tile.id == targetAppID }))
        try save("SearchLocate")
        launcher.closeFolder(animated: false)

        // Loose app search locate on another page.
        if launcher.store.tiles.count > 40, let loose = launcher.store.tiles.enumerated().first(where: { $0.offset >= 40 && !$0.element.isFolder }) {
            let looseApp = launcher.catalog[loose.element.id]!
            launcher.search.field.stringValue = looseApp.name
            launcher.updateSearchIfNeeded()
            launcher.grid.selection = launcher.grid.items.firstIndex { $0.id == looseApp.id }
            precondition(launcher.locateSelectedSearchResult())
            let expectedPage = loose.offset / launcher.grid.pageSize
            precondition(launcher.folderID == nil && launcher.grid.page == expectedPage)
            precondition(launcher.grid.selection == loose.offset)
        }
        launcher.clearSearch()
        print("v1.6 Search locate passed")

        // 4. Smart organize overlay preview + manual reassignment + apply + undo.
        launcher.homePage = 0
        launcher.showOrganizer()
        precondition(launcher.organizerOverlay != nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        launcher.layoutSubtreeIfNeeded()
        try save("OrganizePreview")
        if let overlay = launcher.organizerOverlay, let sample = launcher.catalog.values.first {
            overlay.reassign(appID: sample.id, to: "media")
            precondition(overlay.liveGroups["media"]?.contains(sample.id) == true)
            overlay.reassign(appID: sample.id, to: "office")
            precondition(overlay.liveGroups["office"]?.contains(sample.id) == true)
        }
        let beforeOrganize = launcher.store.tiles
        launcher.performSmartOrganize(selected: Set(["dev", "design", "office", "media", "social"]),
                                      keepExisting: false, autoBackup: true)
        precondition(launcher.organizerOverlay == nil)
        precondition(launcher.store.tiles != beforeOrganize)
        precondition(launcher.store.tiles.prefix(5).allSatisfy { $0.isFolder && ($0.cover?.hasPrefix("emoji:") ?? false) })
        launcher.layoutSubtreeIfNeeded()
        try save("OrganizedResult")
        precondition(launcher.handleKey(keyEvent(6, [.command], chars: "z")))
        precondition(launcher.store.tiles == beforeOrganize, "⌘Z after smart organize must restore exact layout")
        print("v1.6 Smart organize preview/apply/undo passed")

        // 5. Layout backup center overlay renders snapshots with covers.
        launcher.store.createSnapshot(reason: "手动保存 · 完美布局")
        launcher.showBackupCenter()
        precondition(launcher.backupOverlay != nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.12))
        launcher.layoutSubtreeIfNeeded()
        try save("BackupCenter")
        launcher.closeBackupCenter()
        precondition(launcher.backupOverlay == nil)
        launcher.store.reset()
        launcher.reload()
        print("Launcher UI tests passed")
    }
}
