import AppKit

enum Density: Int, CaseIterable {
    case large = 6, classic, compact
    var rows: Int { rawValue - 2 }
    var title: String { "\(rawValue) 列 × \(rows) 行" + (self == .classic ? "（经典）" : "") }
}

private final class ColorPickerBridge: NSObject {
    var onChange: ((NSColor) -> Void)?
    @objc func picked(_ sender: NSColorPanel) { onChange?(sender.color) }
}

final class LauncherView: FlippedView, NSTextFieldDelegate {
    let backdrop = Backdrop()
    let search = SearchBar()
    let preferences = ActionButton("gearshape", title: "启动台设置  ⌘,", size: 17)
    let closeButton = ActionButton("xmark.circle", title: "收起小抽屉  Esc", size: 18)
    let batch = BatchControls()
    let organizeButton = NSButton()
    let undoButton = ActionButton("arrow.uturn.backward", title: "撤销  ⌘Z", size: 15)
    let redoButton = ActionButton("arrow.uturn.forward", title: "重做  ⇧⌘Z", size: 15)
    var organizerOverlay: SmartOrganizerOverlay?
    var backupOverlay: LayoutBackupOverlay?
    var coverPopover: NSPopover?
    let toastLabel = styledLabel("", size: 13, weight: .medium)
    let searchHintLabel = styledLabel("↵ 打开    ⌥↵ 定位原位置    ⌘↵ 在访达中显示", size: 11, weight: .medium)
    var toastTimer: Timer?
    let mousePaging = MousePaging()
    let pet = DrawerPetView()
    var folderAnimationID = 0
    var awaitingFirstPage = false
    let icons = IconSource()
    let grid: Grid
    let dots = PageDots()
    private let message = styledLabel("", size: 21, weight: .medium)

    let shade = FolderSurface()
    let panel = GlassFolderPanel()
    let folderTitle = plainField(size: 26)
    let folderColorBar = FolderColorBar()
    let folderCoverButton = NSButton()
    let folderGrid: Grid
    let folderDots = PageDots()
    let dragHint = styledLabel("", size: 14, weight: .medium)
    let swipe = SwipeTracker()
    private let colorBridge = ColorPickerBridge()

