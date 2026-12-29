import AppKit

class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

func symbol(_ name: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: size, weight: weight))
}

func styledLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSTextField {
    let label = NSTextField(labelWithString: text)
    label.alignment = .center
    label.textColor = .white
    label.font = .systemFont(ofSize: size, weight: weight)
    label.lineBreakMode = .byTruncatingTail
    label.maximumNumberOfLines = 1
    label.wantsLayer = true
    label.layer?.shadowOpacity = 0.6
    label.layer?.shadowRadius = 3
    label.layer?.shadowOffset = .init(width: 0, height: -1)
    label.layer?.masksToBounds = false
    return label
}

func setRoundSurface(_ view: NSView, radius: CGFloat, fill: NSColor, border: CGFloat = 0.18) {
    view.wantsLayer = true
    view.layer?.cornerRadius = radius
    view.layer?.cornerCurve = .continuous
    view.layer?.backgroundColor = fill.cgColor
    view.layer?.borderWidth = 0.75
    view.layer?.borderColor = NSColor.white.withAlphaComponent(border).cgColor
}

final class PlainField: NSTextField {
    override func becomeFirstResponder() -> Bool {
        let focused = super.becomeFirstResponder()
        superview?.needsLayout = true
        return focused
    }
}

func plainField(size: CGFloat) -> NSTextField {
    let field = PlainField()
    field.font = .systemFont(ofSize: size)
    field.isBezeled = false
    field.isBordered = false
    field.focusRingType = .none
    field.drawsBackground = false
    field.textColor = .white
    field.usesSingleLineMode = true
    field.lineBreakMode = .byTruncatingTail
    field.allowsEditingTextAttributes = false
    field.isAutomaticTextCompletionEnabled = false
    return field
}

final class ActionButton: NSButton {
    var perform: (() -> Void)?
    init(_ name: String, title: String, size: CGFloat) {
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        image = symbol(name, size: size)
        imagePosition = .imageOnly
        contentTintColor = .white.withAlphaComponent(0.82)
        toolTip = title
        setAccessibilityLabel(title)
        target = self
        action = #selector(fire)
        focusRingType = .none
    }
    @objc private func fire() { perform?() }
    required init?(coder: NSCoder) { fatalError() }
}

final class SearchBar: FlippedView {
    let field = plainField(size: 14)
    let clear = ActionButton("xmark.circle.fill", title: "清除搜索", size: 13)
    private let glass = NSImageView()
    private let hint = styledLabel("搜索", size: 14)
    private var theme: GlassTheme = .current
    override init(frame: NSRect) {
        super.init(frame: frame)
        GlassTheme.stylePill(self, radius: 11, theme: theme, active: false)
        field.setAccessibilityLabel("搜索应用")
        hint.textColor = .white.withAlphaComponent(0.84)
        hint.layer?.shadowOpacity = 0
        glass.image = symbol("magnifyingglass", size: 13, weight: .medium)
        glass.contentTintColor = .white.withAlphaComponent(0.88)
        [hint,glass,field,clear].forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }

    func apply(theme: GlassTheme) {
        self.theme = theme
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let focused = field.currentEditor() != nil
        let active = focused || !field.stringValue.isEmpty
        hint.isHidden = active
        clear.isHidden = field.stringValue.isEmpty
        let y = bounds.midY
        hint.frame = NSRect(x: bounds.midX - 19, y: y - 10, width: 60, height: 21)
        glass.frame = NSRect(x: active ? 9 : bounds.midX - 25, y: y - 9, width: 17, height: 18)
        clear.frame = NSRect(x: bounds.width - 26, y: y - 10, width: 21, height: 20)
        let height = ceil(field.intrinsicContentSize.height)
        field.frame = NSRect(x: 30, y: floor(y - height / 2), width: bounds.width - 58, height: height)
        GlassTheme.stylePill(self, radius: 11, theme: theme, active: focused)
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(field)
        needsLayout = true
    }
}

