import AppKit
import UniformTypeIdentifiers

/// Modal "Layout & Backup" panel listing auto/manual snapshots and export/import.
final class LayoutBackupOverlay: FlippedView {
    var onDismiss: (() -> Void)?
    var onRestore: ((String) -> Void)?
    var onExport: (() -> Void)?
    var onImport: (() -> Void)?
    var onManualSave: (() -> Void)?
    var onToggleAuto: ((Bool) -> Void)?

    private let card = GlassFolderPanel()
    private let titleLabel = styledLabel("布局与备份", size: 24, weight: .bold)
    private let subtitleLabel = styledLabel("自动快照 + 手动导出，换电脑可按 Bundle ID 恢复", size: 12.5)
    private let closeButton = ActionButton("xmark.circle.fill", title: "关闭", size: 20)
    private let summaryLabel = styledLabel("", size: 14, weight: .medium)
    private let autoCheck = NSButton(checkboxWithTitle: "自动在重大整理前保存快照", target: nil, action: nil)
    private let historyTitle = styledLabel("历史布局", size: 13, weight: .semibold)
    private let saveButton = NSButton(title: "保存当前快照", target: nil, action: nil)
    private let scrollView = NSScrollView()
    private let docView = FlippedView()
    private let exportButton = NSButton(title: "导出当前布局…", target: nil, action: nil)
    private let importButton = NSButton(title: "导入布局…", target: nil, action: nil)
    private let snapshots: [LayoutSnapshot]

    init(snapshots: [LayoutSnapshot], appCount: Int, folderCount: Int, autoSnapshot: Bool, theme: GlassTheme) {
        self.snapshots = snapshots
        super.init(frame: .zero)
        wantsLayer = true
        appearance = NSAppearance(named: .darkAqua)
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.30).cgColor

        card.apply(theme: theme)
        addSubview(card)
        [titleLabel, subtitleLabel, summaryLabel, historyTitle].forEach { l in
            l.textColor = .white
            l.layer?.shadowOpacity = 0
            card.addSubview(l)
        }
        titleLabel.alignment = .left
        subtitleLabel.alignment = .left
        subtitleLabel.textColor = .white.withAlphaComponent(0.72)
        summaryLabel.alignment = .left
        summaryLabel.stringValue = "当前布局      \(appCount) 个应用 · \(folderCount) 个文件夹"
        historyTitle.alignment = .left

        closeButton.perform = { [weak self] in self?.onDismiss?() }
        card.addSubview(closeButton)

        autoCheck.title = "自动在重大整理前保存快照"
        autoCheck.state = autoSnapshot ? .on : .off
        autoCheck.contentTintColor = .white
        autoCheck.attributedTitle = NSAttributedString(string: "自动在重大整理前保存快照", attributes: [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white])
        autoCheck.target = self
        autoCheck.action = #selector(toggleAuto)
        card.addSubview(autoCheck)

