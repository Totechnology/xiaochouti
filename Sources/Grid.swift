import AppKit

func animate(_ duration: TimeInterval, changes: () -> Void, done: (() -> Void)? = nil) {
    NSAnimationContext.runAnimationGroup({ context in
        context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : duration
        context.timingFunction = CAMediaTimingFunction(name: .easeOut)
        changes()
    }, completionHandler: done)
}

/// Keep the same AppKit coordinates for every page. Only the icon layers are
/// translated. Non-current pages cannot receive clicks or accessibility focus.
private final class GridPage: FlippedView {
    var buttons: [IconButton] = []
    func place(at offset: Int) {
        isCurrent = offset == 0
        layer?.sublayerTransform = CATransform3DMakeTranslation(CGFloat(offset) * bounds.width, 0, 0)
    }
    var isCurrent = false {
        didSet {
            guard oldValue != isCurrent else { return }
            // AppKit flattens the non-accessible page container, so disable
            // the individual controls as well as filtering pointer hits.
            for button in buttons { button.setPageActive(isCurrent) }
        }
    }
    override func hitTest(_ point: NSPoint) -> NSView? {
        isCurrent ? super.hitTest(point) : nil
    }
}

final class Grid: FlippedView {
    private var pages: [Int: GridPage] = [:]
    private var warmupID = 0
    private var offset: CGFloat = 0
    private var interruptedOffset: CGFloat?
    private var previewState: (from: Int, to: Int)?
    private static let slideKey = "pageSlide"
    private let icons: IconSource
    private var apps: [String: AppEntry] = [:]
    private var maxIconSize: CGFloat = 172
    var globalTheme: GlassTheme = .current
    private(set) var columns = 7
    private(set) var rows = 5
    private(set) var page = 0
    private(set) var items: [Tile] = []
    var batchSelection: Set<String>? {
        didSet {
            guard batchSelection != oldValue else { return }
            for view in pages.values {
                for button in view.buttons { button.picked = batchSelection?.contains(button.tile.id) }
            }
        }
    }
    var selection: Int? { didSet {
        guard oldValue != selection else { return }
        for index in [oldValue, selection].compactMap({ $0 }) {
            guard let buttons = pages[index / pageSize]?.buttons, buttons.indices.contains(index % pageSize) else { continue }
            buttons[index % pageSize].selected = index == selection
        }
    }}
    var pageSize: Int { columns * rows }
    var pageCount: Int { max(1, (items.count + pageSize - 1) / pageSize) }
    var buttons: [IconButton] { pages[page]?.buttons ?? [] }
    func clearDragState() {
        clearPreviewOrder()
        for view in pages.values {
            for button in view.buttons where button.alphaValue != 1 { button.alphaValue = 1 }
        }
    }

    func refreshTheme(_ theme: GlassTheme) {
        globalTheme = theme
        for view in pages.values {
            for button in view.buttons where button.tile.isFolder {
                let effective = items.indices.contains(button.index) ? (items[button.index].color ?? theme.id) : (button.tile.color ?? theme.id)
                button.updateFolderTheme(GlassTheme.resolve(effective))
            }
        }
    }

    func updateFolderColor(_ id: String, to color: String?) {
        guard let idx = items.firstIndex(where: { $0.id == id && $0.isFolder }) else { return }
        items[idx].color = color
        let resolved = GlassTheme.resolve(color ?? globalTheme.id)
        if let button = pages[idx / pageSize]?.buttons.first(where: { $0.tile.id == id }) {
            button.updateFolderTheme(resolved)
        }
    }