final class PageDots: FlippedView {
    var page = 0 { didSet { needsDisplay = true } }
    var count = 1 { didSet { needsDisplay = true } }
    var choose: ((Int) -> Void)?
    private var stride: CGFloat { min(19, bounds.width / CGFloat(max(1,count))) }
    override func draw(_ dirtyRect: NSRect) {
        guard count > 1 else { return }
        for index in 0..<count {
            let x = bounds.midX + CGFloat(2 * index - count + 1) * stride / 2
            let circle = NSBezierPath(ovalIn: NSRect(x: x - 3.5, y: bounds.midY - 3.5, width: 7, height: 7))
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 2
            shadow.shadowColor = .black.withAlphaComponent(0.33)
            shadow.shadowOffset = .init(width: 0, height: -0.5)
            shadow.set()
            NSColor.white.withAlphaComponent(index == page ? 1 : 0.43).setFill()
            circle.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let index = Int(floor((p.x - bounds.midX) / stride + CGFloat(count) / 2))
        if index >= 0 && index < count { choose?(index) }
        else { super.mouseDown(with: event) }
    }
}

final class IconSource {
    private var images = NSCache<NSString, NSImage>()
    init() { images.countLimit = 180 }
    func clear() { images.removeAllObjects() }
    func load(_ app: AppEntry) -> NSImage {
        // Calendar's file icon is a blank template on some macOS versions.
        if app.id.lowercased() == "com.apple.ical" { return calendarImage() }
        let path = app.url.path as NSString
        if let cached = images.object(forKey: path) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: path as String)
        images.setObject(icon, forKey: path)
        return icon
    }

    private func calendarImage() -> NSImage {
        let date = Date()
        let components = Calendar(identifier: .gregorian).dateComponents([.weekday, .day], from: date)
        let day = String(components.day ?? 1)
        let weekday = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][(components.weekday ?? 1) - 1]
        let key = ("calendar-" + day + weekday) as NSString
        if let cached = images.object(forKey: key) { return cached }
        let icon = NSImage(size: NSSize(width: 256, height: 256), flipped: true) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 23, y: 23, width: 210, height: 210),
                                    xRadius: 48, yRadius: 48)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = .black.withAlphaComponent(0.32)
            shadow.shadowOffset = NSSize(width: 0, height: -4)
            shadow.shadowBlurRadius = 7
            shadow.set()
            NSColor.white.setFill()
            card.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGradient(starting: .white, ending: NSColor(white: 0.945, alpha: 1))?.draw(in: card, angle: 90)
            func printLine(_ text: String, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) {
                let a = NSAttributedString(string: text, attributes: [
                    .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
                a.draw(at: CGPoint(x: 128 - a.size().width / 2, y: y - a.size().height / 2))
            }
            printLine(weekday, 63, 36, .semibold, NSColor(srgbRed: 0.99, green: 0.19, blue: 0.18, alpha: 1))
            printLine(day, 148, 137, .thin, NSColor(white: 0.06, alpha: 1))
            return true
        }
        images.setObject(icon, forKey: key)
        return icon
    }
}

final class IconButton: FlippedView {
    let tile: Tile
    let index: Int
    private let images: [NSImage]
    private let coverImage: NSImage?
    private let title: String
    private let iconSize: CGFloat
    private let fontSize: CGFloat
    private var folderTheme: GlassTheme
    private var hasLongTitle = false
    var pressed = false { didSet { if oldValue != pressed { needsDisplay = true } } }
    var picked: Bool? {
        didSet {
            guard oldValue != picked else { return }
            needsDisplay = true
            setAccessibilityLabel((tile.isFolder ? "文件夹，" : "") + title +
                (picked.map { $0 ? "，已选择" : "，未选择" } ?? ""))
            setAccessibilityHelp(picked != nil ? "切换选择" : (tile.isFolder ? "打开文件夹" : "启动应用"))
            if picked == true && oldValue == false {
                Motion.show(self, scale: 0.94, duration: 0.14, fade: false)
            }
        }
    }
    var selected = false { didSet { if oldValue != selected { needsDisplay = true } } }
    var dropTarget = false { didSet { if oldValue != dropTarget { needsDisplay = true } } }
    var insertAfter: Bool? { didSet { if oldValue != insertAfter { needsDisplay = true } } }
    var onPress: ((IconButton,NSEvent) -> Void)?
    var onOpen: ((Tile) -> Void)?
    var onMenu: ((Tile,NSEvent) -> Void)?

