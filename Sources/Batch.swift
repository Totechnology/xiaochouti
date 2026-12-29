import AppKit

final class BatchControls {
    var active = false
    var ids: Set<String> = []
    var anchor: Int?
    let entry = ActionButton("checklist", title: "批量移动  ⌘B", size: 15)
    let pick = ActionButton("checkmark.circle", title: "全选本页  ⌘A", size: 14)
    let cancel = ActionButton("xmark", title: "取消批量移动  Esc", size: 11)
    let move = ActionButton("chevron.down", title: "移到页面或文件夹", size: 11)
    let count = styledLabel("", size: 15, weight: .medium)
    var toolbar: [NSView] { [pick, cancel, move, count] }
    private var theme: GlassTheme = .current
    private var hasSelection = false

    private func title(_ button: NSButton, _ text: String) {
        button.attributedTitle = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
    }
    func install(in launcher: LauncherView) {
        for button in [entry,pick,cancel,move] {
            button.imagePosition = button === move ? .imageTrailing : .imageLeading
            button.imageHugsTitle = true
            button.contentTintColor = .white
            GlassTheme.stylePill(button, radius: 11, theme: theme)
        }
        title(entry, " 批量移动")
        title(pick, " 全选本页")
        title(cancel, " 取消")
        title(move, "移到  ")
        launcher.addSubview(entry)
        toolbar.forEach { $0.isHidden = true; launcher.addSubview($0) }
        entry.perform = { [weak launcher] in launcher?.toggleBatch() }
        cancel.perform = { [weak launcher] in launcher?.endBatch() }
        pick.perform = { [weak launcher] in launcher?.pickPage() }
        move.perform = { [weak launcher] in launcher?.presentBatchMenu() }
    }
    func layout(in bounds: CGRect, y: CGFloat, margin: CGFloat) {
        entry.frame = CGRect(x: margin, y: y, width: 104, height: 30)
        cancel.frame = CGRect(x: margin, y: y, width: 72, height: 30)
        pick.frame = CGRect(x: cancel.frame.maxX + 10, y: y, width: 105, height: 30)
        count.frame = CGRect(x: bounds.midX - 110, y: y + 5, width: 220, height: 22)
        move.frame = CGRect(x: bounds.width - margin - 98, y: y, width: 98, height: 30)
    }

    func apply(theme: GlassTheme) {
        self.theme = theme
        for button in [entry, pick, cancel] {
            GlassTheme.stylePill(button, radius: 11, theme: theme)
        }
        GlassTheme.stylePill(move, radius: 11, theme: theme, emphasize: hasSelection)
    }

    func update(allPicked: Bool) {
        hasSelection = !ids.isEmpty
        count.stringValue = ids.isEmpty ? "选择要移动的图标" : "已选择 \(ids.count) 项"
        let label = allPicked ? "取消本页" : "全选本页"
        title(pick, " " + label)
        pick.setAccessibilityLabel(label)
        pick.image = symbol(allPicked ? "minus.circle" : "checkmark.circle", size: 14)
        move.isEnabled = hasSelection
        move.alphaValue = hasSelection ? 1 : 0.56
        GlassTheme.stylePill(move, radius: 11, theme: theme, emphasize: hasSelection)
    }
}

extension LauncherView {
    private var currentPageIDs: Set<String> { Set(activeGrid.buttons.map { $0.tile.id }) }
    var batchIncludesFolder: Bool {
        store.tiles.contains { $0.isFolder && batch.ids.contains($0.id) }
    }

    func toggleBatch() {
        if batch.active { endBatch(); return }
        cancelDrag()
        mousePaging.cancel()
        swipe.cancel()
        window?.makeFirstResponder(self)
        if !search.field.stringValue.isEmpty { clearSearch() }
        batch.active = true
        folderTitle.isEditable = false
        batch.entry.isHidden = true
        organizeButton.isHidden = true
        undoButton.isHidden = true
        redoButton.isHidden = true
        batch.toolbar.forEach { $0.isHidden = false }
        search.isHidden = true
        preferences.isHidden = true
        closeButton.isHidden = true
        activeGrid.selection = nil
        updateBatch()
        batch.toolbar.forEach { Motion.show($0, scale: 0.96, delta: CGPoint(x: 0, y: -5), duration: 0.2) }
    }