    var iconSize: CGFloat {
        floor(min(maxIconSize, cellSize.width * 0.67, cellSize.height * 0.735, cellSize.height - 21))
    }
    private var cellSize: CGSize {
        .init(width: floor(min(bounds.width * 0.85 / CGFloat(columns), 1.61 * bounds.height / CGFloat(rows))),
              height: floor(bounds.height / CGFloat(rows)))
    }
    var startX: CGFloat { floor((bounds.width - CGFloat(columns) * cellSize.width) / 2) }
    var startY: CGFloat { floor((bounds.height - CGFloat(rows) * cellSize.height) / 2) }
    var rightMargin: CGFloat { max(0, bounds.width - (startX + CGFloat(columns) * cellSize.width)) }
    var onPress: ((IconButton, NSEvent) -> Void)?
    var onOpen: ((Tile) -> Void)?
    var onMenu: ((Tile, NSEvent) -> Void)?
    var onPage: ((Int,Int) -> Void)?

    init(icons: IconSource) {
        self.icons = icons
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }

    func populate(items: [Tile], apps: [String: AppEntry], columns: Int, rows: Int, page: Int,
                  maxIcon: CGFloat = 172, select: Int? = nil) {
        resetMotion()
        warmupID += 1
        pages.values.forEach { $0.removeFromSuperview() }
        pages.removeAll(keepingCapacity: true)
        self.items = items
        self.apps = apps
        self.columns = columns
        self.rows = rows
        self.page = max(0, min(page, pageCount - 1))
        maxIconSize = maxIcon
        selection = select
        ensurePage(self.page)
        onPage?(self.page,pageCount)
        scheduleWarmup()
    }

    private func container(_ number: Int) -> GridPage {
        if let existing = pages[number] { return existing }
        let view = GridPage(frame: bounds)
        view.wantsLayer = true
        view.layer?.masksToBounds = false
        view.layerContentsRedrawPolicy = .onSetNeedsDisplay
        pages[number] = view
        addSubview(view)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        view.place(at: number - page)
        CATransaction.commit()
        return view
    }

    private func cellRect(local: Int) -> NSRect {
        let cell = cellSize
        return NSRect(x: startX + CGFloat(local % columns) * cell.width,
                      y: startY + CGFloat(local / columns) * cell.height,
                      width: cell.width, height: cell.height)
    }

    private func appendButton(index i: Int, to view: GridPage, warm: Bool) {
        let local = i % pageSize
        let r = cellRect(local: local)
        let tile = items[i]
        let folderTheme = tile.isFolder ? GlassTheme.resolve(tile.color ?? globalTheme.id) : globalTheme
        var coverImage: NSImage?
        if let cover = tile.cover, cover.hasPrefix("app:"), let target = apps[String(cover.dropFirst(4))] {
            coverImage = icons.load(target)
        }
        let button = IconButton(tile: tile, index: i, frame: r, iconSize: iconSize, apps: apps, icons: icons,
                                folderTheme: folderTheme, coverImage: coverImage)
        button.setPageActive(view.isCurrent)
        button.onOpen = onOpen
        button.onPress = onPress
        button.onMenu = onMenu
        button.selected = selection == i
        button.picked = batchSelection?.contains(items[i].id)
        view.buttons.append(button)
        view.addSubview(button)
        // NSWorkspace icons are lazy. Prime the layer, including the text shadow,
        // in the same small idle slice rather than decoding on first exposure.
        if warm { button.displayIfNeeded() }
    }

    private func ensurePage(_ number: Int) {
        guard iconSize > 0, (0..<pageCount).contains(number) else { return }
        let view = container(number)
        let start = number * pageSize + view.buttons.count
        for i in start..<min(items.count, (number + 1) * pageSize) {
            appendButton(index: i, to: view, warm: false)
        }
    }

    // Cache at most three pages while idle. At either end warm the second
    // neighbour too, so two quick swipes do not have to wait for new icons.
    private var workingSet: [Int] {
        Array([page, page + 1, page - 1, page + 2, page - 2].filter { (0..<pageCount).contains($0) }.prefix(3))
    }