    let store = LayoutStore()
    var catalog: [String:AppEntry] = [:]
    var folderID: String?
    var activeGrid: Grid { folderID == nil ? grid : folderGrid }
    var folder: Tile? { store.tiles.first { $0.id == folderID } }
    var query: String {
        (search.field.currentEditor()?.string ?? search.field.stringValue).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var renderedQuery = ""
    var homePage = 0
    var density = Density(rawValue: UserDefaults.standard.integer(forKey: "columns")) ?? .classic
    var glassTheme: GlassTheme = .current
    var showPet: Bool { !UserDefaults.standard.bool(forKey: "hidePet") }
    var useWallpaper: Bool { !UserDefaults.standard.bool(forKey: "useGradient") }
    private var loading = false
    private var lastScan: Date?
    private var lastPreparedDay: Date?
    private var backingScale: CGFloat = 0
    private var topMargin: CGFloat = 0
    private var bottomMargin: CGFloat = 0
    private var metrics: CGSize = .zero
    var drag: DragSession?
    private var magnification: CGFloat = 0
    var onDismiss: (() -> Void)?
    var onLaunch: ((AppEntry) -> Void)?
    var shortcut: GlobalShortcut?

    override var acceptsFirstResponder: Bool { true }
    override init(frame: CGRect) {
        grid = Grid(icons: icons)
        folderGrid = Grid(icons: icons)
        super.init(frame: frame)
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)
        [backdrop, grid, dots, message, pet, pet.bubble, search, preferences, closeButton, shade, panel, dragHint,
         organizeButton, undoButton, redoButton, toastLabel, searchHintLabel].forEach(addSubview)
        configureOrganizerButtons()
        toastLabel.isHidden = true
        toastLabel.drawsBackground = false
        searchHintLabel.isHidden = true
        searchHintLabel.textColor = .white.withAlphaComponent(0.86)
        searchHintLabel.layer?.shadowOpacity = 0.8
        batch.install(in: self)
        pet.isHidden = !showPet
        pet.onHideRequested = { [weak self] in self?.setPetVisible(false) }
        closeButton.perform = { [weak self] in self?.onDismiss?() }
        search.field.delegate = self
        search.clear.perform = { [weak self] in self?.clearSearch() }
        preferences.perform = { [weak self] in self?.showPreferences() }
        [grid, folderGrid].forEach { grid in
            grid.onPress = { [weak self] in self?.beginPress($0, event: $1) }
            grid.onMenu = { [weak self] tile, event in
                guard let self else { return }
                if self.batch.active { self.presentBatchMenu() }
                else { self.contextMenu(tile, event: event) }
            }
            grid.onOpen = { [weak self] in self?.open($0) }
        }
        grid.onPage = { [weak self] page,count in
            guard let self else { return }
            if self.query.isEmpty { self.homePage = page }
            else if !self.grid.items.isEmpty { self.grid.selection = page * self.grid.pageSize }
            self.dots.page = page
            self.dots.count = count
            self.dots.isHidden = count < 2
            if self.batch.active { self.updateBatch() }
            if !self.query.isEmpty { self.updateSearchTooltips() }
        }
        folderGrid.onPage = { [weak self] page,count in
            self?.folderDots.page = page
            self?.folderDots.count = count
            self?.folderDots.isHidden = count < 2
            if self?.batch.active == true { self?.updateBatch() }
        }
        dots.choose = { [weak self] in self?.grid.go(to: $0) }
        folderDots.choose = { [weak self] in self?.folderGrid.go(to: $0) }
        shade.wantsLayer = true
        shade.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.32).cgColor
        [folderTitle, folderColorBar, folderCoverButton, folderGrid, folderDots].forEach(panel.addSubview)
        folderCoverButton.isBordered = false
        folderCoverButton.bezelStyle = .regularSquare
        folderCoverButton.image = symbol("square.grid.3x3", size: 11, weight: .medium)
        folderCoverButton.imagePosition = .imageLeading
        folderCoverButton.imageHugsTitle = true
        folderCoverButton.contentTintColor = .white
        folderCoverButton.attributedTitle = NSAttributedString(string: " 封面", attributes: [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: NSColor.white])
        GlassTheme.stylePill(folderCoverButton, radius: 9, theme: glassTheme)
        folderCoverButton.toolTip = "设置文件夹封面：Emoji、系统符号或应用缩略图"
        folderCoverButton.setAccessibilityLabel("设置文件夹封面")
        folderCoverButton.target = self
        folderCoverButton.action = #selector(pickFolderCoverClicked)
        folderColorBar.onSelect = { [weak self] color in self?.setFolderColor(color) }
        folderColorBar.onCustom = { [weak self] in self?.pickCustomColor(forFolder: true) }
        folderTitle.alignment = .center
        folderTitle.delegate = self
        folderTitle.setAccessibilityLabel("文件夹名称")
        folderTitle.toolTip = "点按名称即可编辑，按回车保存"
        shade.isHidden = true
        panel.isHidden = true
        dragHint.isHidden = true
        message.isHidden = true
        applyGlassTheme(glassTheme.id, persist: false)
        NotificationCenter.default.addObserver(self, selector: #selector(selectionChanged(_:)),
                                               name: NSTextView.didChangeSelectionNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    func prepare(on screen: NSScreen) {
        let top = max(screen.safeAreaInsets.top, screen.frame.maxY - screen.visibleFrame.maxY)
        let bottom = max(0, screen.visibleFrame.minY - screen.frame.minY)
        let today = Calendar.current.startOfDay(for: Date())
        backdrop.update(for: screen, useWallpaper: useWallpaper, theme: glassTheme)
        // Keep the warmed pages between invocations. Day changes refresh Calendar.
        if top != topMargin || bottom != bottomMargin || backingScale != screen.backingScaleFactor ||
           metrics != bounds.size || lastPreparedDay != today {
            topMargin = top
            bottomMargin = bottom
            backingScale = screen.backingScaleFactor
            lastPreparedDay = today
            metrics = .zero
            needsLayout = true
            layoutSubtreeIfNeeded()
        }
        refresh()
    }

    func recordDrawerOpen() {
        pet.onDrawerOpened(showGreeting: showPet)
    }

    func applyGlassTheme(_ raw: String?, persist: Bool = true) {
        let theme = GlassTheme.resolve(raw)
        glassTheme = theme
        if persist { UserDefaults.standard.set(theme.id, forKey: GlassTheme.defaultsKey) }
        backdrop.setTheme(theme)
        search.apply(theme: theme)
        batch.apply(theme: theme)
        grid.refreshTheme(theme)
        folderGrid.globalTheme = theme
        pet.apply(theme: theme)
        if let currentFolder = folder {
            panel.apply(theme: GlassTheme.resolve(currentFolder.color ?? theme.id))
        } else {
            panel.apply(theme: theme)
        }
        styleOrganizerButtons()
        GlassTheme.stylePill(toastLabel, radius: 13, theme: theme)
    }

    func setFolderColor(_ color: String?) {
        guard let folderID else { return }
        store.setColor(folderID, to: color)
        folderColorBar.selectedID = color
        panel.apply(theme: GlassTheme.resolve(color ?? glassTheme.id))
        grid.updateFolderColor(folderID, to: color)
    }

    func pickCustomColor(forFolder: Bool) {
        let colorPanel = NSColorPanel.shared
        colorPanel.level = .modalPanel
        colorPanel.showsAlpha = false
        colorPanel.isContinuous = true
        let active = forFolder ? GlassTheme.resolve(folder?.color ?? glassTheme.id) : glassTheme
        colorPanel.color = active.swatch
        colorBridge.onChange = { [weak self] color in
            guard let self else { return }
            let id = "hex:" + GlassTheme.hexString(color)
            if forFolder {
                self.setFolderColor(id)
            } else {
                self.applyGlassTheme(id)
            }
        }
        colorPanel.setTarget(colorBridge)
        colorPanel.setAction(#selector(ColorPickerBridge.picked(_:)))
        colorPanel.orderFront(nil)
    }

    func setPetVisible(_ visible: Bool) {
        UserDefaults.standard.set(!visible, forKey: "hidePet")
        pet.isHidden = !visible
        if visible {
            pet.startAmbient()
            pet.onDrawerOpened(showGreeting: true)
        } else {
            pet.stopAmbient()
        }
    }

    func refresh(force: Bool = false) {
        if loading { return }
        if !force, let lastScan, Date().timeIntervalSince(lastScan) < 8 { return }
        loading = true
        if catalog.isEmpty { updateStatus() }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let entries = AppCatalog.scan()
            DispatchQueue.main.async {
                guard let self else { return }
                self.loading = false
                self.lastScan = Date()
                guard !entries.isEmpty, self.drag == nil else { self.updateStatus(); return }
                let changed = entries.count != self.catalog.count || entries.contains {
                    self.catalog[$0.id]?.name != $0.name || self.catalog[$0.id]?.url != $0.url
                }
                guard changed || force else { return }
                if force { self.icons.clear() }
                self.catalog = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
                self.store.sync(ids: entries.map(\.id), utilities: entries.filter(\.isUtility).map(\.id))
                self.detectNewApps(entries: entries)
                self.reload()
                if self.awaitingFirstPage {
                    self.awaitingFirstPage = false
                    self.presentGrid()
                }
            }
        }
    }

    override func layout() {
        super.layout()
        guard bounds.size != metrics, bounds.width > 0 else { return }
        metrics = bounds.size
        let w = bounds.width, h = bounds.height
        backdrop.frame = bounds
        let searchY = max(topMargin + 10, round(h * 0.045))
        search.frame = NSRect(x: bounds.midX - 122, y: searchY, width: 244, height: 30)
        let margin = max(28,round(w * 0.047))
        closeButton.frame = NSRect(x: w - margin - 32, y: searchY - 1, width: 32, height: 32)
        preferences.frame = closeButton.frame.offsetBy(dx: -38, dy: 0)
        batch.layout(in: bounds, y: searchY, margin: margin)
        organizeButton.frame = NSRect(x: batch.entry.frame.maxX + 10, y: searchY, width: 112, height: 30)
        undoButton.frame = NSRect(x: organizeButton.frame.maxX + 8, y: searchY + 1, width: 28, height: 28)
        redoButton.frame = NSRect(x: undoButton.frame.maxX + 4, y: searchY + 1, width: 28, height: 28)
        searchHintLabel.frame = NSRect(x: bounds.midX - 180, y: search.frame.minY - 24, width: 360, height: 18)
        toastLabel.frame = NSRect(x: bounds.midX - 220, y: dotYFor(h: h, bottom: bottomMargin) + 26, width: 440, height: 28)
        let dotY = round(h - max(bottomMargin + 28, h * 0.081))
        dots.frame = NSRect(x: (w * 0.25).rounded(), y: dotY - 16, width: (w * 0.50).rounded(), height: 32)
        let start = search.frame.maxY + max(9,round(h * 0.022))
        grid.frame = NSRect(x: 0, y: start, width: w, height: max(1, dotY - start - max(15, round(h * 0.025))))
        message.frame = NSRect(x: 15, y: h * 0.42, width: w - 30, height: 40)
        shade.frame = bounds
        let panelWidth = min(w * 0.86, h * 1.15, 1440).rounded()
        let panelHeight = min(h * 0.71, panelWidth * 0.62 + 76, 870).rounded()
        panel.frame = .init(x: round((w - panelWidth)/2), y: round((h - panelHeight + topMargin - bottomMargin)/2),
                            width: panelWidth, height: panelHeight)
        let barWidth: CGFloat = 170
        let barRight = panelWidth - 24
        let titleWidth = max(180, min(panelWidth * 0.56, panelWidth - (barWidth + 32) * 2))
        folderTitle.frame = .init(x: round((panelWidth - titleWidth) / 2), y: 23, width: round(titleWidth), height: 37)
        GlassTheme.stylePill(folderCoverButton, radius: 9, theme: glassTheme)
        folderColorBar.frame = .init(x: barRight - barWidth, y: 30, width: barWidth, height: 22)
        folderCoverButton.frame = NSRect(x: 22, y: 28, width: 68, height: 26)
        folderGrid.frame = .init(x: 0, y: 69, width: panelWidth, height: panelHeight - 119)
        folderDots.frame = .init(x: panelWidth * 0.25, y: panelHeight - 47, width: panelWidth * 0.5, height: 32)
        dragHint.frame = .init(x: 12, y: searchY + 5, width: w - 24, height: 24)
        reload()
        layoutPet(w: w, h: h, topLimit: closeButton.frame.maxY + 20)
    }

    private func dotYFor(h: CGFloat, bottom: CGFloat) -> CGFloat {
        round(h - max(bottom + 28, h * 0.081))
    }

    private func layoutPet(w: CGFloat, h: CGFloat, topLimit: CGFloat) {
        let strip = max(62, grid.rightMargin)
        let petW = min(92, max(60, strip - 8)).rounded()
        let petH = (petW * 1.24).rounded()
        let centerRight = w - strip / 2
        let petX = min(w - petW - 4, max(w - strip + 2, (centerRight - petW / 2).rounded()))
        let targetY = (h - max(bottomMargin + 22, h * 0.055) - petH).rounded()
        let petY = max(topLimit, targetY)
        pet.frame = CGRect(x: petX, y: petY, width: petW, height: petH)
        pet.positionBubble(in: bounds, rightMargin: strip)
    }

    func reload(searchPage: Int? = nil) {
        guard grid.bounds.height > 0 else { return }
        swipe.cancel()
        mousePaging.cancel()
        renderedQuery = query
        let isSearching = !renderedQuery.isEmpty
        let items: [Tile]
        if isSearching {
            let entries = store.tiles.flatMap(\.appIDs).compactMap { catalog[$0] }
            items = AppCatalog.search(renderedQuery, in: entries).map { Tile(appID: $0.id) }
        } else {
            items = catalog.isEmpty ? [] : store.tiles
        }
        let page = isSearching ? (searchPage ?? grid.page) : homePage
        grid.populate(items: items, apps: catalog, columns: density.rawValue, rows: density.rows, page: page,
                      select: isSearching && !items.isEmpty ? min(items.count - 1, page * density.rawValue * density.rows) : nil)
        updateStatus()
        layoutPet(w: bounds.width, h: bounds.height, topLimit: closeButton.frame.maxY + 20)
        searchHintLabel.isHidden = !isSearching || folderID != nil
        if isSearching { updateSearchTooltips() }
        if folderID != nil { reloadFolder(page: folderGrid.page) }
        if batch.active {
            batch.ids.formIntersection(activeGrid.items.map(\.id))
            updateBatch()
        }
        updateUndoButtons()
    }

    private func updateStatus() {
        message.isHidden = !grid.items.isEmpty
        if !query.isEmpty { message.stringValue = "找不到应用" }
        else if loading { message.stringValue = "正在查找应用…" }
        else if !store.hiddenIDs.isEmpty { message.stringValue = "应用已全部隐藏，请在右上角设置中恢复" }
        else { message.stringValue = "未找到应用，按 ⌘R 重新扫描" }
    }

    func open(_ tile: Tile) {
        if batch.active { togglePick(tile); return }
        if tile.isFolder { openFolder(tile) }
        else if let app = catalog[tile.id] { onLaunch?(app) }
    }

    func openFolder(_ tile: Tile, edit: Bool = false) {
        mousePaging.cancel()
        swipe.cancel()
        pet.bubble.dismiss(animated: false)
        folderID = tile.id
        reloadFolder(page: 0)
        window?.makeFirstResponder(self)
        search.needsLayout = true
        animateFolder(open: true)
        if edit { folderTitle.selectText(nil) }
    }

    func reloadFolder(page: Int) {
        guard let folder else { closeFolder(); return }
        if folderTitle.currentEditor() == nil { folderTitle.stringValue = folder.name }
        folderColorBar.selectedID = folder.color
        panel.apply(theme: GlassTheme.resolve(folder.color ?? glassTheme.id))
        folderGrid.populate(items: folder.appIDs.map(Tile.init(appID:)), apps: catalog,
                            columns: 6, rows: 3, page: page, maxIcon: max(50, grid.iconSize))
    }

    func closeFolder(animated: Bool = true) {
        guard folderID != nil else { return }
        if batch.active { endBatch() }
        mousePaging.cancel()
        swipe.cancel()
        if folderTitle.currentEditor() != nil { window?.makeFirstResponder(self) }
        animateFolder(open: false, animated: animated)
        folderID = nil
    }

    func resetForDismissal() {
        closeOrganizer()
        closeBackupCenter()
        coverPopover?.performClose(nil)
        cancelDrag()
        swipe.cancel()
        mousePaging.cancel()
        if batch.active { endBatch() }
        closeFolder(animated: false)
        if !search.field.stringValue.isEmpty || search.field.currentEditor() != nil { clearSearch() }
        pet.stopAmbient()
        grid.resetMotion()
        folderGrid.resetMotion()
        grid.selection = nil
    }

    func clearSearch() {
        search.field.stringValue = ""
        window?.makeFirstResponder(self)
        search.needsLayout = true
        reload()
    }
    func focusSearch() {
        if batch.active { endBatch() }
        if folderID != nil { closeFolder() }
        window?.makeFirstResponder(search.field)
        search.field.selectText(nil)
        search.needsLayout = true
    }

    func controlTextDidBeginEditing(_ obj: Notification) { search.needsLayout = true }
    @objc private func selectionChanged(_ notification: Notification) {
        // Input methods can update marked text before sending controlTextDidChange.
        guard let sender = notification.object as? NSTextView, sender === search.field.currentEditor() else { return }
        DispatchQueue.main.async { [weak self] in self?.updateSearchIfNeeded() }
    }
    func updateSearchIfNeeded() {
        guard renderedQuery != query else { return }
        search.needsLayout = true
        reload(searchPage: 0)
    }
    func controlTextDidChange(_ obj: Notification) {
        if obj.object as? NSTextField === search.field {
            search.needsLayout = true
            updateSearchIfNeeded()
        }
    }
    func controlTextDidEndEditing(_ obj: Notification) {
        if obj.object as? NSTextField === folderTitle, let id = folderID {
            let name = String(folderTitle.stringValue.prefix(48))
            store.rename(id, to: name)
            folderTitle.stringValue = folder?.name ?? ""
            reload()
        }
        search.needsLayout = true
    }
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        if folderID == nil && !search.isHidden && search.frame.contains(point) {
            focusSearch()
            return
        }
        window?.makeFirstResponder(self)
        search.needsLayout = true
        swipe.cancel()
        mousePaging.begin(at: point, time: event.timestamp, grid: activeGrid)
    }
    func continuePaging(_ event: NSEvent) {
        mousePaging.update(to: convert(event.locationInWindow, from: nil), time: event.timestamp)
    }
    func endPaging(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let dragged = mousePaging.end(at: point, time: event.timestamp)
        guard !dragged, !batch.active else { return }
        if folderID != nil {
            if !panel.frame.contains(point) { closeFolder() }
        } else if event.clickCount == 2 { onDismiss?() }
        else { grid.selection = nil }
    }

