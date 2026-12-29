// Build the macOS icon from source with `swift Tools/Icon.swift`.
import AppKit

private let space = CGColorSpace(name: CGColorSpace.sRGB)!
private typealias Stop = (CGFloat, Int, CGFloat)
private typealias Point = CGPoint

private func tint(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    let channels = [16, 8, 0].map { CGFloat((hex >> $0) & 255) / 255 }
    return CGColor(colorSpace: space, components: channels + [alpha])!
}

// The flat portions of each side transition gradually into the corners.
private func tile(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let center = Point(x: x + w / 2, y: y + w / 2)
    for i in 0 ..< 4 {
        let transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: CGFloat(i) * .pi / 2).scaledBy(x: w, y: w)
        func pt(_ a: CGFloat, _ b: CGFloat) -> Point {
            Point(x: a - 0.5, y: b - 0.5).applying(transform)
        }
        if i == 0 { p.move(to: pt(0.34, 0)) }
        p.addLine(to: pt(0.66, 0))
        p.addCurve(to: pt(0.924, 0.076), control1: pt(0.81, 0), control2: pt(0.869, 0.019))
        p.addCurve(to: pt(1, 0.34), control1: pt(0.981, 0.131), control2: pt(1, 0.19))
    }
    p.closeSubpath()
    return p
}

private func capsule(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h),
           cornerWidth: h / 2, cornerHeight: h / 2, transform: nil)
}

private struct Painter {
    let c: CGContext

    func layer(_ path: CGPath? = nil, draw: () -> Void) {
        c.saveGState()
        if let path {
            c.addPath(path)
            c.clip()
        }
        draw()
        c.restoreGState()
    }

    func fill(_ shape: CGPath, _ color: CGColor) {
        c.addPath(shape)
        c.setFillColor(color)
        c.fillPath()
    }

    func edge(_ shape: CGPath, _ width: CGFloat, _ color: CGColor) {
        c.addPath(shape)
        c.setLineWidth(width)
        c.setStrokeColor(color)
        c.strokePath()
    }

    func shadow(_ path: CGPath, _ dy: CGFloat, _ blur: CGFloat, _ color: CGColor, _ base: Int) {
        layer {
            c.setShadow(offset: CGSize(width: 0, height: -dy), blur: blur, color: color)
            fill(path, tint(base))
        }
    }