    private func scheduleWarmup() {
        warmupID += 1
        guard pageCount > 1 && iconSize > 0 else { return }
        let request = warmupID
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.012) { [weak self] in
            self?.warmNextSlice(request)
        }
    }

    private func warmNextSlice(_ request: Int) {
        guard request == warmupID, iconSize > 0 else { return }
        let needed = workingSet
        if interruptedOffset == nil && layer?.animation(forKey: Self.slideKey) == nil {
            for number in pages.keys.filter({ !needed.contains($0) }) {
                pages.removeValue(forKey: number)?.removeFromSuperview()
            }
        }
        let deadline = CACurrentMediaTime() + 0.0018
        for number in needed.dropFirst() {
            let view = container(number)
            let end = min(items.count, (number + 1) * pageSize)
            while number * pageSize + view.buttons.count < end {
                let index = number * pageSize + view.buttons.count
                autoreleasepool { appendButton(index: index, to: view, warm: true) }
                if CACurrentMediaTime() >= deadline {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.004) { [weak self] in
                        self?.warmNextSlice(request)
                    }
                    return
                }
            }
        }
        if pages.count > needed.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.warmNextSlice(request)
            }
        }
    }

    func locationIndex(at point: CGPoint) -> Int? {
        let cell = cellSize
        guard cell.width > 0, cell.height > 0 else { return nil }
        let col = Int(floor((point.x - startX) / cell.width))
        let row = Int(floor((point.y - startY) / cell.height))
        guard (0..<columns).contains(col), (0..<rows).contains(row) else { return nil }
        return page * pageSize + row * columns + col
    }

    /// Clamps a point inside a folder panel's padding to the closest slot on the current page.
    func nearestIndex(at point: CGPoint) -> Int? {
        let cell = cellSize
        guard cell.width > 0, cell.height > 0, !items.isEmpty else { return nil }
        let col = max(0, min(columns - 1, Int(floor((point.x - startX) / cell.width))))
        let row = max(0, min(rows - 1, Int(floor((point.y - startY) / cell.height))))
        return page * pageSize + row * columns + col
    }

    /// Smoothly translates neighboring buttons to preview a single-item reorder without relayout.
    func previewOrder(dragging from: Int, to target: Int) {
        let clampedTo = max(0, min(target, items.count - 1))
        if let state = previewState, state.from == from && state.to == clampedTo { return }
        previewState = (from, clampedTo)
        guard let pageButtons = pages[page]?.buttons else { return }
        let pageStart = page * pageSize
        let pageEnd = pageStart + pageSize - 1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for button in pageButtons {
            let idx = button.index
            guard idx != from else { continue }
            var displayIdx = idx
            if from < clampedTo && idx > from && idx <= clampedTo {
                displayIdx = idx - 1
            } else if from > clampedTo && idx >= clampedTo && idx < from {
                displayIdx = idx + 1
            }
            let shift: CGPoint
            if (pageStart...pageEnd).contains(displayIdx) {
                let origin = cellRect(local: idx - pageStart).origin
                let dest = cellRect(local: displayIdx - pageStart).origin
                shift = CGPoint(x: dest.x - origin.x, y: dest.y - origin.y)
            } else {
                // Moving across page boundary: nudge edge button subtly out of the way.
                let edgeDelta: CGFloat = displayIdx < pageStart ? -cellSize.width * 0.45 : cellSize.width * 0.45
                shift = CGPoint(x: edgeDelta, y: 0)
            }
            applyShift(shift, to: button)
        }
        CATransaction.commit()
    }

    func clearPreviewOrder() {
        guard previewState != nil else { return }
        previewState = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for view in pages.values {
            for button in view.buttons {
                applyShift(.zero, to: button)
            }
        }
        CATransaction.commit()
    }

    private func applyShift(_ shift: CGPoint, to button: IconButton) {
        guard let layer = button.layer else { return }
        let target = CATransform3DMakeTranslation(shift.x, shift.y, 0)
        if !Motion.enabled {
            layer.removeAnimation(forKey: "dragShift")
            layer.transform = target
            return
        }
        let current = layer.presentation()?.transform ?? layer.transform
        let same = abs(current.m41 - target.m41) < 0.5 && abs(current.m42 - target.m42) < 0.5
        if same && layer.animation(forKey: "dragShift") == nil { return }
        layer.transform = target
        let springX = CASpringAnimation(keyPath: "transform.translation.x")
        springX.fromValue = current.m41
        springX.toValue = target.m41
        springX.mass = 0.85
        springX.stiffness = 380
        springX.damping = 29

        let springY = CASpringAnimation(keyPath: "transform.translation.y")
        springY.fromValue = current.m42
        springY.toValue = target.m42
        springY.mass = 0.85
        springY.stiffness = 380
        springY.damping = 29

        let group = CAAnimationGroup()
        group.animations = [springX, springY]
        group.duration = max(springX.settlingDuration, springY.settlingDuration)
        group.isRemovedOnCompletion = true
        layer.add(group, forKey: "dragShift")
    }

    private func translation(_ x: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.sublayerTransform = CATransform3DMakeTranslation(x, 0, 0)
        CATransaction.commit()
    }

    /// Interrupt a settling slide at its visible position, even on rapid reversals.
    private func capturePosition() -> CGFloat {
        guard let layer, layer.animation(forKey: Self.slideKey) != nil else { return offset }
        let x = layer.presentation()?.sublayerTransform.m41 ?? offset
        layer.removeAnimation(forKey: Self.slideKey)
        return x
    }

    func resetMotion() {
        layer?.removeAnimation(forKey: Self.slideKey)
        interruptedOffset = nil
        offset = 0
        translation(0)
    }

    private func rubberBand(_ distance: CGFloat, limit: CGFloat) -> CGFloat {
        let c: CGFloat = 0.55
        let d = abs(distance)
        guard limit > 0 else { return 0 }
        return (distance < 0 ? -1 : 1) * (1 - 1 / (d * c / limit + 1)) * limit
    }

    func track(_ amount: CGFloat) {
        if interruptedOffset == nil {
            guard Motion.enabled else { return }
            interruptedOffset = capturePosition()
        }
        let proposed = min(bounds.width, max(-bounds.width, amount + (interruptedOffset ?? 0)))
        let target = page + (proposed < 0 ? 1 : -1)
        let next = (0..<pageCount).contains(target)
            ? proposed
            : rubberBand(proposed, limit: bounds.width * 0.28)
        guard next != offset else { return }
        if (0..<pageCount).contains(target), offset == 0 || (offset < 0) != (next < 0) {
            ensurePage(target)
        }
        offset = next
        translation(offset)
    }

    private func settle(from distance: CGFloat, velocity: CGFloat = 0, stiffness: CGFloat = 270, damping: CGFloat = 26) {
        resetMotion()
        guard Motion.enabled, abs(distance) > 0.5 || abs(velocity) > 20, let layer else { return }
        let spring = CASpringAnimation(keyPath: "sublayerTransform.translation.x")
        spring.fromValue = distance
        spring.toValue = 0
        spring.mass = 1
        spring.stiffness = stiffness
        spring.damping = damping
        let travel = -distance
        if abs(travel) > 1 {
            spring.initialVelocity = max(-18, min(18, velocity / travel))
        }
        spring.duration = spring.settlingDuration
        spring.isRemovedOnCompletion = true
        layer.add(spring, forKey: Self.slideKey)
    }

    /// Subtle elastic impulse when pressing past the first or last page.
    func bump(direction: Int) {
        guard Motion.enabled, interruptedOffset == nil else { return }
        let sign: CGFloat = direction < 0 ? 1 : -1
        settle(from: sign * 24, velocity: sign * 170, stiffness: 360, damping: 22)
    }

    func go(to requested: Int, velocity: CGFloat = 0) {
        let target = max(0,min(requested, pageCount - 1))
        if target == page {
            if interruptedOffset != nil { snapBack(velocity: velocity) }
            else if requested != page && pageCount > 1 { bump(direction: requested < 0 ? -1 : 1) }
            return
        }
        let delta = target - page
        let distance = capturePosition() + CGFloat(delta) * bounds.width
        ensurePage(target)
        page = target
        selection = nil
        // All pages share the same hit-test coordinates. Only the current page
        // accepts input. Rebase their layers without invalidating the icon views.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (number,view) in pages {
            view.place(at: number - page)
        }
        if abs(delta) == 1 {
            settle(from: distance, velocity: velocity, stiffness: 270, damping: 26)
        } else {
            resetMotion()
            if Motion.enabled, let incoming = pages[page]?.layer {
                let spring = CASpringAnimation(keyPath: "transform.translation.x")
                spring.fromValue = delta > 0 ? 110 : -110
                spring.toValue = 0
                spring.mass = 1
                spring.stiffness = 300
                spring.damping = 27
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0.25
                fade.toValue = 1
                fade.duration = 0.18
                let group = CAAnimationGroup()
                group.animations = [spring, fade]
                group.duration = spring.settlingDuration
                group.isRemovedOnCompletion = true
                incoming.add(group, forKey: "drawerTransition")
            }
        }
        CATransaction.commit()
        onPage?(page,pageCount)
        scheduleWarmup()
    }

    func snapBack(velocity: CGFloat = 0) {
        guard interruptedOffset != nil || offset != 0 else { return }
        settle(from: offset, velocity: velocity, stiffness: 330, damping: 25)
    }
}

