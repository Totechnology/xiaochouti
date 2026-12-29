import AppKit

private func emojiTitle(_ emoji: String, _ text: String, size: CGFloat,
                        weight: NSFont.Weight = .medium, gap: String = "  ") -> NSAttributedString {
    let result = NSMutableAttributedString(
        string: emoji,
        attributes: [.font: NSFont(name: "AppleColorEmoji", size: size + 2) ?? NSFont.systemFont(ofSize: size + 2)])
    result.append(NSAttributedString(
        string: gap + text,
        attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor.white]))
    return result
}

private final class OrganizerRowView: FlippedView {
    let category: OrganizerCategory
    var checked = true { didSet { checkbox.state = checked ? .on : .off; needsDisplay = true } }
    var highlighted = false { didSet { needsDisplay = true } }
    var onToggle: (() -> Void)?
    var onSelect: (() -> Void)?

    private let checkbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let nameButton = NSButton()
    private let countLabel = NSTextField(labelWithString: "")

    init(category: OrganizerCategory) {
        self.category = category
        super.init(frame: .zero)
        wantsLayer = true
        checkbox.target = self
        checkbox.action = #selector(toggleCheck)
        addSubview(checkbox)

        nameButton.isBordered = false
        nameButton.bezelStyle = .inline
        nameButton.alignment = .left
        nameButton.target = self
        nameButton.action = #selector(selectRow)
        nameButton.attributedTitle = emojiTitle(category.emoji, category.title, size: 14)
        nameButton.setAccessibilityLabel(category.title)
        addSubview(nameButton)

        countLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        countLabel.textColor = .white.withAlphaComponent(0.78)
        countLabel.alignment = .right
        addSubview(countLabel)
    }
    required init?(coder: NSCoder) { fatalError() }

    func setCount(_ value: Int) { countLabel.stringValue = "\(value) 个" }

    override func draw(_ dirtyRect: NSRect) {
        if highlighted {
            NSColor.white.withAlphaComponent(0.13).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9).fill()
        }
        checkbox.contentTintColor = checked ? category.colorAccentFallback : .white.withAlphaComponent(0.75)
    }

    override func layout() {
        super.layout()
        checkbox.frame = NSRect(x: 10, y: (bounds.height - 20) / 2, width: 22, height: 20)
        checkbox.state = checked ? .on : .off
        nameButton.frame = NSRect(x: 34, y: 4, width: bounds.width - 102, height: bounds.height - 8)
        countLabel.frame = NSRect(x: bounds.width - 70, y: 9, width: 60, height: 22)
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if p.x >= 4 && p.x < 34 { toggleCheck() } else { selectRow() }
    }

    @objc private func toggleCheck() {
        checked.toggle()
        onToggle?()
    }
    @objc private func selectRow() { onSelect?() }
}

private extension OrganizerCategory {
    var colorAccentFallback: NSColor { NSColor.controlAccentColor }
}

private final class OrganizerAppRowView: FlippedView {
    let appID: String
    private let nameLabel: NSTextField
    private let tagButton = NSButton()
    var onTag: ((NSView) -> Void)?

    init(entry: AppEntry, icon: NSImage, category: OrganizerCategory) {
        self.appID = entry.id
        self.nameLabel = NSTextField(labelWithString: entry.name)
        super.init(frame: .zero)
        wantsLayer = true
        let imageView = NSImageView(image: icon)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.tag = 991
        addSubview(imageView)

        nameLabel.font = .systemFont(ofSize: 13)
        nameLabel.textColor = .white.withAlphaComponent(0.95)
        nameLabel.lineBreakMode = .byTruncatingMiddle
        addSubview(nameLabel)

        tagButton.isBordered = false
        tagButton.bezelStyle = .rounded
        tagButton.font = .systemFont(ofSize: 11)
        tagButton.target = self
        tagButton.action = #selector(tapTag)
        GlassTheme.stylePill(tagButton, radius: 9, theme: GlassTheme.resolve(category.color))
        tagButton.attributedTitle = emojiTitle(category.emoji, category.title, size: 11, gap: " ")
        tagButton.toolTip = "点按修改分类（会自动记住）"
        tagButton.tag = 77
        addSubview(tagButton)
    }
    required init?(coder: NSCoder) { fatalError() }

