import AppKit

/// Tech frosted-glass color theme shared by the folder panel, folder tiles, chrome, and pet.
struct GlassTheme: Equatable {
    static let defaultsKey = "glassTheme"

    let id: String
    let title: String
    let swatch: NSColor
    let tint: NSColor
    let tintDeep: NSColor
    let accent: NSColor
    let ambient: NSColor

    static let aurora = GlassTheme(
        id: "aurora", title: "极光冰蓝",
        swatch: hex(0x52CFFF),
        tint: NSColor(srgbRed: 0.14, green: 0.29, blue: 0.48, alpha: 0.34),
        tintDeep: NSColor(srgbRed: 0.06, green: 0.13, blue: 0.26, alpha: 0.46),
        accent: hex(0x7CE3FF),
        ambient: NSColor(srgbRed: 0.10, green: 0.48, blue: 0.78, alpha: 0.12)
    )
    static let titanium = GlassTheme(
        id: "titanium", title: "深空钛灰",
        swatch: hex(0xAEBDCE),
        tint: NSColor(srgbRed: 0.20, green: 0.23, blue: 0.28, alpha: 0.36),
        tintDeep: NSColor(srgbRed: 0.09, green: 0.10, blue: 0.14, alpha: 0.48),
        accent: hex(0xDCE8F5),
        ambient: NSColor(srgbRed: 0.36, green: 0.42, blue: 0.52, alpha: 0.08)
    )
    static let quantum = GlassTheme(
        id: "quantum", title: "量子青碧",
        swatch: hex(0x3EEEC8),
        tint: NSColor(srgbRed: 0.07, green: 0.32, blue: 0.34, alpha: 0.34),
        tintDeep: NSColor(srgbRed: 0.04, green: 0.15, blue: 0.19, alpha: 0.46),
        accent: hex(0x7CFBE0),
        ambient: NSColor(srgbRed: 0.06, green: 0.62, blue: 0.56, alpha: 0.11)
    )
    static let nebula = GlassTheme(
        id: "nebula", title: "星云幻紫",
        swatch: hex(0xB48CFF),
        tint: NSColor(srgbRed: 0.25, green: 0.16, blue: 0.44, alpha: 0.36),
        tintDeep: NSColor(srgbRed: 0.11, green: 0.07, blue: 0.24, alpha: 0.48),
        accent: hex(0xD3BAFF),
        ambient: NSColor(srgbRed: 0.48, green: 0.26, blue: 0.85, alpha: 0.12)
    )
    static let frost = GlassTheme(
        id: "frost", title: "霜雪琉璃",
        swatch: hex(0xE8F3FF),
        tint: NSColor(srgbRed: 0.40, green: 0.47, blue: 0.58, alpha: 0.28),
        tintDeep: NSColor(srgbRed: 0.20, green: 0.26, blue: 0.36, alpha: 0.38),
        accent: hex(0xFFFFFF),
        ambient: NSColor(srgbRed: 0.72, green: 0.84, blue: 1.0, alpha: 0.09)
    )
    static let sunset = GlassTheme(
        id: "sunset", title: "绯光霓粉",
        swatch: hex(0xFF82C7),
        tint: NSColor(srgbRed: 0.38, green: 0.15, blue: 0.30, alpha: 0.35),
        tintDeep: NSColor(srgbRed: 0.18, green: 0.07, blue: 0.16, alpha: 0.47),
        accent: hex(0xFFB3DE),
        ambient: NSColor(srgbRed: 0.82, green: 0.24, blue: 0.54, alpha: 0.11)
    )

    static let presets: [GlassTheme] = [.aurora, .titanium, .quantum, .nebula, .frost, .sunset]

    static var current: GlassTheme {
        resolve(UserDefaults.standard.string(forKey: defaultsKey))
    }

