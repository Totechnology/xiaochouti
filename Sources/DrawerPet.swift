import AppKit

/// Non-interactive frosted glass speech bubble floating beside the pet.
final class PetSpeechBubble: FlippedView {
    private let glass = NSVisualEffectView()
    private let chrome = FlippedView()
    private let bgLayer = CAGradientLayer()
    private let rimLayer = CAGradientLayer()
    private let rimMask = CAShapeLayer()
    private let badge = NSTextField(labelWithString: "")
    private let body = NSTextField(wrappingLabelWithString: "")
    private var theme: GlassTheme = .aurora
    private var hideTimer: Timer?
    private var tailAnchorY: CGFloat = 0.5
    private var lastBounds = CGSize.zero

    var pinnedByHover = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.36
        layer?.shadowRadius = 14
        layer?.shadowOffset = CGSize(width: 0, height: -4)
        alphaValue = 0
        isHidden = true

        glass.blendingMode = .withinWindow
        glass.material = .fullScreenUI
        glass.state = .active
        glass.alphaValue = 1.0
        glass.wantsLayer = true
        addSubview(glass)

        chrome.wantsLayer = true
        chrome.layer?.masksToBounds = false
        addSubview(chrome)

        bgLayer.startPoint = CGPoint(x: 0, y: 0)
        bgLayer.endPoint = CGPoint(x: 1, y: 1)
        bgLayer.masksToBounds = true
        chrome.layer?.addSublayer(bgLayer)

        rimLayer.startPoint = CGPoint(x: 0, y: 0)
        rimLayer.endPoint = CGPoint(x: 1, y: 1)
        rimMask.fillColor = nil
        rimMask.strokeColor = NSColor.white.cgColor
        rimMask.lineWidth = 1.2
        rimLayer.mask = rimMask
        chrome.layer?.addSublayer(rimLayer)

        badge.font = .systemFont(ofSize: 10.5, weight: .semibold)
        badge.lineBreakMode = .byTruncatingTail
        badge.maximumNumberOfLines = 1
        addSubview(badge)

        body.font = .systemFont(ofSize: 12.5, weight: .medium)
        body.textColor = .white.withAlphaComponent(0.96)
        body.lineBreakMode = .byWordWrapping
        body.maximumNumberOfLines = 3
        addSubview(body)