    func updateTag(category: OrganizerCategory, theme: GlassTheme) {
        GlassTheme.stylePill(tagButton, radius: 9, theme: GlassTheme.resolve(category.color))
        tagButton.attributedTitle = emojiTitle(category.emoji, category.title, size: 11, gap: " ")
        needsLayout = true
    }

    override func layout() {
        super.layout()
        subviews.compactMap { $0 as? NSImageView }.forEach { $0.frame = NSRect(x: 8, y: 5, width: 22, height: 22) }
        tagButton.frame = NSRect(x: bounds.width - 112, y: 4, width: 106, height: 24)
        nameLabel.frame = NSRect(x: 38, y: 6, width: max(40, bounds.width - 158), height: 21)
    }

    override func rightMouseDown(with event: NSEvent) {
        onTag?(tagButton)
    }

    @objc private func tapTag() { onTag?(tagButton) }
}

/// Modal preview card for one-click smart organization.
final class SmartOrganizerOverlay: FlippedView {
    var onDismiss: (() -> Void)?
    var onConfirm: ((_ selected: Set<String>, _ keepExisting: Bool, _ autoBackup: Bool) -> Void)?
    var liveGroups: [String: [String]] { groups }

    private let card = GlassFolderPanel()
    private let titleLabel = styledLabel("✨ 智能整理", size: 24, weight: .bold)
    private let subtitleLabel = styledLabel("已为你整理出以下应用分类，可点右侧标签微调归类", size: 13)
    private let closeButton = ActionButton("xmark.circle.fill", title: "关闭智能整理", size: 20)
    private var rows: [String: OrganizerRowView] = [:]
    private let previewTitle = styledLabel("", size: 14, weight: .semibold)
    private let previewHint = styledLabel("右键或点按右侧分类标签即可改归类，选择会自动记住", size: 11)
    private let scrollView = NSScrollView()
    private let docView = FlippedView()
    private let keepCheck = NSButton(checkboxWithTitle: "保留已有文件夹", target: nil, action: nil)
    private let backupCheck = NSButton(checkboxWithTitle: "整理前自动备份", target: nil, action: nil)
    private let summaryLabel = styledLabel("", size: 12)
    private let cancelButton = NSButton(title: "取消", target: nil, action: nil)
    private let startButton = NSButton(title: "开始整理", target: nil, action: nil)

    private let apps: [String: AppEntry]
    private let icons: IconSource
    private let theme: GlassTheme
    private var groups: [String: [String]]
    private var checkedIDs: Set<String> = Set(SmartOrganizer.categories.map(\.id))
    private var selectedCategoryID: String = SmartOrganizer.categories[0].id
    private(set) var lastOrganizedLooseCount: Int = 0

    init(apps: [String: AppEntry], icons: IconSource, theme: GlassTheme,
         initialGroups: [String: [String]], keepExisting: Bool = true, autoBackup: Bool = true) {
        self.apps = apps
        self.icons = icons
        self.theme = theme
        self.groups = initialGroups
        super.init(frame: .zero)
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.30).cgColor

        card.apply(theme: theme)
        addSubview(card)
        [titleLabel, subtitleLabel, previewTitle, previewHint, summaryLabel].forEach { label in
            label.textColor = .white
            label.layer?.shadowOpacity = 0
            card.addSubview(label)
        }
        titleLabel.alignment = .left
        subtitleLabel.alignment = .left
        subtitleLabel.textColor = .white.withAlphaComponent(0.76)
        previewTitle.alignment = .left
        previewHint.alignment = .left
        previewHint.textColor = .white.withAlphaComponent(0.58)
        summaryLabel.alignment = .left
        summaryLabel.textColor = .white.withAlphaComponent(0.66)

        closeButton.perform = { [weak self] in self?.dismiss() }
        card.addSubview(closeButton)