    static func resolve(_ raw: String?) -> GlassTheme {
        guard let raw, !raw.isEmpty else { return .aurora }
        if let preset = presets.first(where: { $0.id == raw }) { return preset }
        if raw.hasPrefix("hex:"), let color = color(fromHex: String(raw.dropFirst(4))) {
            return custom(color)
        }
        return .aurora
    }

    static func custom(_ color: NSColor) -> GlassTheme {
        let srgb = color.usingColorSpace(.sRGB) ?? color
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        srgb.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let id = "hex:" + hexString(srgb)
        // Clamp surface brightness so white icon labels remain legible on any picked color.
        let tint = NSColor(hue: h, saturation: min(0.75, s * 0.88), brightness: min(0.46, max(0.18, b * 0.56)), alpha: 0.38)
        let deep = NSColor(hue: h, saturation: min(0.82, s * 0.94), brightness: min(0.24, max(0.08, b * 0.28)), alpha: 0.50)
        let accent = NSColor(hue: h, saturation: min(0.72, s * 0.85), brightness: max(0.82, b), alpha: 1)
        let ambient = NSColor(hue: h, saturation: min(0.78, s), brightness: min(0.78, max(0.42, b)), alpha: 0.11)
        return GlassTheme(id: id, title: "自定义", swatch: srgb, tint: tint, tintDeep: deep, accent: accent, ambient: ambient)
    }