        apply(theme: .current)
    }

    required init?(coder: NSCoder) { fatalError() }

    // Clicks pass straight through so icons beneath a temporary bubble remain clickable.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func apply(theme: GlassTheme) {
        self.theme = theme
        badge.textColor = theme.accent
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bgLayer.colors = [
            theme.accent.withAlphaComponent(0.22).cgColor,
            theme.tint.withAlphaComponent(0.76).cgColor,
            theme.tintDeep.withAlphaComponent(0.86).cgColor
        ]
        rimLayer.colors = [
            NSColor.white.withAlphaComponent(0.72).cgColor,
            theme.accent.withAlphaComponent(0.50).cgColor,
            NSColor.white.withAlphaComponent(0.24).cgColor
        ]
        CATransaction.commit()
    }

    func show(text: String, status: String?, anchorRightX: CGFloat, anchorMidY: CGFloat, maxWidth: CGFloat, autoHide: TimeInterval = 6.5) {
        badge.stringValue = status ?? ""
        badge.isHidden = status == nil || status?.isEmpty == true
        body.stringValue = text

        let horizontalPad: CGFloat = 13
        let tailWidth: CGFloat = 7
        let innerMaxW = max(116, maxWidth - horizontalPad * 2 - tailWidth)
        let textBounds = (text as NSString).boundingRect(
            with: NSSize(width: innerMaxW, height: 120),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: body.font ?? NSFont.systemFont(ofSize: 12.5, weight: .medium)]
        )
        let badgeW = badge.isHidden ? 0 : ceil(badge.intrinsicContentSize.width)
        let contentW = min(innerMaxW, max(ceil(textBounds.width) + 2, badgeW))
        let bodyH = max(18, ceil(textBounds.height) + 2)
        let badgeH: CGFloat = badge.isHidden ? 0 : 15
        let spacing: CGFloat = badge.isHidden ? 0 : 3
        let topPad: CGFloat = 9
        let bottomPad: CGFloat = 9
        let totalW = contentW + horizontalPad * 2 + tailWidth
        let totalH = topPad + badgeH + spacing + bodyH + bottomPad

        let y = max(12, anchorMidY - totalH * 0.5)
        tailAnchorY = max(16, min(totalH - 16, anchorMidY - y))
        frame = CGRect(x: round(anchorRightX - totalW), y: round(y), width: round(totalW), height: round(totalH))
        badge.frame = CGRect(x: horizontalPad, y: topPad, width: contentW, height: badgeH)
        body.frame = CGRect(x: horizontalPad, y: topPad + badgeH + spacing, width: contentW, height: bodyH)
        lastBounds = .zero
        needsLayout = true
        layoutSubtreeIfNeeded()

        hideTimer?.invalidate()
        let wasHidden = isHidden || alphaValue < 0.05
        isHidden = false
        if Motion.enabled {
            if wasHidden {
                alphaValue = 0
                Motion.show(self, scale: 0.92, delta: CGPoint(x: 10, y: 0), duration: 0.24, opening: true, fade: false)
            } else {
                Motion.show(self, scale: 0.96, duration: 0.16, fade: false)
            }
            animate(0.18) { animator().alphaValue = 1 }
        } else {
            alphaValue = 1
        }
        scheduleHide(after: autoHide)
    }

    func scheduleHide(after delay: TimeInterval = 5.5) {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.pinnedByHover {
                self.scheduleHide(after: 2.5)
                return
            }
            self.dismiss(animated: true)
        }
    }

    func dismiss(animated: Bool = true) {
        hideTimer?.invalidate()
        hideTimer = nil
        guard !isHidden else { return }
        if animated && Motion.enabled {
            animate(0.24, changes: { animator().alphaValue = 0 }, done: { [weak self] in
                guard let self, self.alphaValue < 0.02 else { return }
                self.isHidden = true
            })
        } else {
            alphaValue = 0
            isHidden = true
        }
    }

    private func bubblePath(in rect: CGRect, tailW: CGFloat, radius: CGFloat) -> CGPath {
        let bodyRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width - tailW, height: rect.height)
        let r = min(radius, min(bodyRect.width, bodyRect.height) / 2)
        let path = CGMutablePath()
        let ty = max(bodyRect.minY + r + 5, min(bodyRect.maxY - r - 5, tailAnchorY))
        path.move(to: CGPoint(x: bodyRect.minX + r, y: bodyRect.minY))
        path.addLine(to: CGPoint(x: bodyRect.maxX - r, y: bodyRect.minY))
        path.addArc(tangent1End: CGPoint(x: bodyRect.maxX, y: bodyRect.minY),
                    tangent2End: CGPoint(x: bodyRect.maxX, y: bodyRect.minY + r), radius: r)
        path.addLine(to: CGPoint(x: bodyRect.maxX, y: ty - 6))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: ty), control: CGPoint(x: bodyRect.maxX + tailW * 0.55, y: ty - 1))
        path.addQuadCurve(to: CGPoint(x: bodyRect.maxX, y: ty + 6), control: CGPoint(x: bodyRect.maxX + tailW * 0.55, y: ty + 1))
        path.addLine(to: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY - r))
        path.addArc(tangent1End: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY),
                    tangent2End: CGPoint(x: bodyRect.maxX - r, y: bodyRect.maxY), radius: r)
        path.addLine(to: CGPoint(x: bodyRect.minX + r, y: bodyRect.maxY))
        path.addArc(tangent1End: CGPoint(x: bodyRect.minX, y: bodyRect.maxY),
                    tangent2End: CGPoint(x: bodyRect.minX, y: bodyRect.maxY - r), radius: r)
        path.addLine(to: CGPoint(x: bodyRect.minX, y: bodyRect.minY + r))
        path.addArc(tangent1End: CGPoint(x: bodyRect.minX, y: bodyRect.minY),
                    tangent2End: CGPoint(x: bodyRect.minX + r, y: bodyRect.minY), radius: r)
        path.closeSubpath()
        return path
    }

    override func layout() {
        super.layout()
        guard bounds.size != lastBounds, bounds.width > 16, bounds.height > 16 else { return }
        lastBounds = bounds.size
        glass.frame = bounds
        chrome.frame = bounds
        let path = bubblePath(in: bounds, tailW: 7, radius: 14)
        let maskImage = NSImage(size: bounds.size, flipped: true) { [weak self] _ in
            guard let self, let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.addPath(self.bubblePath(in: self.bounds, tailW: 7, radius: 14))
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillPath()
            return true
        }
        glass.maskImage = maskImage
        let bgMask = CAShapeLayer()
        bgMask.path = path
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bgLayer.frame = bounds
        bgLayer.mask = bgMask
        rimLayer.frame = bounds
        rimMask.path = bubblePath(in: bounds.insetBy(dx: 0.6, dy: 0.6), tailW: 7, radius: 13.4)
        layer?.shadowPath = path
        CATransaction.commit()
    }
}

/// Interactive frosted-glass cyber-cat pet sitting in a mini drawer ledge on the right margin.
final class DrawerPetView: FlippedView {
    enum Mood {
        case idle, blink, eating, full, happy, surprised, dizzy
    }

    let store: PetStateStore
    let bubble = PetSpeechBubble()
    var onHideRequested: (() -> Void)?

    private let sprite = PetSpriteView()
    private var theme: GlassTheme = .aurora
    private var tracking: NSTrackingArea?
    private var blinkTimer: Timer?
    private var moodTimer: Timer?
    private var tapTimes: [TimeInterval] = []
    private var ambientRunning = false

    override init(frame: NSRect) {
        self.store = PetStateStore()
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        sprite.wantsLayer = true
        addSubview(sprite)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityHelp("点按互动，双击逗它跳一下")
        updateAccessibility()
        apply(theme: .current)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        guard bounds.size != sprite.bounds.size else { syncSpriteAnchor(); return }
        sprite.frame = bounds
        syncSpriteAnchor()
    }

    func apply(theme: GlassTheme) {
        self.theme = theme
        sprite.theme = theme
        sprite.needsDisplay = true
        bubble.apply(theme: theme)
    }

    func positionBubble(in containerBounds: CGRect, rightMargin: CGFloat) {
        guard !bubble.isHidden, let text = currentBubbleText else { return }
        let maxW = min(220, max(156, rightMargin + 104))
        bubble.show(text: text, status: currentBubbleStatus,
                    anchorRightX: frame.minX - 4,
                    anchorMidY: frame.midY - 8,
                    maxWidth: maxW, autoHide: 6.0)
    }