    override func rightMouseDown(with event: NSEvent) {
        if batch.active { presentBatchMenu(); return }
        guard folderID == nil else { return }
        NSMenu.popUpContextMenu(makePreferences(), with: event, for: self)
    }
    override func scrollWheel(with event: NSEvent) {
        if drag == nil && !mousePaging.isTracking { swipe.scroll(event, grid: activeGrid) }
    }
    override func magnify(with event: NSEvent) {
        if event.phase.contains(.began) { magnification = 0 }
        magnification += event.magnification
        if magnification > 0.15 {
            magnification = -100
            if folderID == nil { onDismiss?() }
            else { closeFolder() }
        }
    }

    func handleKey(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode)
        let cmd = event.modifierFlags.contains(.command)
        if mousePaging.isTracking { mousePaging.cancel(); if code == 53 { return true } }
        if drag != nil && code != 53 { return true }
        if [116,121,123,124,125,126,48].contains(code) || cmd { swipe.cancel() }
        if let input = window?.firstResponder as? NSTextView, input.hasMarkedText() { return false }
        if organizerOverlay != nil, let overlay = organizerOverlay { return overlay.handleKey(event) }
        if backupOverlay != nil, let overlay = backupOverlay { return overlay.handleKey(event) }
        if code == 53 {
            if coverPopover != nil { coverPopover?.performClose(nil) }
            else if drag != nil { cancelDrag() }
            else if folderTitle.currentEditor() != nil {
                folderTitle.stringValue = folder?.name ?? ""
                window?.makeFirstResponder(self)
            }
            else if folderID != nil { closeFolder() }
            else if !search.field.stringValue.isEmpty { clearSearch() }
            else { onDismiss?() }
            return true
        }
        if cmd, let key = event.charactersIgnoringModifiers?.lowercased() {
            switch key {
            case "b": toggleBatch(); return true
            case "a" where batch.active: pickPage(); return true
            case "f": focusSearch(); return true
            case ",": showPreferences(); return true
            case "r": refresh(force: true); return true
            case "z":
                if let input = window?.firstResponder as? NSTextView {
                    (input.undoManager ?? window?.undoManager)?.undo()
                    return true
                }
                if event.modifierFlags.contains(.shift) { redoLayout() } else { undoLayout() }
                return true
            case "g": showOrganizer(); return true
            case "w": onDismiss?(); return true
            case "1"..."9":
                if let n = Int(key) { activeGrid.go(to: n-1); return true }
            default: break
            }
        }
        if folderTitle.currentEditor() != nil {
            if code == 36 || code == 76 { window?.makeFirstResponder(self); return true }
            return false
        }
        let active = activeGrid
        let initial = active.page * active.pageSize
        switch code {
        case 49 where batch.active:
            let index = active.selection ?? initial
            if active.items.indices.contains(index) { togglePick(active.items[index]) }
            return true
        case 36,76:
            if event.modifierFlags.contains(.option) && !query.isEmpty && folderID == nil {
                locateSelectedSearchResult()
                return true
            }
            if batch.active && !batch.ids.isEmpty { presentBatchMenu(); return true }
            let index = active.selection ?? initial
            if active.items.indices.contains(index) {
                let tile = active.items[index]
                if cmd, let app = catalog[tile.id] { reveal(app) }
                else { open(tile) }
            } else { NSSound.beep() }
            return true
        case 116,121:
            active.go(to: active.page + (code == 116 ? -1 : 1))
            return true
        case 123,124,125,126,48:
            let horizontal = code == 123 || code == 124
            if horizontal && (cmd || (active.selection == nil && query.isEmpty)) {
                active.go(to: active.page + (code == 123 ? -1 : 1))
                return true
            }
            var next = initial
            if let selected = active.selection {
                let delta = [123: -1, 124: 1, 125: active.columns, 126: -active.columns,
                             48: event.modifierFlags.contains(.shift) ? -1 : 1]
                next = selected + (delta[code] ?? 0)
            }
            if active.items.indices.contains(next) {
                active.go(to: next / active.pageSize)
                active.selection = next
            }
            return true
        default: break
        }
        return false
    }

    override func keyDown(with event: NSEvent) {
        if batch.active || organizerOverlay != nil || backupOverlay != nil { return }
        guard event.modifierFlags.intersection([.command, .control]).isEmpty,
              let text = event.charactersIgnoringModifiers, !text.isEmpty,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else {
            super.keyDown(with: event)
            return
        }
        focusSearch()
        (window?.firstResponder as? NSTextView)?.keyDown(with: event)
    }
}
