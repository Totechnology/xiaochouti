import AppKit

/// During a closing animation the underlying controls should work immediately.
class FolderSurface: FlippedView {
    var closing = false
    override func hitTest(_ point: NSPoint) -> NSView? { closing ? nil : super.hitTest(point) }
}

enum Motion {
    static var enabled: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static let entry: CFTimeInterval = 0.32
    static let exit: CFTimeInterval = 0.19

    /// Scale about the visual center, compensating for AppKit's layer anchor.
    static func transform(_ layer: CALayer, scale: CGFloat, delta: CGPoint = .zero) -> CATransform3D {
        let dx = (0.5 - layer.anchorPoint.x) * layer.bounds.width
        let dy = (0.5 - layer.anchorPoint.y) * layer.bounds.height
        var t = CATransform3DMakeScale(scale, scale, 1)
        t.m41 = (1 - scale) * dx + delta.x
        t.m42 = (1 - scale) * dy + delta.y
        return t
    }

    static func show(_ view: NSView, scale: CGFloat, delta: CGPoint = .zero,
                     duration: CFTimeInterval = entry, opening: Bool = true, fade: Bool = true) {
        guard let layer = view.layer else { return }
        guard enabled else { reset(view); return }
        let zoom = CABasicAnimation(keyPath: "transform")
        let other = transform(layer, scale: scale, delta: delta)
        let live = layer.animation(forKey: "drawerTransition") != nil ? layer.presentation() : nil
        zoom.fromValue = NSValue(caTransform3D: live?.transform ?? (opening ? other : CATransform3DIdentity))
        zoom.toValue = NSValue(caTransform3D: opening ? CATransform3DIdentity : other)
        zoom.duration = duration
        zoom.timingFunction = opening
            ? CAMediaTimingFunction(controlPoints: 0.16, 0.82, 0.22, 1)
            : CAMediaTimingFunction(controlPoints: 0.40, 0, 0.70, 0.4)
        let group = CAAnimationGroup()
        group.duration = duration
        group.animations = [zoom]
        if fade {
            let opacity = CABasicAnimation(keyPath: "opacity")
            opacity.fromValue = live?.opacity ?? (opening ? Float(0) : Float(1))
            opacity.toValue = opening ? 1 : 0
            opacity.timingFunction = CAMediaTimingFunction(name: opening ? .easeOut : .easeIn)
            opacity.duration = duration * (opening ? 0.65 : 1)
            opacity.fillMode = .forwards
            opacity.isRemovedOnCompletion = false
            group.animations?.append(opacity)
        }
        group.isRemovedOnCompletion = opening
        group.fillMode = .both
        layer.add(group, forKey: "drawerTransition")
    }

    static func reset(_ view: NSView) { view.layer?.removeAnimation(forKey: "drawerTransition") }
}

extension LauncherView {
    func presentGrid() {
        Motion.show(grid, scale: 1.13)
        Motion.show(dots, scale: 1, delta: CGPoint(x: 0, y: 15))
    }

    func animateEntrance() {
        if !catalog.isEmpty { presentGrid() }
        else { awaitingFirstPage = true }
        for view in [search, preferences, closeButton, batch.entry, organizeButton] as [NSView] {
            Motion.show(view, scale: 0.97, delta: CGPoint(x: 0, y: -15), duration: 0.30)
        }
    }

    func animateExit() {
        if folderID != nil { animateFolder(open: false) }
        Motion.show(grid, scale: 1.11, duration: Motion.exit, opening: false, fade: false)
    }

    func resetTransitions() {
        awaitingFirstPage = false
        folderAnimationID += 1
        [grid, dots, search, preferences, closeButton, batch.entry, organizeButton, shade, panel].forEach(Motion.reset)
        panel.isHidden = true
        shade.isHidden = true
        panel.closing = false
        shade.closing = false
    }

    func animateFolder(open: Bool, animated: Bool = true) {
        folderAnimationID += 1
        let number = folderAnimationID
        panel.closing = !open
        shade.closing = !open
        if open {
            panel.isHidden = false
            shade.isHidden = false
            panel.layoutSubtreeIfNeeded()
        }
        guard animated && Motion.enabled else {
            Motion.reset(panel)
            Motion.reset(shade)
            panel.isHidden = !open
            shade.isHidden = !open
            return
        }
        // The folder expands out of the icon and returns to the same spot.
        var delta = CGPoint.zero
        if let source = grid.buttons.first(where: { $0.tile.id == folderID }) {
            let rect = source.convert(source.iconFrame, to: self)
            delta = CGPoint(x: (rect.midX - panel.frame.midX) * 0.78, y: (rect.midY - panel.frame.midY) * 0.78)
            if layer?.isGeometryFlipped != isFlipped { delta.y *= -1 }
        }
        let duration = open ? 0.34 : 0.22
        if !open {
            // Kept-on-completion layers must also be retired in an offscreen window.
            DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.015) { [weak self] in
                guard let self, number == self.folderAnimationID else { return }
                self.panel.isHidden = true
                self.shade.isHidden = true
                Motion.reset(self.panel)
                Motion.reset(self.shade)
            }
        }
        Motion.show(panel, scale: 0.24, delta: delta, duration: duration, opening: open)
        Motion.show(shade, scale: 1, duration: duration, opening: open)
    }
}