    private var currentBubbleText: String?
    private var currentBubbleStatus: String?

    private func showSpeech(_ text: String, status: String?, autoHide: TimeInterval = 6.5) {
        currentBubbleText = text
        currentBubbleStatus = status
        guard let superview, !isHidden else { return }
        let rightMargin = max(0, superview.bounds.width - frame.minX)
        let maxW = min(220, max(156, rightMargin + 104))
        let anchorMidY = max(60, min(superview.bounds.height - 60, frame.midY - 10))
        bubble.show(text: text, status: status, anchorRightX: frame.minX - 4,
                    anchorMidY: anchorMidY, maxWidth: maxW, autoHide: autoHide)
    }

    private func updateAccessibility() {
        let status = store.isFull
            ? "今日已吃饱 \(store.fedCount)/\(PetStateStore.dailyGoal)"
            : "今日已喂 \(store.fedCount)/\(PetStateStore.dailyGoal)"
        setAccessibilityLabel("抽屉小宠物，\(status)")
        toolTip = "点按互动 · 双击跳一下 · \(status)"
    }

    /// Called once when the user genuinely opens the launcher.
    func onDrawerOpened(showGreeting: Bool = true) {
        let result = store.recordOpen()
        sprite.fedCount = store.fedCount
        sprite.isFull = store.isFull
        sprite.needsDisplay = true
        updateAccessibility()
        startAmbient()

        guard showGreeting, !isHidden else { return }
        let status: String
        if result.justFull {
            status = "吃饱啦 · \(result.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.full, duration: 2.8)
            playFeedAnimation(celebrate: true)
        } else if result.fed {
            status = "投喂 +\(1) · \(result.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.eating, duration: 2.0)
            playFeedAnimation(celebrate: false)
        } else {
            status = "今日已吃饱 · \(result.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.full, duration: 2.0)
            bounce(height: 6, squash: 0.94)
        }
        showSpeech(result.quote, status: status, autoHide: 7.0)
    }

    func startAmbient() {
        guard !ambientRunning, !isHidden else { return }
        ambientRunning = true
        sprite.fedCount = store.fedCount
        sprite.isFull = store.isFull
        if Motion.enabled, let layer = sprite.layer {
            syncSpriteAnchor()
            let breathe = CABasicAnimation(keyPath: "transform.scale.y")
            breathe.fromValue = 1.0
            breathe.toValue = 1.032
            breathe.duration = 2.6
            breathe.autoreverses = true
            breathe.repeatCount = .infinity
            breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(breathe, forKey: "petBreathe")
        }
        scheduleBlink()
    }

    func stopAmbient() {
        ambientRunning = false
        blinkTimer?.invalidate()
        blinkTimer = nil
        moodTimer?.invalidate()
        moodTimer = nil
        sprite.layer?.removeAnimation(forKey: "petBreathe")
        sprite.layer?.removeAnimation(forKey: "petBounce")
        sprite.layer?.removeAnimation(forKey: "petWobble")
        sprite.mood = .idle
        sprite.pupilOffset = .zero
        sprite.needsDisplay = true
        bubble.dismiss(animated: false)
    }

