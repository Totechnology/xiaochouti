import AppKit

final class DrawerWindow: NSWindow {
    var dismissing = false
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func sendEvent(_ event: NSEvent) {
        if dismissing && [.keyDown, .leftMouseDown, .leftMouseDragged, .leftMouseUp, .scrollWheel].contains(event.type) { return }
        if let view = contentView as? LauncherView {
            switch event.type {
            case .keyDown where view.handleKey(event): return
            case .leftMouseDragged where view.drag != nil: view.continuePress(event); return
            case .leftMouseUp where view.drag != nil: view.finishPress(event); return
            case .leftMouseDragged where view.mousePaging.isTracking: view.continuePaging(event); return
            case .leftMouseUp where view.mousePaging.isTracking: view.endPaging(event); return
            case .scrollWheel: view.scrollWheel(with: event); return
            case .magnify: view.magnify(with: event); return
            case .keyUp: view.updateSearchIfNeeded()
            default: break
            }
        }
        super.sendEvent(event)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: DrawerWindow!
    private var launcher: LauncherView!
    private var lastShown = Date.distantPast
    private var showInProgress = false
    private var transitionID = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let frame = (NSScreen.main ?? NSScreen.screens.first)?.frame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        window = DrawerWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.title = "小抽屉"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.hasShadow = false
        window.level = .floating
        window.backgroundColor = .black
        window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        launcher = LauncherView(frame: NSRect(origin: .zero, size: frame.size))
        window.contentView = launcher
        launcher.onDismiss = { [weak self] in self?.dismiss() }
        launcher.onLaunch = { [weak self] in self?.launch($0) }
        launcher.shortcut = GlobalShortcut()
        launcher.shortcut?.callback = { [weak self] in self?.toggle() }
        buildMenu()
        show()
    }

    private func buildMenu() {
        let main = NSMenu()
        let app = main.section("小抽屉")
        app.button("关于小抽屉") {
            NSApp.orderFrontStandardAboutPanel(options: [.credits: NSAttributedString(string: "小抽屉 1.6「收拾一下」\n一键智能整理 · ⌘Z 撤销重做 · 布局快照备份 · 个性封面 · 搜索定位")])
            NSApp.keyWindow?.level = .modalPanel
        }
        app.addItem(.separator())
        app.button("设置…", key: ",") { [weak self] in self?.show(); self?.launcher.showPreferences() }
        app.button("隐藏小抽屉", key: "h") { [weak self] in self?.dismiss() }
        app.button("退出小抽屉", key: "q") { NSApp.terminate(nil) }
        let edit = main.section("编辑")
        edit.button("撤销布局操作", key: "z") { [weak self] in
            guard let self else { return }
            if let input = self.launcher.window?.firstResponder as? NSTextView {
                (input.undoManager ?? self.launcher.window?.undoManager)?.undo()
            } else {
                self.launcher.undoLayout(petFeedback: true)
            }
        }
        edit.button("重做布局操作", key: "Z") { [weak self] in self?.launcher.redoLayout() }
        edit.addItem(.separator())
        edit.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let view = main.section("显示")
        view.button("智能整理…", key: "g") { [weak self] in self?.launcher.showOrganizer() }
        view.button("布局与备份…") { [weak self] in self?.launcher.showBackupCenter() }
        view.button("搜索", key: "f") { [weak self] in self?.launcher.focusSearch() }
        view.button("批量移动", key: "b") { [weak self] in self?.launcher.toggleBatch() }
        view.button("重新扫描应用", key: "r") { [weak self] in self?.launcher.refresh(force: true) }
        view.button("关闭启动台", key: "w") { [weak self] in self?.dismiss() }
        NSApp.mainMenu = main
    }

    private func currentScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    private func show(countVisit: Bool = true) {
        guard !showInProgress, let screen = currentScreen() else { return }
        showInProgress = true
        defer { showInProgress = false }
        transitionID += 1
        if window.dismissing { launcher.resetForDismissal() }
        window.dismissing = false
        launcher.resetTransitions()
        lastShown = Date()
        window.setFrame(screen.frame, display: false)
        launcher.prepare(on: screen)
        NSApp.unhideWithoutActivation()
        NSApp.activate(ignoringOtherApps: true)
        window.alphaValue = Motion.enabled ? 0 : 1
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(launcher)
        if countVisit { launcher.recordDrawerOpen() }
        else { launcher.pet.startAmbient() }
        launcher.animateEntrance()
        animate(0.24) { window.animator().alphaValue = 1 }
    }

    private func dismiss(restore: Bool = true) {
        guard window?.isVisible == true else { return }
        if !restore || !Motion.enabled {
            finishDismissal(restore: restore)
            return
        }
        guard !window.dismissing else { return }
        window.dismissing = true
        transitionID += 1
        let id = transitionID
        launcher.animateExit()
        animate(Motion.exit, changes: { window.animator().alphaValue = 0 }, done: { [weak self] in
            guard let self, self.transitionID == id else { return }
            self.finishDismissal(restore: true)
        })
    }

    private func finishDismissal(restore: Bool) {
        transitionID += 1
        window.dismissing = false
        if NSColorPanel.shared.isVisible { NSColorPanel.shared.orderOut(nil) }
        window.orderOut(nil)
        launcher.resetForDismissal()
        launcher.resetTransitions()
        if restore && NSApp.isActive { NSApp.hide(nil) }
    }

    private func toggle() {
        guard NSApp.modalWindow == nil else { return }
        if window.isVisible && NSApp.isActive && !window.dismissing { dismiss() }
        else { show() }
    }

    private func launch(_ app: AppEntry) {
        dismiss()
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: app.url, configuration: config) { [weak self] _,error in
            guard let error else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                self.show(countVisit: false)
                self.launcher.refresh(force: true)
                let alert = NSAlert()
                alert.window.level = .modalPanel
                alert.messageText = "无法打开“\(app.name)”"
                alert.informativeText = error.localizedDescription
                alert.addButton(withTitle: "好")
                alert.runModal()
            }
        }
    }

    func applicationDidResignActive(_ notification: Notification) {
        if NSApp.modalWindow == nil { dismiss(restore: false) }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // Cmd-Tab can activate a running app without sending the Dock's reopen event.
        if let window, !window.isVisible, NSApp.modalWindow == nil { show() }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard window?.isVisible == true, let screen = currentScreen() else { return }
        window.setFrame(screen.frame, display: true)
        launcher.prepare(on: screen)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if window != nil && (Date().timeIntervalSince(lastShown) > 0.35 || !window.isVisible) { toggle() }
        return false
    }
}