        for cat in SmartOrganizer.allCategories {
            let row = OrganizerRowView(category: cat)
            row.checked = checkedIDs.contains(cat.id)
            row.highlighted = cat.id == selectedCategoryID
            row.setCount(groups[cat.id]?.count ?? 0)
            row.onToggle = { [weak self] in
                guard let self else { return }
                if self.checkedIDs.contains(cat.id) { self.checkedIDs.remove(cat.id) }
                else { self.checkedIDs.insert(cat.id) }
                self.refreshSummary()
            }
            row.onSelect = { [weak self] in
                self?.selectedCategoryID = cat.id
                self?.refreshRowsSelection()
                self?.rebuildAppList()
            }
            rows[cat.id] = row
            card.addSubview(row)
        }

        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        docView.wantsLayer = true
        scrollView.documentView = docView
        card.addSubview(scrollView)

        for (cb, title, initial) in [(keepCheck, "保留已有文件夹", keepExisting), (backupCheck, "整理前自动备份", autoBackup)] {
            cb.title = title
            cb.state = initial ? .on : .off
            cb.contentTintColor = .white
            cb.font = .systemFont(ofSize: 13)
            cb.attributedTitle = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white])
            card.addSubview(cb)
        }

        cancelButton.bezelStyle = .rounded
        cancelButton.font = .systemFont(ofSize: 13, weight: .medium)
        cancelButton.target = self
        cancelButton.action = #selector(dismiss)
        GlassTheme.stylePill(cancelButton, radius: 11, theme: theme)
        cancelButton.attributedTitle = NSAttributedString(string: "取消", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
        card.addSubview(cancelButton)

        startButton.bezelStyle = .rounded
        startButton.font = .systemFont(ofSize: 13, weight: .semibold)
        startButton.target = self
        startButton.action = #selector(confirm)
        GlassTheme.stylePill(startButton, radius: 11, theme: theme, emphasize: true)
        startButton.attributedTitle = NSAttributedString(string: "开始整理", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white])
        card.addSubview(startButton)
        refreshSummary()
        rebuildAppList()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let cw = min(bounds.width * 0.92, 740).rounded()
        let ch = min(bounds.height * 0.90, 612).rounded()
        card.frame = NSRect(x: (bounds.width - cw) / 2, y: (bounds.height - ch) / 2, width: cw, height: ch)
        card.layoutSubtreeIfNeeded()

        titleLabel.frame = NSRect(x: 30, y: 20, width: 320, height: 32)
        subtitleLabel.frame = NSRect(x: 32, y: 55, width: 520, height: 20)
        closeButton.frame = NSRect(x: cw - 50, y: 22, width: 28, height: 28)

        let leftW: CGFloat = 248
        let rowTop: CGFloat = 92
        for (idx, cat) in SmartOrganizer.allCategories.enumerated() {
            rows[cat.id]?.frame = NSRect(x: 26, y: rowTop + CGFloat(idx) * 42, width: leftW, height: 38)
            rows[cat.id]?.layoutSubtreeIfNeeded()
        }

        let rightX: CGFloat = 292
        let rightW = cw - rightX - 26
        previewTitle.frame = NSRect(x: rightX + 4, y: 90, width: rightW - 8, height: 22)
        previewHint.frame = NSRect(x: rightX + 4, y: 114, width: rightW - 8, height: 16)
        scrollView.frame = NSRect(x: rightX, y: 138, width: rightW, height: max(120, ch - 224))

        keepCheck.frame = NSRect(x: 30, y: ch - 72, width: 180, height: 24)
        backupCheck.frame = NSRect(x: 216, y: ch - 72, width: 190, height: 24)
        summaryLabel.frame = NSRect(x: 30, y: ch - 44, width: cw - 300, height: 20)
        cancelButton.frame = NSRect(x: cw - 248, y: ch - 48, width: 100, height: 32)
        startButton.frame = NSRect(x: cw - 136, y: ch - 48, width: 108, height: 32)
        layoutAppRows(in: max(rightW, scrollView.contentSize.width))
    }

    private func refreshRowsSelection() {
        for cat in SmartOrganizer.allCategories {
            rows[cat.id]?.highlighted = cat.id == selectedCategoryID
            rows[cat.id]?.checked = checkedIDs.contains(cat.id)
        }
    }

    private func refreshSummary() {
        for cat in SmartOrganizer.allCategories {
            rows[cat.id]?.setCount(groups[cat.id]?.count ?? 0)
            rows[cat.id]?.checked = checkedIDs.contains(cat.id)
        }
        let selectedApps = SmartOrganizer.categories.filter { checkedIDs.contains($0.id) }
            .reduce(0) { $0 + (groups[$1.id]?.count ?? 0) }
        summaryLabel.stringValue = "已勾选 \(checkedIDs.intersection(Set(SmartOrganizer.categories.map(\.id))).count) 个分类 · 共 \(selectedApps) 个应用"
        let hasSmartCategory = checkedIDs.contains(where: { id in SmartOrganizer.categories.contains(where: { $0.id == id }) })
        startButton.isEnabled = hasSmartCategory && selectedApps > 0
    }

    private func rebuildAppList() {
        docView.subviews.forEach { $0.removeFromSuperview() }
        let list = (groups[selectedCategoryID] ?? []).compactMap { apps[$0] }
        let cat = SmartOrganizer.category(for: selectedCategoryID)
        previewTitle.attributedStringValue = emojiTitle(cat.emoji, "\(cat.title) · \(list.count) 个", size: 14, weight: .semibold)
        previewTitle.alignment = .left
        for entry in list {
            let row = OrganizerAppRowView(entry: entry, icon: icons.load(entry), category: categoryOf(entry.id))
            let id = entry.id
            row.onTag = { [weak self, weak row] _ in
                guard let self, let row else { return }
                self.presentCategoryMenu(forApp: id, relativeTo: row)
            }
            docView.addSubview(row)
        }
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    private func categoryOf(_ appID: String) -> OrganizerCategory {
        for cat in SmartOrganizer.allCategories where (groups[cat.id] ?? []).contains(appID) { return cat }
        return SmartOrganizer.other
    }

    private func layoutAppRows(in width: CGFloat) {
        let rowH: CGFloat = 32
        let w = max(120, width - 6)
        for (i, sub) in docView.subviews.enumerated() {
            sub.frame = NSRect(x: 2, y: CGFloat(i) * (rowH + 2) + 2, width: w - 4, height: rowH)
            sub.layoutSubtreeIfNeeded()
        }
        let contentH = CGFloat(docView.subviews.count) * (rowH + 2) + 4
        docView.frame = NSRect(x: 0, y: 0, width: max(w, scrollView.contentSize.width), height: max(contentH, scrollView.contentSize.height))
    }

    func presentCategoryMenu(forApp appID: String, relativeTo row: NSView) {
        let anchor = (row.subviews.compactMap { $0 as? NSButton }.first { $0.tag == 77 } ?? row)
        presentCategoryMenu(forApp: appID, menuAnchor: anchor)
    }

    private func presentCategoryMenu(forApp appID: String, menuAnchor anchor: NSView) {
        let menu = NSMenu()
        let current = categoryOf(appID)
        for cat in SmartOrganizer.allCategories {
            let item = menu.button(cat.emoji + "  " + cat.title, checked: cat.id == current.id) { [weak self] in
                self?.reassign(appID: appID, to: cat.id)
            }
            item.attributedTitle = emojiTitle(cat.emoji, cat.title, size: 13)
            item.image = nil
        }
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: anchor.bounds.maxY + 2), in: anchor)
    }

    func reassign(appID: String, to categoryID: String) {
        for key in Array(groups.keys) { groups[key]?.removeAll { $0 == appID } }
        groups[categoryID, default: []].append(appID)
        SmartOrganizer.saveOverride(categoryID, appID: appID)
        refreshSummary()
        rebuildAppList()
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if !card.frame.contains(p) { dismiss() }
    }

    @objc func dismiss() { onDismiss?() }

    @objc private func confirm() {
        guard !checkedIDs.isEmpty else { return }
        onConfirm?(checkedIDs, keepCheck.state == .on, backupCheck.state == .on)
    }

    func handleKey(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode)
        if code == 53 { dismiss(); return true }
        if code == 36 || code == 76 { confirm(); return true }
        return true
    }
}