    private func scheduleBlink() {
        blinkTimer?.invalidate()
        guard ambientRunning else { return }
        let wait = Double.random(in: 3.1...5.8)
        blinkTimer = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in
            guard let self, self.ambientRunning else { return }
            if self.sprite.mood == .idle {
                self.sprite.mood = .blink
                self.sprite.needsDisplay = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                    guard let self, self.sprite.mood == .blink else { return }
                    self.sprite.mood = .idle
                    self.sprite.needsDisplay = true
                }
            }
            self.scheduleBlink()
        }
    }

    private func setMood(_ mood: Mood, duration: TimeInterval) {
        moodTimer?.invalidate()
        sprite.mood = mood
        sprite.needsDisplay = true
        moodTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.sprite.mood = .idle
            self.sprite.needsDisplay = true
        }
    }

    private func syncSpriteAnchor() {
        guard let layer = sprite.layer else { return }
        // In AppKit flipped views, y = 1 is the bottom drawer edge; keep the base planted while breathing/squashing.
        let bottomY: CGFloat = layer.isGeometryFlipped ? 1.0 : 0.0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.anchorPoint = CGPoint(x: 0.5, y: bottomY)
        layer.position = CGPoint(x: bounds.midX, y: layer.isGeometryFlipped ? bounds.height : 0)
        CATransaction.commit()
    }

    private func bounce(height: CGFloat, squash: CGFloat) {
        guard Motion.enabled, let layer = sprite.layer else { return }
        syncSpriteAnchor()
        let yAnim = CASpringAnimation(keyPath: "transform.translation.y")
        yAnim.fromValue = -height
        yAnim.toValue = 0
        yAnim.mass = 0.85
        yAnim.stiffness = 340
        yAnim.damping = 14
        yAnim.duration = yAnim.settlingDuration

        let sx = CASpringAnimation(keyPath: "transform.scale.x")
        sx.fromValue = 1 / squash
        sx.toValue = 1
        sx.mass = 0.8
        sx.stiffness = 360
        sx.damping = 15
        sx.duration = sx.settlingDuration

        let sy = CASpringAnimation(keyPath: "transform.scale.y")
        sy.fromValue = squash
        sy.toValue = 1
        sy.mass = 0.8
        sy.stiffness = 360
        sy.damping = 15
        sy.duration = sy.settlingDuration

        let group = CAAnimationGroup()
        group.animations = [yAnim, sx, sy]
        group.duration = max(yAnim.duration, sx.duration)
        layer.add(group, forKey: "petBounce")
    }

    private func wobble() {
        guard Motion.enabled, let layer = sprite.layer else { return }
        syncSpriteAnchor()
        let anim = CASpringAnimation(keyPath: "transform.rotation.z")
        anim.fromValue = 0.16
        anim.toValue = 0
        anim.mass = 0.7
        anim.stiffness = 460
        anim.damping = 10
        anim.duration = anim.settlingDuration
        layer.add(anim, forKey: "petWobble")
    }

    private func spawnParticles(count: Int, symbolColor: NSColor, heart: Bool = false) {
        guard Motion.enabled, let host = layer else { return }
        for i in 0..<count {
            let dot = CATextLayer()
            dot.contentsScale = window?.backingScaleFactor ?? 2
            dot.string = heart ? "♥" : (i.isMultiple(of: 2) ? "✦" : "·")
            dot.fontSize = heart ? 12 : (i.isMultiple(of: 2) ? 11 : 14)
            dot.alignmentMode = .center
            dot.foregroundColor = symbolColor.cgColor
            let spread = CGFloat(i) - CGFloat(count - 1) / 2
            let start = CGPoint(x: bounds.midX + spread * 9, y: bounds.height * 0.42)
            dot.frame = CGRect(x: start.x - 8, y: start.y - 8, width: 16, height: 16)
            host.addSublayer(dot)

            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = start
            move.toValue = CGPoint(x: start.x + spread * 14 + CGFloat.random(in: -5...5),
                                   y: start.y - CGFloat.random(in: 24...44))
            move.duration = 0.72
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)

            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 0]
            fade.keyTimes = [0, 0.25, 1]
            fade.duration = 0.72

            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 0.6
            scale.toValue = heart ? 1.15 : 1.0
            scale.duration = 0.72

            let group = CAAnimationGroup()
            group.animations = [move, fade, scale]
            group.duration = 0.72
            group.isRemovedOnCompletion = true
            dot.add(group, forKey: "burst")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.76) {
                dot.removeFromSuperlayer()
            }
        }
    }

    private func playFeedAnimation(celebrate: Bool) {
        guard Motion.enabled, let host = layer else { return }
        let treat = CAShapeLayer()
        let r: CGFloat = 5.5
        treat.path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
        treat.fillColor = theme.accent.cgColor
        treat.strokeColor = NSColor.white.withAlphaComponent(0.9).cgColor
        treat.lineWidth = 1.2
        let p0 = CGPoint(x: bounds.midX - 18, y: 6)
        let p1 = CGPoint(x: bounds.midX - 4, y: -12)
        let p2 = CGPoint(x: bounds.midX, y: bounds.height * 0.56)
        treat.position = p0
        host.addSublayer(treat)

        let arc = CGMutablePath()
        arc.move(to: p0)
        arc.addQuadCurve(to: p2, control: p1)
        let flight = CAKeyframeAnimation(keyPath: "position")
        flight.path = arc
        flight.duration = 0.36
        flight.timingFunction = CAMediaTimingFunction(name: .easeIn)
        treat.add(flight, forKey: "treatFlight")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { [weak self] in
            treat.removeFromSuperlayer()
            guard let self else { return }
            self.bounce(height: celebrate ? 18 : 8, squash: celebrate ? 0.84 : 0.90)
            self.spawnParticles(count: celebrate ? 6 : 3, symbolColor: self.theme.accent, heart: celebrate)
        }
    }

    private func triggerInteraction(at localPoint: CGPoint, isDoubleClick: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        tapTimes.removeAll { now - $0 > 1.1 }
        tapTimes.append(now)
        let quote = store.interact()
        updateAccessibility()

        let status: String
        if isDoubleClick {
            status = "蹦高高 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.happy, duration: 1.8)
            bounce(height: 22, squash: 0.82)
            spawnParticles(count: 5, symbolColor: theme.accent)
        } else if tapTimes.count >= 3 {
            tapTimes.removeAll()
            status = "头晕啦 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.dizzy, duration: 1.7)
            wobble()
            spawnParticles(count: 4, symbolColor: NSColor(srgbRed: 1, green: 0.82, blue: 0.42, alpha: 1))
        } else if localPoint.y > bounds.height * 0.72 {
            // Clicked the mini drawer food tray.
            status = store.isFull
                ? "吃得饱饱的 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
                : "今日投喂 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(store.isFull ? .full : .eating, duration: 1.5)
            wobble()
            spawnParticles(count: 2, symbolColor: theme.accent)
        } else if localPoint.y < bounds.height * 0.48 {
            // Petting the head.
            status = "摸摸头 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.happy, duration: 1.6)
            bounce(height: 4, squash: 0.89)
            spawnParticles(count: 3, symbolColor: NSColor(srgbRed: 1, green: 0.52, blue: 0.72, alpha: 1), heart: true)
        } else {
            // Poking the belly.
            status = "戳肚子 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            setMood(.surprised, duration: 1.1)
            bounce(height: 11, squash: 0.86)
            spawnParticles(count: 3, symbolColor: theme.accent)
        }
        showSpeech(quote, status: status, autoHide: 6.5)
    }

    override func accessibilityPerformPress() -> Bool {
        triggerInteraction(at: CGPoint(x: bounds.midX, y: bounds.height * 0.35), isDoubleClick: false)
        return true
    }

    // MARK: - v1.6 Organizer & Layout interactions

    /// 整理前探头搭话：提示会先备份（若开启）。
    func notifyOrganizePrompt(backup: Bool) {
        guard !isHidden else { return }
        setMood(.surprised, duration: 2.0)
        bounce(height: 10, squash: 0.88)
        showSpeech(backup ? "你的应用有点多哦，要不要我帮你收拾一下抽屉？整理前我会先备份好～" : "交给我吧！整理好以后按 ⌘Z 也能随时变回去哦。",
                   status: "帮你收拾抽屉", autoHide: 7.0)
    }

    /// 整理完成：鼓掌欢呼 + 爱心星星。
    func notifyOrganizeCelebration(folders: Int, apps: Int) {
        guard !isHidden else { return }
        setMood(.happy, duration: 3.6)
        clap()
        spawnParticles(count: 7, symbolColor: theme.accent, heart: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
            guard let self else { return }
            self.spawnParticles(count: 5, symbolColor: self.theme.accent, heart: false)
        }
        let detail = apps > 0 ? "\(folders) 个分类夹 · \(apps) 个应用" : "分类整理完成"
        showSpeech("收拾得整整齐齐，舒服了～ 不满意就按 ⌘Z 撤回。", status: detail, autoHide: 8.0)
    }

    func notifyUndoFeedback(undone: Bool) {
        guard !isHidden else { return }
        setMood(undone ? .happy : .idle, duration: 1.6)
        bounce(height: undone ? 8 : 3, squash: 0.92)
        let lines = undone
            ? ["变回去啦，再试一次？", "橡皮擦擦好了～", "时间倒流一点点 ✨"]
            : ["没有可以撤销的操作啦"]
        showSpeech(lines.randomElement() ?? lines[0], status: undone ? "已撤销" : "无法撤销", autoHide: 3.6)
    }

    func notifyNewApps(names: [String], count: Int) {
        guard !isHidden, count > 0 else { return }
        setMood(.surprised, duration: 2.6)
        bounce(height: 13, squash: 0.87)
        spawnParticles(count: 4, symbolColor: theme.accent, heart: true)
        let text: String
        if count == 1, let first = names.first {
            text = "今天又装了新应用呀！「\(first)」已经放进抽屉末尾啦。"
        } else if let first = names.first {
            text = "发现 \(count) 个新应用（比如「\(first)」），都排在后面几页啦，要帮你整理一下吗？"
        } else {
            text = "发现新应用啦，都排在抽屉后面几页～"
        }
        showSpeech(text, status: "新应用提示", autoHide: 8.0)
    }

    private func clap() {
        bounce(height: 20, squash: 0.83)
        guard Motion.enabled, let layer = sprite.layer else { return }
        syncSpriteAnchor()
        let wobbleAnim = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        wobbleAnim.values = [0, -0.18, 0.18, -0.15, 0.15, -0.08, 0.08, 0]
        wobbleAnim.keyTimes = [0, 0.12, 0.25, 0.38, 0.52, 0.68, 0.82, 1]
        wobbleAnim.duration = 0.78
        layer.add(wobbleAnim, forKey: "petWobble")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp],
                                  owner: self, userInfo: nil)
        addTrackingArea(tracking!)
    }

    override func mouseEntered(with event: NSEvent) {
        bubble.pinnedByHover = true
        if bubble.isHidden {
            let status = store.isFull
                ? "今日已吃饱 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
                : "今日投喂 · \(store.fedCount)/\(PetStateStore.dailyGoal)"
            showSpeech(currentBubbleText ?? PetQuotes.all[0], status: status, autoHide: 5.5)
        }
    }

    override func mouseExited(with event: NSEvent) {
        bubble.pinnedByHover = false
        sprite.pupilOffset = .zero
        sprite.needsDisplay = true
        bubble.scheduleHide(after: 3.5)
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let dx = (p.x - bounds.midX) / max(1, bounds.width * 0.5)
        let dy = (p.y - bounds.height * 0.45) / max(1, bounds.height * 0.5)
        let next = CGPoint(x: max(-2.2, min(2.2, dx * 2.2)), y: max(-1.8, min(1.8, dy * 1.8)))
        if hypot(next.x - sprite.pupilOffset.x, next.y - sprite.pupilOffset.y) > 0.25 {
            sprite.pupilOffset = next
            sprite.needsDisplay = true
        }
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            rightMouseDown(with: event)
            return
        }
        let p = convert(event.locationInWindow, from: nil)
        triggerInteraction(at: p, isDoubleClick: event.clickCount >= 2)
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        let status = store.isFull
            ? "今日食量：\(store.fedCount)/\(PetStateStore.dailyGoal)（已吃饱）"
            : "今日食量：\(store.fedCount)/\(PetStateStore.dailyGoal)（再开 \(PetStateStore.dailyGoal - store.fedCount) 次吃饱）"
        let header = menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(.separator())
        menu.button("摸摸头") { [weak self] in
            guard let self else { return }
            self.triggerInteraction(at: CGPoint(x: self.bounds.midX, y: self.bounds.height * 0.30), isDoubleClick: false)
        }
        menu.button("逗它跳一下") { [weak self] in
            guard let self else { return }
            self.triggerInteraction(at: CGPoint(x: self.bounds.midX, y: self.bounds.midY), isDoubleClick: true)
        }
        menu.addItem(.separator())
        if let launcher = superview as? LauncherView {
            menu.button("帮我智能整理  ⌘G") { [weak launcher] in
                launcher?.showOrganizer()
            }
            let undoItem = menu.button("撤销上一步整理  ⌘Z") { [weak launcher] in
                launcher?.undoLayout(petFeedback: true)
            }
            undoItem.isEnabled = launcher.store.canUndo
            menu.addItem(.separator())
        }
        menu.button("隐藏小宠物") { [weak self] in self?.onHideRequested?() }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

