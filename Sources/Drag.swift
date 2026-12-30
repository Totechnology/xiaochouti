import AppKit

final class DragSession {
    let button: IconButton
    let origin: CGPoint
    let folder: String?
    var ghost: NSImageView?
    var edge = 0
    var edgeTimer: Timer?
    var target: IconButton?
    enum Drop {
        case cancel
        case group(String)
        case move(Int)
        case extract
    }
    var drop: Drop = .cancel
    init(_ sender: IconButton, origin: CGPoint, folder: String?) {
        button = sender
        self.origin = origin
        self.folder = folder
    }
    func highlight(_ button: IconButton?, after: Bool? = nil) {
        target?.dropTarget = false
        target?.insertAfter = nil
        target = button
        button?.dropTarget = after == nil
        button?.insertAfter = after
    }
}

extension LauncherView {
    func beginPress(_ button: IconButton, event: NSEvent) {
        cancelDrag()
        mousePaging.cancel()
        swipe.cancel()
        let point = convert(event.locationInWindow, from: nil)
        button.pressed = true
        drag = DragSession(button, origin: point, folder: folderID)
    }

    func continuePress(_ event: NSEvent) {
        guard let drag else { return }
        let p = convert(event.locationInWindow, from: nil)
        if drag.ghost == nil {
            guard hypot(p.x - drag.origin.x, p.y - drag.origin.y) > 6 else { return }
            drag.button.pressed = false
            guard query.isEmpty else { cancelDrag(); return }
            if batch.active, !batch.ids.contains(drag.button.tile.id) { togglePick(drag.button.tile) }
            let ghost = NSImageView(image: drag.button.ghost())
            ghost.alphaValue = 0.93
            ghost.frame.size = ghost.image?.size ?? .zero
            drag.button.alphaValue = 0.24
            if batch.active {
                for b in activeGrid.buttons where batch.ids.contains(b.tile.id) { b.alphaValue = 0.24 }
                batch.toolbar.forEach { $0.isHidden = true }
                let badge = styledLabel(String(batch.ids.count), size: 14, weight: .bold)
                let size = max(28, badge.intrinsicContentSize.width + 12)
                badge.frame = CGRect(x: ghost.bounds.width - size, y: ghost.bounds.height - 27, width: size, height: 25)
                setRoundSurface(badge, radius: 12, fill: .systemBlue, border: 0.85)
                ghost.addSubview(badge)
            }
            drag.ghost = ghost
            addSubview(ghost)
            Motion.show(ghost, scale: 0.90, duration: 0.14, fade: false)
            dragHint.isHidden = false
            search.isHidden = true
        }
        guard let ghost = drag.ghost else { return }
        ghost.setFrameOrigin(CGPoint(x: p.x - ghost.frame.width/2, y: p.y - ghost.frame.height/2))
        evaluateDrop(at: p)
    }

    private func evaluateDrop(at p: CGPoint) {
        guard let drag else { return }
        let active = activeGrid
        let local = active.convert(p, from: self)
        let edgeMargin: CGFloat = folderID != nil ? 44 : 32
        let edge = local.x < edgeMargin ? -1 : (local.x > active.bounds.width - edgeMargin ? 1 : 0)
        // Small grace border prevents accidental extraction while edge-paging inside a multi-page folder.
        let outside = folderID != nil && !panel.frame.insetBy(dx: -12, dy: -12).contains(p)
        setDragEdge(outside ? 0 : edge)
        drag.highlight(nil)
        drag.drop = .cancel
        if outside {
            active.clearPreviewOrder()
            dragHint.stringValue = "松开以移出文件夹"
            drag.drop = .extract
            return
        }
        dragHint.stringValue = batch.active ? "正在移动 \(batch.ids.count) 项" : folderID != nil ? "拖动图标调整顺序 · 拖到边缘翻页 · 拖出面板移出" :
            (drag.button.tile.isFolder ? "拖动图标调整顺序 · 拖到两侧边缘翻页" : "拖到图标上合并 · 拖到图标之间排序 · 拖到屏幕边缘翻页")
        let resolvedIndex = active.locationIndex(at: local) ?? (folderID != nil && panel.frame.contains(p) ? active.nearestIndex(at: local) : nil)
        guard let index = resolvedIndex else {
            active.clearPreviewOrder()
            return
        }
        if index >= active.items.count {
            let last = max(0, active.items.count - 1)
            if batch.active {
                drag.drop = .move(insertionIndex(before: active.items.count))
                drag.highlight(active.buttons.last, after: true)
            } else {
                drag.drop = last == drag.button.index ? .cancel : .move(last)
                active.previewOrder(dragging: drag.button.index, to: last)
            }
            return
        }
        if index == drag.button.index {
            if !batch.active { active.previewOrder(dragging: drag.button.index, to: index) }
            return
        }
        guard !batch.ids.contains(active.items[index].id),
              let target = active.buttons.first(where: { $0.index == index }) else { return }
        let slot = target.convert(p, from: self)
        let inner = target.iconFrame.insetBy(dx: target.iconFrame.width * 0.22, dy: target.iconFrame.height * 0.18)
        // Folders accept the entire cell, including the label and cell edges. Using the
        // small app-merge core here used to let the reorder preview take over and slide
        // the folder out from under the pointer while the user was aiming at it.
        let intoFolder = drag.folder == nil && target.tile.isFolder
            && (batch.active ? !batchIncludesFolder : !drag.button.tile.isFolder)
        let ontoApp = drag.folder == nil && !target.tile.isFolder && !drag.button.tile.isFolder
            && !batchIncludesFolder && inner.contains(slot)
        if intoFolder || ontoApp {
            active.clearPreviewOrder()
            drag.drop = .group(target.tile.id)
            drag.highlight(target)
            dragHint.stringValue = target.tile.isFolder ? "松开以加入“\(target.tile.name)”" : "松开以创建文件夹"
        } else if batch.active {
            let right = slot.x > target.bounds.midX
            let final = insertionIndex(before: index + (right ? 1 : 0))
            drag.drop = .move(final)
            drag.highlight(target, after: right)
        } else {
            // Direct slot swap preview removes the dead left-half insertion zone when reordering.
            drag.drop = .move(index)
            active.previewOrder(dragging: drag.button.index, to: index)
        }
    }