/// Trackpads stream a gesture followed by momentum. Commit only once per gesture.
final class SwipeTracker {
    private var distance: CGFloat = 0
    private var axisX: Bool?
    private var pending = CGPoint.zero
    private var lastWheel: TimeInterval = 0
    private var lastDirection = 0
    private var lastMovement: TimeInterval = 0
    private var speed: CGFloat = 0
    private weak var trackingGrid: Grid?

    func cancel() {
        trackingGrid?.snapBack()
        trackingGrid = nil
        distance = 0
        speed = 0
        axisX = nil
        pending = .zero
        lastMovement = 0
    }
    func scroll(_ event: NSEvent, grid: Grid) {
        guard event.momentumPhase.isEmpty, !event.phase.contains(.mayBegin), grid.pageCount > 1 else { return }
        let dx = event.scrollingDeltaX, dy = event.scrollingDeltaY
        if !event.hasPreciseScrollingDeltas || event.phase.isEmpty {
            let delta = abs(dx) > abs(dy) ? dx : dy
            let direction = delta < 0 ? 1 : -1
            guard abs(delta) >= 0.1, direction != lastDirection || event.timestamp - lastWheel > 0.185 else { return }
            lastWheel = event.timestamp
            lastDirection = direction
            grid.go(to: grid.page + direction)
            return
        }
        if event.phase.contains(.began) || trackingGrid !== grid {
            cancel()
            trackingGrid = grid
        }
        var delta: CGFloat = 0
        if let axisX {
            delta = axisX ? dx : dy
        } else {
            // Ignore initial sub-point jitter before locking the gesture axis.
            pending.x += dx
            pending.y += dy
            if max(abs(pending.x),abs(pending.y)) >= 2 {
                axisX = abs(pending.x) >= abs(pending.y)
                delta = axisX == true ? pending.x : pending.y
            }
        }
        if delta != 0 {
            distance += delta
            let elapsed = lastMovement == 0 ? 1.0 / 60 : max(0.004, event.timestamp - lastMovement)
            speed = delta / CGFloat(elapsed)
            lastMovement = event.timestamp
            grid.track(distance * 1.75)
        }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            let recent = event.timestamp - lastMovement < 0.09
            let velocity = recent ? speed * 1.75 : 0
            let flick = abs(distance) > 16 && abs(speed) > 220 && speed * distance > 0 && recent
            let commit = abs(distance) > min(95,grid.bounds.width * 0.08) || flick
            if commit && !event.phase.contains(.cancelled) {
                grid.go(to: grid.page + (distance < 0 ? 1 : -1), velocity: velocity)
            } else { grid.snapBack(velocity: velocity) }
            trackingGrid = nil
            cancel()
        }
    }
}
