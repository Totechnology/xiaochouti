import AppKit

extension LauncherView {
    func configureOrganizerButtons() {
        organizeButton.isBordered = false
        organizeButton.bezelStyle = .regularSquare
        organizeButton.image = symbol("sparkles", size: 13.5, weight: .medium)
        organizeButton.imagePosition = .imageLeading
        organizeButton.imageHugsTitle = true
        organizeButton.contentTintColor = .white
        organizeButton.toolTip = "一键智能整理（⌘G）"
        organizeButton.setAccessibilityLabel("智能整理")
        organizeButton.target = self
        organizeButton.action = #selector(handleOrganizeClick)
        styleOrganizerButtons()

        undoButton.perform = { [weak self] in self?.undoLayout(petFeedback: true) }
        redoButton.perform = { [weak self] in self?.redoLayout() }
        updateUndoButtons()
    }

    func buttonTitle(_ button: NSButton, _ text: String, size: CGFloat = 13, weight: NSFont.Weight = .medium) {
        button.attributedTitle = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor.white])
    }

    func styleOrganizerButtons() {
        GlassTheme.stylePill(organizeButton, radius: 11, theme: glassTheme)
        buttonTitle(organizeButton, " 智能整理")
    }

    func updateUndoButtons() {
        undoButton.isEnabled = store.canUndo
        undoButton.alphaValue = store.canUndo ? 1 : 0.38
        redoButton.isEnabled = store.canRedo
        redoButton.alphaValue = store.canRedo ? 1 : 0.38
    }

    @objc private func handleOrganizeClick() {
        showOrganizer()
    }

    func undoLayout(petFeedback: Bool = false) {
        guard organizerOverlay == nil else { return }
        guard store.undo() else {
            if petFeedback {
                NSSound.beep()
                pet.notifyUndoFeedback(undone: false)
            }
            updateUndoButtons()
            return
        }
        reload()
        updateUndoButtons()
        if petFeedback {
            pet.notifyUndoFeedback(undone: true)
        } else {
            showToast("已撤销上一步操作 · ⇧⌘Z 重做", duration: 2.6)
        }
    }

    func redoLayout() {
        guard organizerOverlay == nil else { return }
        guard store.redo() else { NSSound.beep(); return }
        reload()
        updateUndoButtons()
        showToast("已重做 · ⌘Z 撤销", duration: 2.6)
    }

    // MARK: - Smart Organize UI

    func showOrganizer() {
        guard !catalog.isEmpty else { return }
        if batch.active { endBatch() }
        closeBackupCenter()
        closeOrganizer()
        coverPopover?.performClose(nil)
        toastTimer?.invalidate()
        toastLabel.isHidden = true
        if folderID != nil { closeFolder(animated: false) }
        window?.makeFirstResponder(self)
        search.field.stringValue = ""
        search.needsLayout = true
        reload()

        let orderedIDs = store.tiles.flatMap(\.appIDs)
        let visibleEntries = orderedIDs.compactMap { catalog[$0] }
        let infos: [(id: String, name: String, filename: String, categoryType: String?, isUtility: Bool)] = visibleEntries.map {
            ($0.id, $0.name, $0.url.lastPathComponent, $0.categoryType, $0.isUtility)
        }
        let groups = SmartOrganizer.buildBuckets(entries: infos, overrides: SmartOrganizer.loadOverrides())
        let overlay = SmartOrganizerOverlay(apps: catalog, icons: icons, theme: glassTheme,
                                            initialGroups: groups, keepExisting: true,
                                            autoBackup: store.autoSnapshotEnabled)
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        overlay.onDismiss = { [weak self] in self?.closeOrganizer() }
        overlay.onConfirm = { [weak self] selected, keepExisting, autoBackup in
            self?.performSmartOrganize(selected: selected, keepExisting: keepExisting, autoBackup: autoBackup)
        }
        addSubview(overlay)
        addSubview(pet, positioned: .above, relativeTo: overlay)
        addSubview(pet.bubble, positioned: .above, relativeTo: pet)
        overlay.layoutSubtreeIfNeeded()
        organizerOverlay = overlay
        window?.makeFirstResponder(self)
        Motion.show(overlay, scale: 0.97, duration: 0.22)
        pet.notifyOrganizePrompt(backup: store.autoSnapshotEnabled)
    }

    func closeOrganizer() {
        organizerOverlay?.removeFromSuperview()
        organizerOverlay = nil
    }

    func performSmartOrganize(selected: Set<String>, keepExisting: Bool, autoBackup: Bool) {
        guard let groups = organizerOverlay?.liveGroups else { return }
        let buckets: [OrganizeBucket] = SmartOrganizer.allCategories.map { cat in
            OrganizeBucket(id: cat.id, title: cat.title, emoji: cat.emoji, color: cat.color, appIDs: groups[cat.id] ?? [])
        }
        let result = store.applySmartOrganize(buckets: buckets, selected: selected,
                                              keepExistingFolders: keepExisting, snapshotBefore: autoBackup)
        closeOrganizer()
        homePage = 0
        if !query.isEmpty { clearSearch() } else { reload() }
        grid.go(to: 0)
        updateUndoButtons()
        pet.notifyOrganizeCelebration(folders: result.folders, apps: result.apps)
        let toast = result.apps > 0
            ? "已整理 \(result.apps) 个应用到 \(result.folders) 个分类夹 · ⌘Z 可撤销"
            : "所选分类的应用已收纳在文件夹中，或未足 2 个"
        showToast(toast, duration: 4.6)
    }

    // MARK: - Search Locate

    func locationDescription(forAppID appID: String) -> String {
        let size = max(1, grid.pageSize)
        if let i = store.tiles.firstIndex(where: { !$0.isFolder && $0.id == appID }) {
            return "第 \(i / size + 1) 页"
        }
        if let i = store.tiles.firstIndex(where: { $0.isFolder && $0.appIDs.contains(appID) }) {
            return "第 \(i / size + 1) 页 › \(store.tiles[i].name)"
        }
        return "已隐藏或未找到"
    }

    func updateSearchTooltips() {
        guard !query.isEmpty else { return }
        for button in grid.buttons {
            button.toolTip = locationDescription(forAppID: button.tile.id) + " · ↵ 打开 · ⌥↵ 定位"
        }
    }

    @discardableResult
    func locateSelectedSearchResult() -> Bool {
        let sel = grid.selection ?? grid.page * grid.pageSize
        guard grid.items.indices.contains(sel) else { NSSound.beep(); return false }
        let appID = grid.items[sel].id

        var targetPage = 0
        var targetFolder: Tile?
        var targetChild = 0
        if let loose = store.tiles.firstIndex(where: { !$0.isFolder && $0.id == appID }) {
            targetPage = loose / max(1, grid.pageSize)
        } else if let fIdx = store.tiles.firstIndex(where: { $0.isFolder && $0.appIDs.contains(appID) }) {
            targetPage = fIdx / max(1, grid.pageSize)
            targetFolder = store.tiles[fIdx]
            targetChild = store.tiles[fIdx].appIDs.firstIndex(of: appID) ?? 0
        } else {
            return false
        }

        homePage = targetPage
        search.field.stringValue = ""
        window?.makeFirstResponder(self)
        search.needsLayout = true
        reload()
        grid.go(to: targetPage)
        searchHintLabel.isHidden = true

        if let folder = targetFolder {
            if let current = store.tiles.first(where: { $0.id == folder.id }) {
                openFolder(current)
            }
            let childPage = targetChild / max(1, folderGrid.pageSize)
            reloadFolder(page: childPage)
            folderGrid.go(to: childPage)
            if let itemIndex = folderGrid.items.firstIndex(where: { $0.id == appID }) {
                folderGrid.selection = itemIndex
            }
            folderGrid.buttons.first(where: { $0.tile.id == appID })?.pulseSpotlight()
            showToast("已定位：第 \(targetPage + 1) 页 › \(folder.name)", duration: 3.6)
        } else {
            if let idx = store.tiles.firstIndex(where: { !$0.isFolder && $0.id == appID }) {
                grid.selection = idx
            }
            grid.buttons.first(where: { $0.tile.id == appID })?.pulseSpotlight()
            showToast("已定位：第 \(targetPage + 1) 页", duration: 3.0)
        }
        return true
    }

    // MARK: - New App Hint

    func detectNewApps(entries: [AppEntry]) {
        let key = "catalog.seenAppIDs"
        let defaults = UserDefaults.standard
        let currentIDs = Set(entries.map(\.id))
        let previous = defaults.stringArray(forKey: key)
        defaults.set(currentIDs.sorted(), forKey: key)
        guard let previous, !previous.isEmpty else { return }
        let fresh = currentIDs.subtracting(Set(previous))
        guard !fresh.isEmpty, fresh.count <= 20 else { return }
        let ordered = store.tiles.flatMap(\.appIDs).filter { fresh.contains($0) }
        let nameMap = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0.name) })
        let names = ordered.prefix(4).compactMap { nameMap[$0] }
        let count = fresh.count
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) { [weak self] in
            guard let self, self.window?.isVisible == true, self.organizerOverlay == nil else { return }
            self.pet.notifyNewApps(names: names, count: count)
        }
    }
}