    static func hexString(_ color: NSColor) -> String {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = Int((max(0, min(1, c.redComponent)) * 255).rounded())
        let g = Int((max(0, min(1, c.greenComponent)) * 255).rounded())
        let b = Int((max(0, min(1, c.blueComponent)) * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }

    private static func color(fromHex text: String) -> NSColor? {
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        return hex(value)
    }

    private static func hex(_ value: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    }

    static func roundedMaskImage(size: CGSize, radius: CGFloat) -> NSImage {
        let w = max(1, ceil(size.width)), h = max(1, ceil(size.height))
        let r = min(radius, min(w, h) / 2)
        let image = NSImage(size: NSSize(width: w, height: h), flipped: true) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        image.resizingMode = .stretch
        return image
    }

    static func stylePill(_ view: NSView, radius: CGFloat, theme: GlassTheme, active: Bool = false, emphasize: Bool = false) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        let bg = emphasize
            ? theme.accent.blended(withFraction: 0.42, of: .systemBlue)?.withAlphaComponent(0.86) ?? theme.accent.withAlphaComponent(0.85)
            : theme.tint.withAlphaComponent(active ? 0.56 : 0.40)
        layer.backgroundColor = bg.cgColor
        layer.borderWidth = active ? 1.1 : 0.85
        layer.borderColor = (active ? theme.accent.withAlphaComponent(0.76) : NSColor.white.withAlphaComponent(0.32)).cgColor
        layer.shadowColor = NSColor.black.cgColor
        layer.shadowOpacity = active ? 0.24 : 0.16
        layer.shadowRadius = active ? 8 : 5
        layer.shadowOffset = CGSize(width: 0, height: -2)
    }

    /// Multi-stop frosted glass tile rendered into the cached IconButton layer for smooth paging.
    static func drawFolderTile(in box: CGRect, theme: GlassTheme, alpha: CGFloat) {
        let radius = box.width * 0.23
        let path = NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = theme.tintDeep.withAlphaComponent(0.55 * alpha)
        shadow.shadowBlurRadius = max(5, box.width * 0.08)
        shadow.shadowOffset = NSSize(width: 0, height: -max(2, box.width * 0.03))
        shadow.set()
        theme.tint.withAlphaComponent(0.18 * alpha).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        // Frosted diagonal glass body.
        NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.42 * alpha),
            theme.accent.withAlphaComponent(0.24 * alpha),
            theme.tint.withAlphaComponent(0.58 * alpha),
            theme.tintDeep.withAlphaComponent(0.70 * alpha)
        ])?.draw(in: box, angle: -48)

        // Subtle curved top sheen echoing thick optical glass.
        let sheenRect = CGRect(x: box.minX - box.width * 0.12, y: box.minY - box.height * 0.22,
                               width: box.width * 1.24, height: box.height * 0.68)
        NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.30 * alpha),
            NSColor.white.withAlphaComponent(0.06 * alpha),
            NSColor.white.withAlphaComponent(0)
        ])?.draw(in: NSBezierPath(ovalIn: sheenRect), angle: 90)

        // Soft inner accent glow at lower right.
        let glowCenter = CGPoint(x: box.maxX - box.width * 0.16, y: box.maxY - box.height * 0.10)
        NSGradient(starting: theme.accent.withAlphaComponent(0.30 * alpha),
                   ending: theme.accent.withAlphaComponent(0))?.draw(
            fromCenter: glowCenter, radius: 0, toCenter: glowCenter, radius: box.width * 0.62, options: [])
        NSGraphicsContext.restoreGraphicsState()

        // Crisp specular rim: bright top-left light fading to tinted bottom-right edge.
        NSGraphicsContext.saveGraphicsState()
        let rimRect = box.insetBy(dx: 0.65, dy: 0.65)
        let rimRadius = max(1, radius - 0.65)
        let rimPath = CGPath(roundedRect: rimRect, cornerWidth: rimRadius, cornerHeight: rimRadius, transform: nil)
        if let ctx = NSGraphicsContext.current?.cgContext,
           let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
               NSColor.white.withAlphaComponent(0.80 * alpha).cgColor,
               theme.accent.withAlphaComponent(0.42 * alpha).cgColor,
               NSColor.white.withAlphaComponent(0.18 * alpha).cgColor,
               theme.accent.withAlphaComponent(0.62 * alpha).cgColor
           ] as CFArray, locations: [0, 0.36, 0.72, 1]) {
            ctx.addPath(rimPath)
            ctx.setLineWidth(1.2)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(gradient, start: CGPoint(x: box.minX, y: box.minY),
                                   end: CGPoint(x: box.maxX, y: box.maxY), options: [])
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// Non-interactive layer host placed above NSVisualEffectView so tints and specular rims render on top.
private final class GlassOverlayView: FlippedView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Frosted tech-glass container for the opened folder panel.
final class GlassFolderPanel: FolderSurface {
    private let glass = NSVisualEffectView()
    private let overlay = GlassOverlayView()
    private let tintLayer = CAGradientLayer()
    private let glowTop = CAGradientLayer()
    private let glowBottom = CAGradientLayer()
    private let sheenLayer = CAGradientLayer()
    private let rimLayer = CAGradientLayer()
    private let rimMask = CAShapeLayer()
    private let innerRim = CAShapeLayer()
    private let cornerRadius: CGFloat = 36
    private var lastSize = CGSize.zero
    private(set) var theme: GlassTheme = .aurora

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.44
        layer?.shadowRadius = 30
        layer?.shadowOffset = CGSize(width: 0, height: -10)

        glass.blendingMode = .withinWindow
        glass.material = .fullScreenUI
        glass.state = .active
        glass.alphaValue = 1.0
        glass.wantsLayer = true
        addSubview(glass)

        overlay.wantsLayer = true
        overlay.layer?.masksToBounds = false
        addSubview(overlay)

        tintLayer.startPoint = CGPoint(x: 0.04, y: 0.0)
        tintLayer.endPoint = CGPoint(x: 0.96, y: 1.0)
        tintLayer.cornerRadius = cornerRadius
        tintLayer.cornerCurve = .continuous
        tintLayer.masksToBounds = true
        overlay.layer?.addSublayer(tintLayer)

        glowTop.type = .radial
        glowTop.startPoint = CGPoint(x: 0.14, y: 0.04)
        glowTop.endPoint = CGPoint(x: 0.72, y: 0.68)
        glowTop.cornerRadius = cornerRadius
        glowTop.cornerCurve = .continuous
        glowTop.masksToBounds = true
        overlay.layer?.addSublayer(glowTop)

        glowBottom.type = .radial
        glowBottom.startPoint = CGPoint(x: 0.90, y: 0.96)
        glowBottom.endPoint = CGPoint(x: 0.34, y: 0.30)
        glowBottom.cornerRadius = cornerRadius
        glowBottom.cornerCurve = .continuous
        glowBottom.masksToBounds = true
        overlay.layer?.addSublayer(glowBottom)

        sheenLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        sheenLayer.endPoint = CGPoint(x: 0.5, y: 0.46)
        sheenLayer.cornerRadius = cornerRadius
        sheenLayer.cornerCurve = .continuous
        sheenLayer.masksToBounds = true
        sheenLayer.colors = [
            NSColor.white.withAlphaComponent(0.22).cgColor,
            NSColor.white.withAlphaComponent(0.05).cgColor,
            NSColor.white.withAlphaComponent(0).cgColor
        ]
        overlay.layer?.addSublayer(sheenLayer)

        rimLayer.startPoint = CGPoint(x: 0, y: 0)
        rimLayer.endPoint = CGPoint(x: 1, y: 1)
        rimMask.fillColor = nil
        rimMask.strokeColor = NSColor.white.cgColor
        rimMask.lineWidth = 1.6
        rimLayer.mask = rimMask
        overlay.layer?.addSublayer(rimLayer)

        innerRim.fillColor = nil
        innerRim.strokeColor = NSColor.white.withAlphaComponent(0.22).cgColor
        innerRim.lineWidth = 0.75
        overlay.layer?.addSublayer(innerRim)

        apply(theme: .current)
    }

    required init?(coder: NSCoder) { fatalError() }

    func apply(theme: GlassTheme) {
        self.theme = theme
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tintLayer.colors = [
            theme.accent.withAlphaComponent(0.24).cgColor,
            theme.tint.withAlphaComponent(0.56).cgColor,
            theme.tintDeep.withAlphaComponent(0.72).cgColor
        ]
        glowTop.colors = [
            theme.accent.withAlphaComponent(0.26).cgColor,
            theme.accent.withAlphaComponent(0).cgColor
        ]
        glowBottom.colors = [
            theme.swatch.withAlphaComponent(0.24).cgColor,
            theme.swatch.withAlphaComponent(0).cgColor
        ]
        rimLayer.colors = [
            NSColor.white.withAlphaComponent(0.78).cgColor,
            theme.accent.withAlphaComponent(0.54).cgColor,
            NSColor.white.withAlphaComponent(0.18).cgColor,
            theme.accent.withAlphaComponent(0.64).cgColor
        ]
        layer?.shadowColor = theme.tintDeep.blended(withFraction: 0.45, of: .black)?.cgColor ?? NSColor.black.cgColor
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        guard bounds.size != lastSize, bounds.width > 0, bounds.height > 0 else { return }
        lastSize = bounds.size
        glass.frame = bounds
        glass.maskImage = GlassTheme.roundedMaskImage(size: bounds.size, radius: cornerRadius)
        overlay.frame = bounds
        let path = CGPath(roundedRect: bounds, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        let rimPath = CGPath(roundedRect: bounds.insetBy(dx: 0.8, dy: 0.8),
                             cornerWidth: cornerRadius - 0.8, cornerHeight: cornerRadius - 0.8, transform: nil)
        let innerPath = CGPath(roundedRect: bounds.insetBy(dx: 2.2, dy: 2.2),
                               cornerWidth: cornerRadius - 2.2, cornerHeight: cornerRadius - 2.2, transform: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tintLayer.frame = bounds
        glowTop.frame = bounds
        glowBottom.frame = bounds
        sheenLayer.frame = bounds
        rimLayer.frame = bounds
        rimMask.path = rimPath
        innerRim.path = innerPath
        layer?.shadowPath = path
        CATransaction.commit()
    }
}

/// Compact row of frosted color swatches inside an opened folder panel.
final class FolderColorBar: FlippedView {
    var selectedID: String? { didSet { needsDisplay = true } }
    var onSelect: ((String?) -> Void)?
    var onCustom: (() -> Void)?

    private var hoveredIndex: Int?
    private var tracking: NSTrackingArea?
    private let dotSize: CGFloat = 13
    private let gap: CGFloat = 7
    private var slotCount: Int { GlassTheme.presets.count + 2 } // presets + custom + follow-global

    override init(frame: NSRect) {
        super.init(frame: frame)
        alphaValue = 0.68
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }

    private func dotRect(_ index: Int) -> CGRect {
        let total = CGFloat(slotCount) * dotSize + CGFloat(slotCount - 1) * gap
        let startX = bounds.width - total - 4
        return CGRect(x: startX + CGFloat(index) * (dotSize + gap), y: (bounds.height - dotSize) / 2,
                      width: dotSize, height: dotSize)
    }

    private func hitIndex(_ point: CGPoint) -> Int? {
        for i in 0..<slotCount {
            if dotRect(i).insetBy(dx: -3, dy: -4).contains(point) { return i }
        }
        return nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp],
                                  owner: self, userInfo: nil)
        addTrackingArea(tracking!)
    }

    override func mouseEntered(with event: NSEvent) {
        alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        hoveredIndex = nil
        alphaValue = 0.68
        toolTip = nil
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let idx = hitIndex(p)
        guard idx != hoveredIndex else { return }
        hoveredIndex = idx
        if let idx {
            if idx < GlassTheme.presets.count {
                toolTip = "文件夹配色：" + GlassTheme.presets[idx].title
            } else if idx == GlassTheme.presets.count {
                toolTip = "自定义文件夹颜色"
            } else {
                toolTip = "跟随全局毛玻璃配色"
            }
        } else {
            toolTip = nil
        }
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard let idx = hitIndex(p) else { return }
        if idx < GlassTheme.presets.count {
            onSelect?(GlassTheme.presets[idx].id)
        } else if idx == GlassTheme.presets.count {
            onCustom?()
        } else {
            onSelect?(nil)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let presets = GlassTheme.presets
        let isCustom = selectedID?.hasPrefix("hex:") == true
        for i in 0..<slotCount {
            let base = dotRect(i)
            let isHover = hoveredIndex == i
            let rect = isHover ? base.insetBy(dx: -1.4, dy: -1.4) : base
            let circle = NSBezierPath(ovalIn: rect)
            let isSelected: Bool
            if i < presets.count {
                presets[i].swatch.withAlphaComponent(0.92).setFill()
                circle.fill()
                isSelected = selectedID == presets[i].id
            } else if i == presets.count {
                // Conic-style rainbow dot for custom color picker.
                if isCustom, let raw = selectedID {
                    GlassTheme.resolve(raw).swatch.setFill()
                    circle.fill()
                } else {
                    NSGradient(colors: [
                        NSColor(srgbRed: 1, green: 0.42, blue: 0.56, alpha: 1),
                        NSColor(srgbRed: 0.99, green: 0.80, blue: 0.36, alpha: 1),
                        NSColor(srgbRed: 0.35, green: 0.92, blue: 0.72, alpha: 1),
                        NSColor(srgbRed: 0.44, green: 0.62, blue: 1.0, alpha: 1)
                    ])?.draw(in: circle, angle: 45)
                }
                isSelected = isCustom
            } else {
                // "Auto / follow global" neutral glass ring with small dot.
                NSColor.white.withAlphaComponent(0.16).setFill()
                circle.fill()
                let inner = rect.insetBy(dx: rect.width * 0.30, dy: rect.height * 0.30)
                NSColor.white.withAlphaComponent(selectedID == nil ? 0.95 : 0.50).setFill()
                NSBezierPath(ovalIn: inner).fill()
                isSelected = selectedID == nil
            }
            NSColor.white.withAlphaComponent(isSelected ? 0.98 : 0.34).setStroke()
            circle.lineWidth = isSelected ? 1.8 : 0.8
            circle.stroke()
        }
    }
}