    private func insertionIndex(before slot: Int) -> Int {
        if batch.active {
            return activeGrid.items.prefix(slot).filter { !batch.ids.contains($0.id) }.count
        }
        return slot - ((drag?.button.index ?? .max) < slot ? 1 : 0)
    }

    private func setDragEdge(_ direction: Int) {
        guard let drag, direction != drag.edge else { return }
        drag.edgeTimer?.invalidate()
        drag.edge = direction
        guard direction != 0 else { return }
        drag.edgeTimer = Timer.scheduledTimer(withTimeInterval: 0.62, repeats: true) { [weak self, weak drag] _ in
            guard let self, let drag, let view = drag.ghost else { return }
            let active = self.activeGrid
            guard (0..<active.pageCount).contains(active.page + direction) else { return }
            active.clearPreviewOrder()
            active.go(to: active.page + direction)
            let index = active.page * active.pageSize + (direction < 0 ? active.pageSize - 1 : 0)
            drag.drop = .move(self.batch.active ? self.insertionIndex(before: index) : min(index, active.items.count-1))
            drag.highlight(nil)
            for b in active.buttons where b.tile.id == drag.button.tile.id || self.batch.ids.contains(b.tile.id) {
                b.alphaValue = 0.24
            }
            self.bringToFront(view)
        }
    }
    private func bringToFront(_ view: NSView) { addSubview(view, positioned: .above, relativeTo: nil) }

    func cancelDrag() {
        guard let drag else { return }
        drag.edgeTimer?.invalidate()
        drag.highlight(nil)
        drag.ghost?.removeFromSuperview()
        drag.button.alphaValue = 1
        drag.button.pressed = false
        activeGrid.clearDragState()
        dragHint.isHidden = true
        search.isHidden = batch.active
        if batch.active { batch.toolbar.forEach { $0.isHidden = false } }
        self.drag = nil
    }

    func finishPress(_ event: NSEvent) {
        guard let drag else { return }
        let id = drag.button.tile.id
        cancelDrag()
        if drag.ghost == nil {
            let p = drag.button.convert(event.locationInWindow, from: nil)
            if drag.button.bounds.contains(p) {
                if batch.active { togglePick(drag.button.tile, extend: event.modifierFlags.contains(.shift)) }
                else { open(drag.button.tile) }
            }
            return
        }
        if batch.active {
            switch drag.drop {
            case .cancel: break
            case .group(let target):
                if store.tiles.contains(where: { $0.isFolder && $0.id == target }) { batchGroup(into: target) }
                else { batchGroup(into: nil, including: target) }
            case .move(let index):
                if folderID != nil { reorderBatchInFolder(at: index) }
                else { moveBatchToHome(at: index) }
            case .extract: batchExtract()
            }
            return
        }
        switch drag.drop {
        case .cancel: return
        case .group(let target):
            store.group(id, onto: target)
            if let destination = store.tiles.firstIndex(where: { $0.appIDs.contains(id) }) {
                homePage = destination / grid.pageSize
            }
        case .move(let position):
            if let folder = drag.folder { store.reorder(id, in: folder, to: position) }
            else { store.move(id, to: position) }
        case .extract:
            moveOut(id)
            return
        }
        reload()
    }

    func moveOut(_ appID: String) {
        guard let source = store.tiles.firstIndex(where: { $0.isFolder && $0.appIDs.contains(appID) }) else { return }
        closeFolder()
        store.extract(appID, to: source + 1)
        homePage = (source + 1) / grid.pageSize
        reload()
    }
}
