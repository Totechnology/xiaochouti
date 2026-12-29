import AppKit

private final class MenuAction: NSMenuItem {
    var perform: (() -> Void)?
    @objc func fire() { perform?() }
}

extension NSMenu {
    @discardableResult
    func button(_ title: String, key: String = "", checked: Bool = false, _ action: @escaping () -> Void) -> NSMenuItem {
        let item = MenuAction(title: title, action: #selector(MenuAction.fire), keyEquivalent: key)
        item.target = item
        item.perform = action
        item.state = checked ? .on : .off
        addItem(item)
        return item
    }

    func section(_ title: String) -> NSMenu {
        let item = addItem(withTitle: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        item.submenu = submenu
        return submenu
    }
}

extension LauncherView {
    func showPreferences() {
        if batch.active { endBatch() }
        if folderID != nil { closeFolder() }
        makePreferences().popUp(positioning: nil, at: CGPoint(x: preferences.frame.maxX - 202, y: preferences.frame.maxY + 5), in: self)
    }
    func makePreferences() -> NSMenu {
        let menu = NSMenu()
        let smart = menu.button("✨  智能整理…", key: "g") { [weak self] in self?.showOrganizer() }
        smart.image = symbol("sparkles", size: 14)
        menu.button("布局与备份…") { [weak self] in self?.showBackupCenter() }.image = symbol("clock.arrow.circlepath", size: 14)
        menu.button("导出当前布局…") { [weak self] in self?.exportLayout() }.image = symbol("square.and.arrow.up", size: 14)
        menu.button("导入布局…") { [weak self] in self?.importLayout() }.image = symbol("square.and.arrow.down", size: 14)
        let undoItem = menu.button("撤销上一步", key: "z") { [weak self] in self?.undoLayout(petFeedback: true) }
        undoItem.isEnabled = store.canUndo
        let redoItem = menu.button("重做", key: "Z") { [weak self] in self?.redoLayout() }
        redoItem.isEnabled = store.canRedo
        menu.addItem(.separator())
        let layout = menu.section("图标布局")
        for choice in Density.allCases {
            layout.button(choice.title, checked: choice == density) { [weak self] in
                guard let self else { return }
                self.homePage = self.homePage * self.grid.pageSize / (choice.rawValue * choice.rows)
                self.density = choice
                UserDefaults.standard.set(choice.rawValue, forKey: "columns")
                self.reload(searchPage: 0)
            }
        }
        let background = menu.section("背景")
        for (title,gradient) in [("模糊桌面墙纸",false), ("蓝紫渐变",true)] {
            background.button(title, checked: useWallpaper != gradient) { [weak self] in
                guard let self, let screen = self.window?.screen else { return }
                UserDefaults.standard.set(gradient, forKey: "useGradient")
                self.backdrop.update(for: screen, useWallpaper: !gradient)
            }
        }
        let glassColors = menu.section("毛玻璃配色")
        for preset in GlassTheme.presets {
            glassColors.button(preset.title, checked: glassTheme.id == preset.id) { [weak self] in
                self?.applyGlassTheme(preset.id)
            }
        }
        glassColors.addItem(.separator())
        glassColors.button("自定义颜色…", checked: glassTheme.id.hasPrefix("hex:")) { [weak self] in
            self?.pickCustomColor(forFolder: false)
        }
        menu.button("显示小宠物", checked: showPet) { [weak self] in
            guard let self else { return }
            self.setPetVisible(!self.showPet)
        }
        if let shortcut {
            let keys = menu.section("全局快捷键  " + (shortcut.unavailable ? "（已被占用）" : shortcut.current.label))
            for option in GlobalShortcut.Choice.allCases {
                keys.button(option.label, checked: shortcut.current == option) {
                    if !shortcut.choose(option) {
                        let alert = NSAlert()
                        alert.window.level = .modalPanel
                        alert.messageText = "无法使用这个快捷键"
                        alert.informativeText = "快捷键可能已被系统或其他应用占用，请尝试其他组合。"
                        alert.addButton(withTitle: "好")
                        alert.runModal()
                    }
                }
            }
        }
        menu.addItem(.separator())
        if !store.hiddenIDs.isEmpty {
            let submenu = menu.section("恢复已隐藏的应用（\(store.hiddenIDs.count)）")
            submenu.button("全部恢复") { [weak self] in self?.store.restoreAll(); self?.reload() }
            submenu.addItem(.separator())
            for app in store.hiddenIDs.compactMap({ catalog[$0] }) {
                submenu.button(app.name) { [weak self] in self?.store.restore(app.id); self?.reload() }
            }
        }
        menu.button("重新扫描应用", key: "r") { [weak self] in self?.refresh(force: true) }
        menu.button("还原默认布局…") { [weak self] in
            let alert = NSAlert()
            alert.window.level = .modalPanel
            alert.messageText = "还原默认布局？"
            alert.informativeText = "这会重置图标顺序和文件夹，并显示所有已隐藏的应用。所有应用和文件都会保留。"
            alert.addButton(withTitle: "还原布局")
            alert.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
            if alert.runModal() == .alertFirstButtonReturn {
                self?.store.reset()
                self?.homePage = 0
                self?.clearSearch()
            }
        }
        menu.addItem(.separator())
        menu.button("退出小抽屉", key: "q") { NSApp.terminate(nil) }
        return menu
    }

    func reveal(_ app: AppEntry) {
        onDismiss?()
        NSWorkspace.shared.activateFileViewerSelecting([app.url])
    }

    func contextMenu(_ tile: Tile, event: NSEvent) {
        let menu = NSMenu()
        menu.button("打开") { [weak self] in self?.open(tile) }
        if tile.isFolder {
            menu.button("重新命名") { [weak self] in self?.openFolder(tile, edit: true) }
            menu.button("个性封面…") { [weak self] in
                guard let self else { return }
                if self.folderID == tile.id {
                    self.showCoverPicker(for: tile.id, relativeTo: self.folderCoverButton.bounds, of: self.folderCoverButton)
                } else if let button = self.grid.buttons.first(where: { $0.tile.id == tile.id }) {
                    self.showCoverPicker(for: tile.id, relativeTo: button.iconFrame, of: button)
                } else {
                    let local = self.convert(event.locationInWindow, from: nil)
                    self.showCoverPicker(for: tile.id, relativeTo: NSRect(x: local.x - 20, y: local.y - 20, width: 40, height: 40), of: self)
                }
            }.image = symbol("square.grid.3x3", size: 14)
            let colors = menu.section("毛玻璃背景色")
            colors.button("跟随全局", checked: tile.color == nil) { [weak self] in
                self?.store.setColor(tile.id, to: nil)
                self?.reload()
            }
            colors.addItem(.separator())
            for preset in GlassTheme.presets {
                colors.button(preset.title, checked: tile.color == preset.id) { [weak self] in
                    self?.store.setColor(tile.id, to: preset.id)
                    self?.reload()
                }
            }
            colors.addItem(.separator())
            colors.button("自定义颜色…", checked: tile.color?.hasPrefix("hex:") == true) { [weak self] in
                guard let self else { return }
                self.openFolder(tile)
                self.pickCustomColor(forFolder: true)
            }
            menu.button("解散文件夹") { [weak self] in
                guard let self else { return }
                self.store.dissolve(tile.id)
                self.reload()
                self.showToast("已解散文件夹 · ⌘Z 可撤销", duration: 2.6)
            }
        } else if let app = catalog[tile.id] {
            menu.button("在访达中显示") { [weak self] in self?.reveal(app) }
            menu.addItem(.separator())
            let parent = store.tiles.first { $0.isFolder && $0.appIDs.contains(tile.id) }
            if parent != nil {
                menu.button("移出文件夹") { [weak self] in self?.moveOut(tile.id) }
            }
            let folders = store.tiles.filter { $0.isFolder && $0.id != parent?.id }
            if !folders.isEmpty {
                let dest = menu.section("移到文件夹")
                for candidate in folders {
                    dest.button(candidate.name) { [weak self] in
                        self?.store.group(tile.id, onto: candidate.id)
                        self?.reload()
                    }
                }
            }
            menu.button("从小抽屉隐藏") { [weak self] in
                self?.store.hide(tile.id)
                self?.reload()
            }
        }
        if let activeFolderID = folderID, let activeFolder = folder, activeFolder.appIDs.count > 1 {
            let orderMenu = menu.section("文件夹内排序")
            orderMenu.button("移到最前") { [weak self] in
                self?.store.reorder(tile.id, in: activeFolderID, to: 0)
                self?.reload()
                self?.reloadFolder(page: 0)
            }
            orderMenu.button("移到最后") { [weak self] in
                self?.store.reorder(tile.id, in: activeFolderID, to: activeFolder.appIDs.count - 1)
                self?.reload()
                self?.reloadFolder(page: self?.folderGrid.pageCount ?? 0)
            }
            if folderGrid.pageCount > 1 {
                orderMenu.addItem(.separator())
                for page in 0..<folderGrid.pageCount {
                    orderMenu.button("第 \(page + 1) 页", checked: page == folderGrid.page) { [weak self] in
                        guard let self, self.folderGrid.page != page else { return }
                        self.store.reorder(tile.id, in: activeFolderID, to: self.folderGrid.pageSize * page)
                        self.reload()
                        self.reloadFolder(page: page)
                    }
                }
            }
        }
        if folderID == nil && query.isEmpty && grid.pageCount > 1 {
            let pages = menu.section("移到页面")
            for page in 0..<grid.pageCount {
                pages.button("第 \(page + 1) 页", checked: page == grid.page) { [weak self] in
                    guard let self, self.grid.page != page else { return }
                    self.store.move(tile.id, to: self.grid.pageSize * page)
                    self.homePage = page
                    self.reload()
                }
            }
        }
        if store.canUndo || store.canRedo {
            menu.addItem(.separator())
            let u = menu.button("撤销", key: "z") { [weak self] in self?.undoLayout(petFeedback: true) }
            u.isEnabled = store.canUndo
            let r = menu.button("重做", key: "Z") { [weak self] in self?.redoLayout() }
            r.isEnabled = store.canRedo
        }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}