    func colors(_ stops: [Stop]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: stops.map { tint($0.1, $0.2) } as CFArray,
                   locations: stops.map { $0.0 })!
    }

    func gradient(_ top: CGFloat, _ bottom: CGFloat, _ stops: [Stop]) {
        c.drawLinearGradient(colors(stops), start: Point(x: 0, y: top), end: Point(x: 0, y: bottom),
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    func glow(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Int, _ alpha: CGFloat) {
        let center = Point(x: x, y: y)
        c.drawRadialGradient(colors([(0, color, alpha), (1, color, 0)]), startCenter: center,
                             startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    func appTile(_ x: CGFloat, _ y: CGFloat, _ top: Int, _ bottom: Int) {
        let r: CGFloat = 168
        let face = tile(x - r / 2, y - r / 2, r)
        let base = tile(x - r / 2, y - r / 2 + 5, r)
        shadow(base, 10, 14, tint(0x081367, 0.48), bottom)
        fill(base, tint(0x100038, 0.22))
        layer(face) {
            gradient(y - r / 2, y + r / 2, [(0, top, 1), (1, bottom, 1)])
            glow(x - 20, y - 95, 125, 0xffffff, 0.31)
            edge(face, 5, tint(0xffffff, 0.30))
        }
    }

    func draw() {
        let body = tile(100, 100, 824)
        shadow(body, 14, 22, tint(0x000523, 0.28), 0x4439df)
        shadow(body, 4, 7, tint(0x000421, 0.22), 0x4242e5)
        layer(body) {
            gradient(100, 670, [(0, 0x6e65ff, 1), (0.46, 0x3732c9, 1), (1, 0x121163, 1)])
            glow(280, 75, 545, 0x46cfff, 0.56)
            glow(850, 180, 545, 0xe85fff, 0.27)
            edge(body, 9, tint(0xefeaff, 0.25))
            layer(tile(106, 106, 812)) {
                gradient(105, 160, [(0, 0xffffff, 0.12), (1, 0xffffff, 0)])
            }

            let well = capsule(145, 498, 734, 183)
            layer(well) {
                gradient(498, 546, [(0, 0x83daff, 1), (0.40, 0x67baff, 1), (0.42, 0x2159ba, 1), (1, 0x0a1a6f, 1)])
            }
            let wall = CGMutablePath()
            wall.move(to: Point(x: 90, y: 634))
            wall.addLine(to: Point(x: 139, y: 526))
            wall.addQuadCurve(to: Point(x: 250, y: 498), control: Point(x: 153, y: 498))
            wall.addLine(to: Point(x: 250, y: 518))
            wall.addQuadCurve(to: Point(x: 167, y: 538), control: Point(x: 181, y: 516))
            wall.addLine(to: Point(x: 142, y: 658))
            wall.closeSubpath()
            for flip in [false, true] {
                layer {
                    if flip { c.translateBy(x: 1024, y: 0); c.scaleBy(x: -1, y: 1) }
                    layer(wall) {
                        gradient(500, 630, [(0, 0x79ccff, 1), (1, 0x1988ff, 1)])
                    }
                }
            }

            appTile(304, 305, 0xff8058, 0xff2749)
            appTile(512, 305, 0xffed65, 0xff9807)
            appTile(720, 305, 0x77ffab, 0x00d77f)
            appTile(304, 521, 0x52efff, 0x008dff)
            appTile(512, 521, 0xffffff, 0xcddcfa)
            appTile(720, 521, 0xf994ff, 0xb34aff)

            // The second row disappears into the shadow of the drawer.
            gradient(497, 613, [(0, 0x080537, 0), (0.72, 0x070769, 0.3), (1, 0x000535, 0.86)])
            let front = CGMutablePath()
            front.move(to: Point(x: 100, y: 661))
            front.addCurve(to: Point(x: 178, y: 581), control1: Point(x: 100, y: 604), control2: Point(x: 122, y: 581))
            front.addLine(to: Point(x: 846, y: 581))
            front.addCurve(to: Point(x: 924, y: 661), control1: Point(x: 902, y: 581), control2: Point(x: 924, y: 604))
            front.addLine(to: Point(x: 924, y: 970))
            front.addLine(to: Point(x: 100, y: 970))
            front.closeSubpath()
            shadow(front, -6, 30, tint(0x000532, 0.56), 0x3874ff)
            layer(front) {
                gradient(581, 924, [(0, 0xd8faff, 1), (0.015, 0x77e5ff, 1), (0.055, 0x37bcff, 1),
                                    (0.52, 0x1685ff, 1), (0.958, 0x2d4eee, 1), (1, 0x172cbb, 1)])
                glow(315, 610, 552, 0x23eaff, 0.33)
                edge(front, 6, tint(0xbbeeff, 0.44))
                edge(body, 7, tint(0x4448aa, 0.27))
            }

            // Enamel pull, rounded at both ends, with a blue contact shadow.
            let pull = capsule(363, 686, 298, 66)
            let underside = capsule(363, 695, 298, 66)
            shadow(underside, 14, 18, tint(0x001073, 0.48), 0x90aef4)
            shadow(underside, 4, 6, tint(0x00186b, 0.32), 0x90aef4)
            layer(pull) {
                gradient(686, 752, [(0, 0xffffff, 1), (0.4, 0xfbffff, 1), (1, 0xd3e9ff, 1)])
                edge(pull, 4, tint(0xffffff, 0.74))
            }
        }
    }
}

private func artwork() -> CGImage {
    let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: 1024)
    context.scaleBy(x: 1, y: -1)
    Painter(c: context).draw()
    return context.makeImage()!
}

private func png(_ icon: CGImage, _ size: Int) throws -> Data {
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.draw(icon, in: CGRect(x: 0, y: 0, width: size, height: size))
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

private func generate() throws {
    let fileManager = FileManager.default
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Resources")
    try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
    let iconset = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".iconset")
    try fileManager.createDirectory(at: iconset, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: iconset) }
    let source = artwork()
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
            try png(source, size * scale).write(to: iconset.appendingPathComponent(name))
        }
    }
    try png(source, 512).write(to: folder.appendingPathComponent("IconPreview.png"))
    let build = Process()
    build.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    build.arguments = ["-c", "icns", iconset.path, "-o", folder.appendingPathComponent("AppIcon.icns").path]
    try build.run()
    build.waitUntilExit()
    if build.terminationStatus != 0 { exit(build.terminationStatus) }
}
try generate()