/// Crisp vector-rendered frosted-glass cyber-cat peeking from a mini drawer ledge.
private final class PetSpriteView: FlippedView {
    var theme: GlassTheme = .aurora
    var mood: DrawerPetView.Mood = .idle
    var fedCount: Int = 0
    var isFull: Bool = false
    var pupilOffset: CGPoint = .zero

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height
        guard w > 30, h > 40 else { return }
        let s = min(w / 82, h / 102)
        let cx = w * 0.5
        let drawerY = h - 30 * s
        let drawerW = 68 * s
        let drawerH = 26 * s
        let drawerRect = CGRect(x: cx - drawerW / 2, y: drawerY, width: drawerW, height: drawerH)

        // Soft glowing aura behind the pet.
        let auraColor = isFull ? theme.accent.withAlphaComponent(0.36) : theme.accent.withAlphaComponent(0.20)
        let auraCenter = CGPoint(x: cx, y: drawerY - 18 * s)
        NSGradient(starting: auraColor, ending: theme.accent.withAlphaComponent(0))?.draw(
            fromCenter: auraCenter, radius: 0, toCenter: auraCenter, radius: 38 * s, options: [])

        // Cute tiny tail peeking on the right side.
        let tail = NSBezierPath()
        tail.move(to: CGPoint(x: cx + 19 * s, y: drawerY - 6 * s))
        let tipLift: CGFloat = (mood == .happy || mood == .eating || isFull) ? 28 : 22
        tail.curve(to: CGPoint(x: cx + 31 * s, y: drawerY - tipLift * s),
                   controlPoint1: CGPoint(x: cx + 31 * s, y: drawerY - 6 * s),
                   controlPoint2: CGPoint(x: cx + 33 * s, y: drawerY - 16 * s))
        tail.lineWidth = 6.5 * s
        tail.lineCapStyle = .round
        theme.accent.withAlphaComponent(0.75).setStroke()
        tail.stroke()
        tail.lineWidth = 3.5 * s
        NSColor.white.withAlphaComponent(0.65).setStroke()
        tail.stroke()