    init(tile: Tile, index: Int, frame: CGRect, iconSize: CGFloat, apps: [String: AppEntry], icons: IconSource,
         folderTheme: GlassTheme = .current, coverImage: NSImage? = nil) {
        self.tile = tile
        self.index = index
        self.title = tile.isFolder ? tile.name : apps[tile.id]?.name ?? ""
        self.images = tile.appIDs.prefix(9).compactMap { apps[$0].map(icons.load) }
        self.coverImage = coverImage
        self.iconSize = iconSize
        self.folderTheme = folderTheme
        self.fontSize = max(11, min(15, (iconSize * 0.126).rounded()))
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(tile.isFolder ? "文件夹，" + title : title)
        setAccessibilityHelp(tile.isFolder ? "打开文件夹" : "启动应用")
        hasLongTitle = (title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: fontSize)]).width > frame.width - 10
    }
    required init?(coder: NSCoder) { fatalError() }
    func setPageActive(_ active: Bool) {
        setAccessibilityElement(active)
        if hasLongTitle { toolTip = active ? title : nil }
    }
    func updateFolderTheme(_ theme: GlassTheme) {
        guard tile.isFolder, folderTheme != theme else { return }
        folderTheme = theme
        needsDisplay = true
    }
    override func accessibilityPerformPress() -> Bool {
        guard isAccessibilityElement() else { return false }
        onOpen?(tile)
        return true
    }
    var iconFrame: CGRect {
        CGRect(x: (bounds.midX - iconSize / 2).rounded(), y: (bounds.midY - (iconSize + fontSize + 2) / 2).rounded(),
               width: iconSize, height: iconSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        let rect = iconFrame
        if let after = insertAfter {
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(roundedRect: .init(x: after ? bounds.width - 4 : 1, y: rect.minY + 6,
                                            width: 3, height: rect.height - 12), xRadius: 1.5, yRadius: 1.5).fill()
        }
        if selected || dropTarget || picked == true {
            let inset: CGFloat = dropTarget ? -5 : (picked == true ? 3 : 1)
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset),
                                    xRadius: iconSize * 0.24, yRadius: iconSize * 0.24)
            (picked == true ? NSColor.systemBlue.withAlphaComponent(0.32) :
                NSColor.white.withAlphaComponent(dropTarget ? 0.36 : 0.19)).setFill()
            path.fill()
            NSColor.white.withAlphaComponent(dropTarget || picked == true ? 0.85 : 0.40).setStroke()
            path.lineWidth = dropTarget || picked == true ? 2 : 1
            path.stroke()
        }
        let offset = pressed ? iconSize * 0.028 : 0
        drawImage(in: rect.insetBy(dx: offset, dy: offset), alpha: pressed ? 0.65 : 1)
        if let picked {
            let size = max(15, min(25, rect.width * 0.21))
            let box = NSRect(x: rect.maxX - size, y: rect.minY + 1, width: size, height: size)
            let circle = NSBezierPath(ovalIn: box)
            (picked ? NSColor(srgbRed: 0.04, green: 0.48, blue: 1, alpha: 1)
                    : NSColor.black.withAlphaComponent(0.38)).setFill()
            circle.fill()
            NSColor.white.withAlphaComponent(picked ? 1 : 0.9).setStroke()
            circle.lineWidth = 1.6
            circle.stroke()
            if picked {
                let check = NSBezierPath()
                check.move(to: .init(x: box.minX + size*0.24, y: box.midY))
                check.line(to: .init(x: box.minX + size*0.43, y: box.minY + size*0.69))
                check.line(to: .init(x: box.minX + size*0.76, y: box.minY + size*0.32))
                check.lineCapStyle = .round
                check.lineJoinStyle = .round
                check.lineWidth = max(1.8,size*0.105)
                check.stroke()
            }
        }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowColor = .black.withAlphaComponent(0.85)
        let attr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: fontSize, weight: .medium),
            .paragraphStyle: style, .foregroundColor: NSColor.white, .shadow: shadow]
        let frame = NSRect(x: 5, y: rect.maxY - 2, width: bounds.width - 10, height: fontSize + 9)
        (title as NSString).draw(in: frame, withAttributes: attr)
    }

    private func drawImage(in rect: CGRect, alpha: CGFloat) {
        NSGraphicsContext.current?.imageInterpolation = .high
        if !tile.isFolder {
            images.first?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
            return
        }
        let side = rect.width * 0.84
        let box = CGRect(x: rect.midX - side/2, y: rect.midY - side/2, width: side, height: side)
        GlassTheme.drawFolderTile(in: box, theme: folderTheme, alpha: alpha)
        if let cover = tile.cover, !cover.isEmpty {
            if cover.hasPrefix("emoji:") {
                let emoji = String(cover.dropFirst(6))
                let font = NSFont(name: "AppleColorEmoji", size: side * 0.80) ?? NSFont.systemFont(ofSize: side * 0.80)
                let attributed = NSAttributedString(string: emoji, attributes: [.font: font])
                let textSize = attributed.size()
                attributed.draw(at: NSPoint(x: box.midX - textSize.width / 2,
                                            y: box.midY - textSize.height / 2 - side * 0.03))
                return
            }
            if cover.hasPrefix("symbol:"), let icon = symbol(String(cover.dropFirst(7)), size: side * 0.48, weight: .semibold) {
                let tinted = NSImage(size: icon.size, flipped: false) { r in
                    icon.draw(in: r)
                    NSColor.white.withAlphaComponent(0.95).setFill()
                    r.fill(using: .sourceAtop)
                    return true
                }
                tinted.draw(in: box.insetBy(dx: side * 0.20, dy: side * 0.20), from: .zero,
                            operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
                return
            }
            if cover.hasPrefix("app:"), let coverImage {
                coverImage.draw(in: box.insetBy(dx: side * 0.08, dy: side * 0.08), from: .zero,
                                operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
                return
            }
        }
        let unit = side * 0.278
        for (n,image) in images.enumerated() {
            let x = box.midX + CGFloat(n % 3 - 1) * unit, y = box.midY + CGFloat(n / 3 - 1) * unit
            image.draw(in: CGRect(x: x - unit/2, y: y - unit/2, width: unit, height: unit),
                       from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
        }
    }

    /// Bounce + glowing ring to show where a searched app lives.
    func pulseSpotlight() {
        Motion.show(self, scale: 0.72, duration: 0.45, opening: true, fade: false)
        guard let host = layer else { return }
        let ring = CAShapeLayer()
        let localRect: CGRect
        if host.isGeometryFlipped {
            localRect = iconFrame.insetBy(dx: -6, dy: -6)
        } else {
            localRect = CGRect(x: iconFrame.minX, y: host.bounds.height - iconFrame.maxY,
                               width: iconFrame.width, height: iconFrame.height).insetBy(dx: -6, dy: -6)
        }
        let radius = iconSize * 0.24 + 6
        ring.path = CGPath(roundedRect: localRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ring.fillColor = NSColor.white.withAlphaComponent(0.10).cgColor
        ring.strokeColor = NSColor.white.withAlphaComponent(0.98).cgColor
        ring.lineWidth = 3
        ring.shadowColor = folderTheme.accent.cgColor
        ring.shadowOpacity = 1
        ring.shadowRadius = 10
        ring.shadowOffset = .zero
        ring.opacity = 1
        host.addSublayer(ring)
        let anim = CAKeyframeAnimation(keyPath: "opacity")
        anim.values = [0, 1, 0.35, 1, 0.35, 0]
        anim.keyTimes = [0, 0.12, 0.35, 0.58, 0.78, 1]
        anim.duration = 2.2
        anim.isRemovedOnCompletion = true
        ring.add(anim, forKey: "spotlight")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.25) {
            ring.removeFromSuperlayer()
        }
    }

    func ghost() -> NSImage {
        let size = NSSize(width: iconSize, height: iconSize)
        return NSImage(size: size, flipped: true) { [self] frame in
            drawImage(in: frame, alpha: 1)
            return true
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let p = convert(point, from: superview)
        let active = iconFrame.insetBy(dx: -3, dy: -3)
        let labelWidth = min(bounds.width - 10, max(iconSize, CGFloat(title.count) * fontSize + 6))
        let text = CGRect(x: bounds.midX - labelWidth/2, y: active.maxY - 4, width: labelWidth, height: fontSize + 7)
        return active.contains(p) || text.contains(p) ? self : nil
    }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { onMenu?(tile,event) }
        else { onPress?(self,event) }
    }
    override func rightMouseDown(with event: NSEvent) { onMenu?(tile,event) }
}