    func endBatch() {
        guard batch.active else { return }
        cancelDrag()
        batch.active = false
        batch.ids.removeAll()
        batch.anchor = nil
        batch.entry.isHidden = false
        organizeButton.isHidden = false
        undoButton.isHidden = false
        redoButton.isHidden = false
        folderTitle.isEditable = true
        batch.toolbar.forEach { $0.isHidden = true }
        search.isHidden = false
        preferences.isHidden = false
        closeButton.isHidden = false
        grid.batchSelection = nil
        folderGrid.batchSelection = nil
        activeGrid.selection = nil
    }

    func updateBatch() {
        guard batch.active else { return }
        activeGrid.batchSelection = batch.ids
        let visible = currentPageIDs
        batch.update(allPicked: !visible.isEmpty && visible.isSubset(of: batch.ids))
    }

    func togglePick(_ tile: Tile, extend: Bool = false) {
        guard let i = activeGrid.items.firstIndex(where: { $0.id == tile.id }) else { return }
        if extend, let anchor = batch.anchor, activeGrid.items.indices.contains(anchor) {
            batch.ids.formUnion(activeGrid.items[min(anchor,i)...max(anchor,i)].map(\.id))
        } else {
            if !batch.ids.insert(tile.id).inserted { batch.ids.remove(tile.id) }
            batch.anchor = i
        }
        updateBatch()
    }

    func pickPage() {
        let ids = currentPageIDs
        if ids.isSubset(of: batch.ids) { batch.ids.subtract(ids) }
        else { batch.ids.formUnion(ids) }
        batch.anchor = nil
        updateBatch()
    }

    func presentBatchMenu() {
        guard batch.active, !batch.ids.isEmpty else { return }
        let menu = NSMenu()
        if !batchIncludesFolder {
            if batch.ids.count > 1 {
                menu.button("新建文件夹") { [weak self] in self?.batchGroup(into: nil) }
                    .image = symbol("folder.badge.plus", size: 14)
            }
            let folders = store.tiles.filter { $0.isFolder && $0.id != folderID }
            if !folders.isEmpty {
                let dest = menu.section("已有文件夹")
                dest.supermenu?.items.last?.image = symbol("folder", size: 14)
                for folder in folders {
                    dest.button(folder.name + "（\(folder.appIDs.count)）") { [weak self] in
                        self?.batchGroup(into: folder.id)
                    }
                }
            }
        }
        if folderID != nil {
            menu.button("移出文件夹") { [weak self] in self?.batchExtract() }
                .image = symbol("arrow.up.forward.square", size: 14)
        }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        for page in 0..<grid.pageCount {
            let suffix = page == grid.page ? "（当前页）" : ""
            menu.button("第 \(page + 1) 页" + suffix) { [weak self] in
                guard let self else { return }
                self.moveBatchToHome(at: page * self.grid.pageSize)
            }
        }
        menu.addItem(.separator())
        menu.button("移到最后") { [weak self] in self?.moveBatchToHome(at: .max) }
        menu.popUp(positioning: nil, at: CGPoint(x: batch.move.frame.maxX - max(158,menu.size.width),
                                                  y: batch.move.frame.maxY + 6), in: self)
    }

    func batchGroup(into target: String?, including extra: String? = nil) {
        var ids = batch.ids
        if let extra { ids.insert(extra) }
        guard let id = store.groupBatch(ids, into: target),
              let index = store.tiles.firstIndex(where: { $0.id == id }) else { NSSound.beep(); return }
        endBatch()
        closeFolder(animated: false)
        homePage = index / grid.pageSize
        reload()
        if target == nil { openFolder(store.tiles[index], edit: true) }
        else { emphasizeMoved([id]) }
    }

    func batchExtract() {
        guard let index = store.tiles.firstIndex(where: { $0.id == folderID }) else { return }
        let all = Set(store.tiles[index].appIDs).isSubset(of: batch.ids)
        moveBatchToHome(at: index + (all ? 0 : 1))
    }

    func moveBatchToHome(at index: Int) {
        let ids = batch.ids
        guard let destination = store.moveBatch(ids, to: index) else { NSSound.beep(); return }
        endBatch()
        closeFolder()
        homePage = destination / grid.pageSize
        reload()
        emphasizeMoved(ids)
    }

    func reorderBatchInFolder(at index: Int) {
        let ids = batch.ids
        guard let folderID, let start = store.reorderBatch(ids, in: folderID, to: index) else { return }
        endBatch()
        reload()
        reloadFolder(page: start / folderGrid.pageSize)
        emphasizeMoved(ids)
    }

    private func emphasizeMoved(_ ids: Set<String>) {
        for button in activeGrid.buttons where ids.contains(button.tile.id) {
            Motion.show(button, scale: 0.76, duration: 0.28)
        }
    }
}