        // Mini drawer back well (slightly recessed behind the pet).
        let backWell = NSBezierPath(roundedRect: drawerRect.insetBy(dx: 2 * s, dy: -6 * s), xRadius: 9 * s, yRadius: 9 * s)
        theme.tintDeep.withAlphaComponent(0.68).setFill()
        backWell.fill()
        NSColor.white.withAlphaComponent(0.26).setStroke()
        backWell.lineWidth = 0.8 * s
        backWell.stroke()

        // Ears.
        func drawEar(side: CGFloat) {
            let ear = NSBezierPath()
            let baseX = cx + side * 14 * s
            let baseY = drawerY - 36 * s
            ear.move(to: CGPoint(x: baseX - side * 7 * s, y: baseY + 6 * s))
            ear.curve(to: CGPoint(x: baseX + side * 8 * s, y: baseY - 13 * s),
                      controlPoint1: CGPoint(x: baseX - side * 3 * s, y: baseY - 7 * s),
                      controlPoint2: CGPoint(x: baseX + side * 3 * s, y: baseY - 14 * s))
            ear.curve(to: CGPoint(x: baseX + side * 10 * s, y: baseY + 12 * s),
                      controlPoint1: CGPoint(x: baseX + side * 12 * s, y: baseY - 9 * s),
                      controlPoint2: CGPoint(x: baseX + side * 12 * s, y: baseY + 3 * s))
            ear.close()
            NSGradient(colors: [
                NSColor.white.withAlphaComponent(0.95),
                theme.accent.blended(withFraction: 0.65, of: .white) ?? .white
            ])?.draw(in: ear, angle: 90)
            NSColor.white.withAlphaComponent(0.85).setStroke()
            ear.lineWidth = 0.9 * s
            ear.stroke()

            let inner = NSBezierPath()
            inner.move(to: CGPoint(x: baseX - side * 2 * s, y: baseY + 5 * s))
            inner.line(to: CGPoint(x: baseX + side * 5.5 * s, y: baseY - 6.5 * s))
            inner.line(to: CGPoint(x: baseX + side * 6.5 * s, y: baseY + 7 * s))
            inner.close()
            theme.accent.withAlphaComponent(0.68).setFill()
            inner.fill()
        }
        drawEar(side: -1)
        drawEar(side: 1)

