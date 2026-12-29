import AppKit

enum FolderCover {
    static let emojis = [
        "💻", "🎨", "🎮", "📚", "🧰", "📁", "💼", "🎬",
        "🎵", "📷", "🎧", "📝", "📅", "✉️", "🌐", "🔍",
        "🛠️", "⚙️", "🚀", "⭐", "❤️", "🔥", "🌈", "🍀",
        "🌙", "☀️", "🐱", "🐶", "🧠", "🤖", "📦", "🧩"
    ]
    static let symbols = [
        "hammer.fill", "paintbrush.fill", "gamecontroller.fill", "book.fill",
        "wrench.and.screwdriver.fill", "folder.fill", "briefcase.fill", "film.fill",
        "music.note", "camera.fill", "headphones", "pencil.and.outline",
        "calendar", "envelope.fill", "globe", "magnifyingglass",
        "gearshape.fill", "cpu.fill", "terminal.fill", "keyboard",
        "star.fill", "heart.fill", "flame.fill", "leaf.fill"
    ]
}

private final class CoverActionButton: NSButton {
    var onTap: (() -> Void)?
    init(frame: NSRect, onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(frame: frame)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        target = self
        action = #selector(tapped)
        focusRingType = .none
        wantsLayer = true
        layer?.cornerRadius = 8
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tapped() { onTap?() }
}

/// Visual picker inside an NSPopover: Emoji, SF Symbol, or an app thumbnail from the folder.
final class FolderCoverPickerView: FlippedView {
    var onSelect: ((String?) -> Void)?
    var onCustomEmoji: (() -> Void)?

    init(folder: Tile, apps: [String: AppEntry], icons: IconSource, theme: GlassTheme) {
        let members = folder.appIDs.compactMap { apps[$0] }
        let appRows = max(1, (min(members.count, 16) + 7) / 8)
        let height = CGFloat(364 + appRows * 42)
        super.init(frame: NSRect(x: 0, y: 0, width: 348, height: height))
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)

        let effect = NSVisualEffectView(frame: bounds)
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 14
        effect.autoresizingMask = [.width, .height]
        addSubview(effect)

        func label(_ text: String, y: CGFloat) {
            let l = NSTextField(labelWithString: text)
            l.font = .systemFont(ofSize: 11.5, weight: .semibold)
            l.textColor = .white.withAlphaComponent(0.72)
            l.frame = NSRect(x: 14, y: y, width: 220, height: 16)
            addSubview(l)
        }

        label("Emoji 封面", y: 12)
        let customBtn = NSButton(title: "自定义…", target: self, action: #selector(customEmoji))
        customBtn.bezelStyle = .inline
        customBtn.isBordered = false
        customBtn.font = .systemFont(ofSize: 11, weight: .medium)
        customBtn.contentTintColor = theme.accent
        customBtn.frame = NSRect(x: 272, y: 8, width: 64, height: 22)
        addSubview(customBtn)

        for (i, emoji) in FolderCover.emojis.prefix(32).enumerated() {
            let col = i % 8, row = i / 8
            let b = CoverActionButton(frame: NSRect(x: 12 + col * 41, y: 32 + row * 27, width: 37, height: 25)) { [weak self] in
                self?.onSelect?("emoji:" + emoji)
            }
            b.attributedTitle = NSAttributedString(string: emoji, attributes: [
                .font: NSFont.systemFont(ofSize: 16)
            ])
            b.toolTip = emoji
            b.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.07).cgColor
            addSubview(b)
        }

        label("系统符号", y: 148)
        for (i, name) in FolderCover.symbols.enumerated() {
            let col = i % 8, row = i / 8
            let b = CoverActionButton(frame: NSRect(x: 12 + col * 41, y: 168 + row * 31, width: 37, height: 28)) { [weak self] in
                self?.onSelect?("symbol:" + name)
            }
            b.image = symbol(name, size: 15, weight: .medium)
            b.imagePosition = .imageOnly
            b.contentTintColor = .white.withAlphaComponent(0.92)
            b.toolTip = name
            b.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.07).cgColor
            addSubview(b)
        }

        let appLabelY: CGFloat = 270
        label("文件夹内应用缩略图", y: appLabelY)
        for (i, entry) in members.prefix(16).enumerated() {
            let col = i % 8, row = i / 8
            let appID = entry.id
            let b = CoverActionButton(frame: NSRect(x: 12 + col * 41, y: 290 + row * 42, width: 37, height: 38)) { [weak self] in
                self?.onSelect?("app:" + appID)
            }
            b.image = icons.load(entry)
            b.imageScaling = .scaleProportionallyUpOrDown
            b.imagePosition = .imageOnly
            b.toolTip = entry.name
            b.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
            addSubview(b)
        }

        let footerY = height - 38
        let reset = NSButton(title: "恢复默认九宫格缩略图", target: self, action: #selector(resetCover))
        reset.bezelStyle = .rounded
        reset.font = .systemFont(ofSize: 12)
        reset.frame = NSRect(x: 14, y: footerY, width: 160, height: 28)
        addSubview(reset)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func customEmoji() { onCustomEmoji?() }
    @objc private func resetCover() { onSelect?(nil) }
}

extension LauncherView {
    @objc func pickFolderCoverClicked() {
        guard let id = folderID else { return }
        showCoverPicker(for: id, relativeTo: folderCoverButton.bounds, of: folderCoverButton)
    }

    func setFolderCover(_ folderID: String, cover: String?) {
        store.setCover(folderID, to: cover)
        reload()
        if self.folderID == folderID {
            reloadFolder(page: folderGrid.page)
        }
    }

    func showCoverPicker(for folderID: String, relativeTo rect: NSRect, of view: NSView) {
        guard let tile = store.tiles.first(where: { $0.id == folderID && $0.isFolder }) else { return }
        let picker = FolderCoverPickerView(folder: tile, apps: catalog, icons: icons,
                                           theme: GlassTheme.resolve(tile.color ?? glassTheme.id))
        let pop = NSPopover()
        pop.contentSize = picker.frame.size
        pop.behavior = .transient
        pop.animates = true
        let controller = NSViewController()
        controller.view = picker
        pop.contentViewController = controller
        picker.onSelect = { [weak self, weak pop] value in
            self?.setFolderCover(folderID, cover: value)
            pop?.performClose(nil)
        }
        picker.onCustomEmoji = { [weak self, weak pop] in
            pop?.performClose(nil)
            self?.promptCustomEmojiCover(for: folderID)
        }
        coverPopover = pop
        pop.show(relativeTo: rect, of: view, preferredEdge: .maxY)
    }

    func promptCustomEmojiCover(for folderID: String) {
        let alert = NSAlert()
        alert.window.level = .modalPanel
        alert.messageText = "自定义 Emoji 封面"
        alert.informativeText = "输入一个喜欢的 Emoji，会显示在毛玻璃文件夹封面上。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = "例如 💻、🦊、🍀"
        field.font = .systemFont(ofSize: 16)
        alert.accessoryView = field
        alert.addButton(withTitle: "使用封面")
        alert.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn {
            let trimmed = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = trimmed.first {
                setFolderCover(folderID, cover: "emoji:" + String(first))
            }
        }
    }
}