        saveButton.bezelStyle = .rounded
        saveButton.target = self
        saveButton.action = #selector(saveManual)
        GlassTheme.stylePill(saveButton, radius: 10, theme: theme)
        saveButton.attributedTitle = NSAttributedString(string: "保存当前快照", attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white])
        card.addSubview(saveButton)

        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.documentView = docView
        card.addSubview(scrollView)

        if snapshots.isEmpty {
            let empty = styledLabel("暂无历史快照，重大整理前会自动保存", size: 13)
            empty.textColor = .white.withAlphaComponent(0.6)
            empty.layer?.shadowOpacity = 0
            docView.addSubview(empty)
            docView.frame = NSRect(x: 0, y: 0, width: 520, height: 60)
            empty.frame = NSRect(x: 0, y: 16, width: 520, height: 24)
        } else {
            for (i, snap) in snapshots.enumerated() {
                let row = SnapshotRowView(snapshot: snap, theme: theme)
                row.onRestore = { [weak self] id in self?.onRestore?(id) }
                row.rowIndex = i
                docView.addSubview(row)
            }
        }

        for (btn, title, action) in [(exportButton, "导出当前布局…", #selector(doExport)),
                                     (importButton, "导入布局…", #selector(doImport))] as [(NSButton, String, Selector)] {
            btn.bezelStyle = .rounded
            btn.target = self
            btn.action = action
            GlassTheme.stylePill(btn, radius: 11, theme: theme)
            btn.attributedTitle = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
            card.addSubview(btn)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let cw = min(bounds.width * 0.90, 640).rounded()
        let ch = min(bounds.height * 0.88, 530).rounded()
        card.frame = NSRect(x: (bounds.width - cw) / 2, y: (bounds.height - ch) / 2, width: cw, height: ch)
        card.layoutSubtreeIfNeeded()

        titleLabel.frame = NSRect(x: 30, y: 20, width: 360, height: 32)
        subtitleLabel.frame = NSRect(x: 32, y: 54, width: 480, height: 18)
        closeButton.frame = NSRect(x: cw - 50, y: 22, width: 28, height: 28)
        summaryLabel.frame = NSRect(x: 32, y: 88, width: cw - 64, height: 24)
        autoCheck.frame = NSRect(x: 32, y: 118, width: 300, height: 24)
        historyTitle.frame = NSRect(x: 32, y: 154, width: 200, height: 22)
        saveButton.frame = NSRect(x: cw - 144, y: 150, width: 112, height: 28)
        scrollView.frame = NSRect(x: 28, y: 184, width: cw - 56, height: max(120, ch - 256))

        exportButton.frame = NSRect(x: cw - 286, y: ch - 58, width: 140, height: 34)
        importButton.frame = NSRect(x: cw - 136, y: ch - 58, width: 108, height: 34)

        layoutRows(width: max(300, scrollView.contentSize.width - 8))
    }

    private func layoutRows(width: CGFloat) {
        let rowH: CGFloat = 36
        for sub in docView.subviews.compactMap({ $0 as? SnapshotRowView }) {
            sub.frame = NSRect(x: 2, y: CGFloat(sub.rowIndex) * (rowH + 2) + 2, width: width, height: rowH)
            sub.layoutSubtreeIfNeeded()
        }
        if snapshots.isEmpty {
            for sub in docView.subviews where !(sub is SnapshotRowView) {
                sub.frame = NSRect(x: 0, y: 16, width: width, height: 24)
            }
        }
        let h = snapshots.isEmpty ? 60 : CGFloat(snapshots.count) * (rowH + 2) + 4
        docView.frame = NSRect(x: 0, y: 0, width: max(width, scrollView.contentSize.width), height: max(h, scrollView.contentSize.height))
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if !card.frame.contains(p) { onDismiss?() }
    }

    @objc private func toggleAuto() { onToggleAuto?(autoCheck.state == .on) }
    @objc private func saveManual() { onManualSave?() }
    @objc private func doExport() { onExport?() }
    @objc private func doImport() { onImport?() }

    func handleKey(_ event: NSEvent) -> Bool {
        if Int(event.keyCode) == 53 { onDismiss?() }
        return true
    }
}

private final class SnapshotRowView: FlippedView {
    var onRestore: ((String) -> Void)?
    var rowIndex = 0
    private let snapshot: LayoutSnapshot

    init(snapshot: LayoutSnapshot, theme: GlassTheme) {
        self.snapshot = snapshot
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        layer?.cornerRadius = 8

        let dateLabel = NSTextField(labelWithString: Self.formatDate(snapshot.date))
        dateLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        dateLabel.textColor = .white.withAlphaComponent(0.90)
        dateLabel.tag = 1
        addSubview(dateLabel)

        let reasonLabel = NSTextField(labelWithString: snapshot.reason)
        reasonLabel.font = .systemFont(ofSize: 12.5)
        reasonLabel.textColor = .white.withAlphaComponent(0.78)
        reasonLabel.lineBreakMode = .byTruncatingTail
        reasonLabel.tag = 2
        addSubview(reasonLabel)

        let restore = NSButton(title: "恢复", target: self, action: #selector(restoreTap))
        restore.bezelStyle = .rounded
        restore.font = .systemFont(ofSize: 11.5, weight: .medium)
        GlassTheme.stylePill(restore, radius: 8, theme: theme)
        restore.attributedTitle = NSAttributedString(string: "恢复", attributes: [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: NSColor.white])
        restore.tag = 3
        addSubview(restore)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        for v in subviews {
            switch v.tag {
            case 1: v.frame = NSRect(x: 12, y: 7, width: 118, height: 22)
            case 2: v.frame = NSRect(x: 134, y: 7, width: max(60, bounds.width - 212), height: 22)
            case 3: v.frame = NSRect(x: bounds.width - 66, y: 5, width: 56, height: 26)
            default: break
            }
        }
    }

    @objc private func restoreTap() { onRestore?(snapshot.id) }

    private static func formatDate(_ date: Date) -> String {
        let cal = Calendar.current
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        let time = DateFormatter()
        time.dateFormat = "HH:mm"
        if cal.isDateInToday(date) { return "今天 " + time.string(from: date) }
        if cal.isDateInYesterday(date) { return "昨天 " + time.string(from: date) }
        fmt.dateFormat = "M月d日"
        return fmt.string(from: date) + " " + time.string(from: date)
    }
}

extension LauncherView {
    func showBackupCenter() {
        closeOrganizer()
        toastTimer?.invalidate()
        toastLabel.isHidden = true
        pet.bubble.dismiss(animated: false)
        backupOverlay?.removeFromSuperview()
        let overlay = LayoutBackupOverlay(snapshots: store.snapshots,
                                          appCount: store.tiles.flatMap(\.appIDs).count,
                                          folderCount: store.tiles.filter(\.isFolder).count,
                                          autoSnapshot: store.autoSnapshotEnabled,
                                          theme: glassTheme)
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        overlay.onDismiss = { [weak self] in self?.closeBackupCenter() }
        overlay.onToggleAuto = { [weak self] enabled in self?.store.autoSnapshotEnabled = enabled }
        overlay.onExport = { [weak self] in self?.exportLayout() }
        overlay.onImport = { [weak self] in self?.importLayout() }
        overlay.onManualSave = { [weak self] in self?.promptManualSnapshot() }
        overlay.onRestore = { [weak self] id in
            guard let self, self.store.restoreSnapshot(id: id) else { return }
            self.afterLayoutRestored(message: "已恢复到所选历史布局")
            self.showBackupCenter()
        }
        addSubview(overlay)
        overlay.layoutSubtreeIfNeeded()
        backupOverlay = overlay
        window?.makeFirstResponder(self)
        Motion.show(overlay, scale: 0.96, duration: 0.2)
    }

    func closeBackupCenter() {
        backupOverlay?.removeFromSuperview()
        backupOverlay = nil
    }

    func promptManualSnapshot() {
        let alert = NSAlert()
        alert.window.level = .modalPanel
        alert.messageText = "保存当前布局快照"
        alert.informativeText = "给这份布局起个名字，之后可以随时恢复。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = "我的完美布局"
        alert.accessoryView = field
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        if alert.runModal() == .alertFirstButtonReturn {
            let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            store.createSnapshot(reason: name.isEmpty ? "手动保存" : String(name.prefix(32)))
            showBackupCenter()
        }
    }

    func exportLayout() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd-HHmm"
        panel.nameFieldStringValue = "小抽屉布局-\(fmt.string(from: Date())).json"
        panel.title = "导出小抽屉布局"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            let data = try store.makeExportData(name: "小抽屉布局", appVersion: version)
            try data.write(to: url, options: .atomic)
            showToast("布局已导出到「\(url.lastPathComponent)」")
        } catch {
            presentAlert(title: "导出失败", message: error.localizedDescription)
        }
    }

    func importLayout() {
        closeBackupCenter()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "导入小抽屉布局"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let result = try store.importData(data)
            let detail = result.missingApps > 0
                ? "已匹配 \(result.matchedApps) 个应用、恢复 \(result.folderCount) 个文件夹。\n另有 \(result.missingApps) 个应用未安装在这台 Mac 上，已跳过且不影响现有应用。可按 ⌘Z 撤销。"
                : "已匹配 \(result.matchedApps) 个应用，恢复 \(result.folderCount) 个文件夹。按 ⌘Z 可撤销。"
            afterLayoutRestored(message: "布局已从备份恢复")
            presentAlert(title: "布局导入完成", message: detail)
        } catch {
            presentAlert(title: "无法导入布局", message: error.localizedDescription)
        }
    }

    func presentAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.window.level = .modalPanel
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    func showToast(_ text: String, duration: TimeInterval = 3.4) {
        toastLabel.stringValue = text
        toastLabel.isHidden = false
        toastLabel.needsLayout = true
        toastLabel.alphaValue = 1
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            guard let self else { return }
            animate(0.25, changes: { self.toastLabel.animator().alphaValue = 0 }, done: {
                self.toastLabel.isHidden = true
            })
        }
    }

    func afterLayoutRestored(message: String) {
        if folderID != nil, store.tiles.first(where: { $0.id == folderID }) == nil {
            closeFolder(animated: false)
        } else if folderID != nil {
            reloadFolder(page: folderGrid.page)
        }
        if !query.isEmpty { clearSearch() } else { reload() }
        showToast(message + " · ⌘Z 可撤销")
    }
}