        // Plump frosted pearlescent cat body/head peeking over the drawer.
        let bodyRect = CGRect(x: cx - 26 * s, y: drawerY - 41 * s, width: 52 * s, height: 48 * s)
        let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: 23 * s, yRadius: 23 * s)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = theme.tintDeep.withAlphaComponent(0.42)
        shadow.shadowBlurRadius = 6 * s
        shadow.shadowOffset = NSSize(width: 0, height: -2 * s)
        shadow.set()
        NSColor.white.withAlphaComponent(0.92).setFill()
        bodyPath.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        bodyPath.addClip()
        NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.98),
            theme.accent.blended(withFraction: 0.78, of: .white) ?? NSColor(white: 0.93, alpha: 1),
            theme.accent.blended(withFraction: 0.56, of: .white) ?? NSColor(white: 0.86, alpha: 1)
        ])?.draw(in: bodyRect, angle: 90)
        // Soft glossy forehead sheen.
        let gloss = NSBezierPath(ovalIn: CGRect(x: cx - 17 * s, y: bodyRect.minY + 3 * s, width: 34 * s, height: 15 * s))
        NSColor.white.withAlphaComponent(0.55).setFill()
        gloss.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.withAlphaComponent(0.92).setStroke()
        bodyPath.lineWidth = 1.0 * s
        bodyPath.stroke()

        // Rosy blush cheeks.
        let blushAlpha: CGFloat = (mood == .happy || mood == .dizzy || mood == .full || mood == .eating) ? 0.58 : 0.34
        NSColor(srgbRed: 1.0, green: 0.48, blue: 0.64, alpha: blushAlpha).setFill()
        NSBezierPath(ovalIn: CGRect(x: cx - 18 * s, y: drawerY - 19 * s, width: 8.5 * s, height: 5 * s)).fill()
        NSBezierPath(ovalIn: CGRect(x: cx + 9.5 * s, y: drawerY - 19 * s, width: 8.5 * s, height: 5 * s)).fill()

        // Expressive eyes.
        let eyeY = drawerY - 23.5 * s
        let ink = NSColor(srgbRed: 0.14, green: 0.18, blue: 0.32, alpha: 1)
        ink.setStroke()
        ink.setFill()

        for side in [-1 as CGFloat, 1] {
            let ex = cx + side * 9.5 * s
            switch mood {
            case .idle:
                let ox = pupilOffset.x * s, oy = pupilOffset.y * s
                let eye = NSBezierPath(ovalIn: CGRect(x: ex - 4.0 * s + ox, y: eyeY - 4.5 * s + oy, width: 8 * s, height: 9 * s))
                ink.setFill()
                eye.fill()
                NSColor.white.setFill()
                NSBezierPath(ovalIn: CGRect(x: ex - 2.1 * s + ox, y: eyeY - 3.2 * s + oy, width: 3.1 * s, height: 3.1 * s)).fill()
                NSColor.white.withAlphaComponent(0.75).setFill()
                NSBezierPath(ovalIn: CGRect(x: ex + 0.6 * s + ox, y: eyeY + 0.8 * s + oy, width: 1.8 * s, height: 1.8 * s)).fill()
            case .blink:
                let lid = NSBezierPath()
                lid.move(to: CGPoint(x: ex - 4.2 * s, y: eyeY))
                lid.curve(to: CGPoint(x: ex + 4.2 * s, y: eyeY),
                          controlPoint1: CGPoint(x: ex - 1.8 * s, y: eyeY + 2.6 * s),
                          controlPoint2: CGPoint(x: ex + 1.8 * s, y: eyeY + 2.6 * s))
                lid.lineWidth = 2.0 * s
                lid.lineCapStyle = .round
                lid.stroke()
            case .happy, .eating, .full:
                let arc = NSBezierPath()
                arc.move(to: CGPoint(x: ex - 4.4 * s, y: eyeY + 1.5 * s))
                arc.curve(to: CGPoint(x: ex + 4.4 * s, y: eyeY + 1.5 * s),
                          controlPoint1: CGPoint(x: ex - 1.8 * s, y: eyeY - 3.8 * s),
                          controlPoint2: CGPoint(x: ex + 1.8 * s, y: eyeY - 3.8 * s))
                arc.lineWidth = 2.1 * s
                arc.lineCapStyle = .round
                arc.stroke()
            case .surprised:
                let ring = NSBezierPath(ovalIn: CGRect(x: ex - 4.2 * s, y: eyeY - 4.6 * s, width: 8.4 * s, height: 9.2 * s))
                ring.lineWidth = 2.0 * s
                ink.setStroke()
                ring.stroke()
                NSColor.white.setFill()
                NSBezierPath(ovalIn: CGRect(x: ex - 2.0 * s, y: eyeY - 2.5 * s, width: 2.8 * s, height: 2.8 * s)).fill()
            case .dizzy:
                let swirl = NSBezierPath()
                swirl.move(to: CGPoint(x: ex - 3.4 * s, y: eyeY - 3.2 * s))
                swirl.line(to: CGPoint(x: ex + 3.4 * s, y: eyeY + 3.2 * s))
                swirl.move(to: CGPoint(x: ex + 3.4 * s, y: eyeY - 3.2 * s))
                swirl.line(to: CGPoint(x: ex - 3.4 * s, y: eyeY + 3.2 * s))
                swirl.lineWidth = 2.0 * s
                swirl.lineCapStyle = .round
                swirl.stroke()
            }
        }

        // Cute mouth.
        let mouthY = drawerY - 15.5 * s
        let mouth = NSBezierPath()
        mouth.lineCapStyle = .round
        mouth.lineJoinStyle = .round
        mouth.lineWidth = 1.6 * s
        switch mood {
        case .eating, .surprised:
            let o = NSBezierPath(ovalIn: CGRect(x: cx - 3.2 * s, y: mouthY - 2.2 * s, width: 6.4 * s, height: 5.2 * s))
            NSColor(srgbRed: 0.94, green: 0.42, blue: 0.56, alpha: 0.85).setFill()
            o.fill()
            ink.setStroke()
            o.lineWidth = 1.1 * s
            o.stroke()
        case .dizzy:
            mouth.move(to: CGPoint(x: cx - 4.2 * s, y: mouthY))
            mouth.curve(to: CGPoint(x: cx + 4.2 * s, y: mouthY),
                        controlPoint1: CGPoint(x: cx - 1.5 * s, y: mouthY - 2.4 * s),
                        controlPoint2: CGPoint(x: cx + 1.5 * s, y: mouthY + 2.4 * s))
            mouth.stroke()
        default:
            mouth.move(to: CGPoint(x: cx - 4.2 * s, y: mouthY - 0.8 * s))
            mouth.curve(to: CGPoint(x: cx, y: mouthY + 0.6 * s),
                        controlPoint1: CGPoint(x: cx - 2.5 * s, y: mouthY + 2.6 * s),
                        controlPoint2: CGPoint(x: cx - 0.6 * s, y: mouthY + 2.4 * s))
            mouth.curve(to: CGPoint(x: cx + 4.2 * s, y: mouthY - 0.8 * s),
                        controlPoint1: CGPoint(x: cx + 0.6 * s, y: mouthY + 2.4 * s),
                        controlPoint2: CGPoint(x: cx + 2.5 * s, y: mouthY + 2.6 * s))
            mouth.stroke()
        }

        // Frosted-glass mini drawer front ledge (mirrors 小抽屉 icon motif).
        let front = NSBezierPath(roundedRect: drawerRect, xRadius: 9 * s, yRadius: 9 * s)
        NSGraphicsContext.saveGraphicsState()
        let trayShadow = NSShadow()
        trayShadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
        trayShadow.shadowBlurRadius = 7 * s
        trayShadow.shadowOffset = NSSize(width: 0, height: -2.5 * s)
        trayShadow.set()
        theme.tintDeep.withAlphaComponent(0.75).setFill()
        front.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        front.addClip()
        NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.36),
            theme.accent.withAlphaComponent(0.32),
            theme.tint.withAlphaComponent(0.72),
            theme.tintDeep.withAlphaComponent(0.84)
        ])?.draw(in: drawerRect, angle: 90)
        // Bright upper frosted lip line.
        NSColor.white.withAlphaComponent(0.55).setFill()
        NSRect(x: drawerRect.minX, y: drawerRect.minY, width: drawerRect.width, height: 1.8 * s).fill()
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.withAlphaComponent(0.52).setStroke()
        front.lineWidth = 1.0 * s
        front.stroke()

        // Mini enamel drawer handle pill.
        let handleRect = CGRect(x: cx - 10 * s, y: drawerRect.minY + 15.5 * s, width: 20 * s, height: 4.5 * s)
        let handle = NSBezierPath(roundedRect: handleRect, xRadius: 2.25 * s, yRadius: 2.25 * s)
        NSColor.white.withAlphaComponent(0.88).setFill()
        handle.fill()

        // 5 daily feeding progress pips nestled along the top of the drawer front.
        let pipSize = 5.4 * s
        let pipGap = 4.6 * s
        let totalPipW = CGFloat(PetStateStore.dailyGoal) * pipSize + CGFloat(PetStateStore.dailyGoal - 1) * pipGap
        let pipStartX = cx - totalPipW / 2
        let pipY = drawerRect.minY + 5.8 * s
        for i in 0..<PetStateStore.dailyGoal {
            let filled = i < fedCount
            let pRect = CGRect(x: pipStartX + CGFloat(i) * (pipSize + pipGap), y: pipY, width: pipSize, height: pipSize)
            let pip = NSBezierPath(ovalIn: pRect)
            if filled {
                NSGraphicsContext.saveGraphicsState()
                let glow = NSShadow()
                glow.shadowColor = theme.accent.withAlphaComponent(isFull ? 1.0 : 0.80)
                glow.shadowBlurRadius = (isFull ? 6 : 3.5) * s
                glow.shadowOffset = .zero
                glow.set()
                theme.accent.setFill()
                pip.fill()
                NSGraphicsContext.restoreGraphicsState()
                NSColor.white.withAlphaComponent(0.95).setFill()
                NSBezierPath(ovalIn: pRect.insetBy(dx: pipSize * 0.28, dy: pipSize * 0.28)).fill()
            } else {
                NSColor.white.withAlphaComponent(0.18).setFill()
                pip.fill()
                NSColor.white.withAlphaComponent(0.56).setStroke()
                pip.lineWidth = 0.85 * s
                pip.stroke()
            }
        }

        // Cute tiny paws gripping the top rim of the drawer.
        for side in [-1 as CGFloat, 1] {
            let paw = NSBezierPath(ovalIn: CGRect(x: cx + side * 19 * s - 5.2 * s, y: drawerY - 4.2 * s,
                                                  width: 10.4 * s, height: 7.4 * s))
            NSColor.white.withAlphaComponent(0.96).setFill()
            paw.fill()
            theme.accent.withAlphaComponent(0.45).setStroke()
            paw.lineWidth = 0.7 * s
            paw.stroke()
        }
    }
}
