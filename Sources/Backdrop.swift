import AppKit
import CoreImage
import ImageIO

/// The wallpaper is downsampled before blurring. Never captures a window or the screen.
final class Backdrop: NSView {
    private var wallpaper: CGImage?
    private var cacheKey = ""
    private var showWallpaper = true
    private var theme: GlassTheme = .aurora
    private lazy var gradient = NSGradient(colors: [
        NSColor(srgbRed: 0.12, green: 0.20, blue: 0.41, alpha: 1),
        NSColor(srgbRed: 0.18, green: 0.36, blue: 0.59, alpha: 1),
        NSColor(srgbRed: 0.27, green: 0.24, blue: 0.47, alpha: 1)
    ])!
    override var isOpaque: Bool { true }

    func update(for screen: NSScreen, useWallpaper: Bool, theme: GlassTheme? = nil) {
        if let theme { self.theme = theme }
        showWallpaper = useWallpaper
        needsDisplay = true
        guard useWallpaper, let url = NSWorkspace.shared.desktopImageURL(for: screen),
              url.isFileURL, !url.hasDirectoryPath else {
            showWallpaper = false
            return
        }
        let stamp = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        let key = url.path + (stamp?.description ?? "")
        if key == cacheKey { return }
        cacheKey = key
        wallpaper = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let blurred = Self.blur(url)
            DispatchQueue.main.async {
                guard let self, self.cacheKey == key else { return }
                self.wallpaper = blurred
                self.needsDisplay = true
            }
        }
    }

    private static func blur(_ url: URL) -> CGImage? {
        let opts: [CFString: Any] = [
            kCGImageSourceThumbnailMaxPixelSize: 640,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let raw = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else { return nil }
        let input = CIImage(cgImage: raw)
        let radius = min(input.extent.width, input.extent.height) * 0.064
        let output = input.clampedToExtent()
            .applyingGaussianBlur(sigma: Double(radius))
            .cropped(to: input.extent)
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.25])
        return CIContext(options: [.useSoftwareRenderer: true]).createCGImage(output, from: input.extent)
    }

    func setTheme(_ theme: GlassTheme) {
        guard self.theme != theme else { return }
        self.theme = theme
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        if let picture = wallpaper, showWallpaper {
            let w = CGFloat(picture.width), h = CGFloat(picture.height)
            let scale = max(bounds.width / w, bounds.height / h)
            ctx.interpolationQuality = .high
            ctx.draw(picture, in: CGRect(x: (bounds.width - w * scale) / 2, y: (bounds.height - h * scale) / 2,
                                        width: w * scale, height: h * scale))
            NSColor(srgbRed: 0.035, green: 0.045, blue: 0.085, alpha: 0.30).setFill()
            bounds.fill()
            // Subtle theme-tinted glass sheen keeps the whole launcher cohesive without washing out the wallpaper.
            NSGradient(starting: theme.ambient.withAlphaComponent(0.14),
                       ending: theme.ambient.withAlphaComponent(0))?.draw(
                fromCenter: CGPoint(x: bounds.width * 0.88, y: bounds.height * 0.14), radius: 0,
                toCenter: CGPoint(x: bounds.width * 0.88, y: bounds.height * 0.14), radius: bounds.width * 0.55, options: [])
            NSGradient(starting: theme.tint.withAlphaComponent(0.14),
                       ending: theme.tintDeep.withAlphaComponent(0.06))?.draw(in: bounds, angle: -48)
        } else {
            gradient.draw(in: bounds, angle: -54)
            for (x,y,r,color) in [
                (0.12, 0.28, 0.66, theme.accent.withAlphaComponent(0.42)),
                (0.87, 0.12, 0.70, theme.tint.blended(withFraction: 0.45, of: NSColor(srgbRed: 0.91, green: 0.41, blue: 0.53, alpha: 1))?.withAlphaComponent(0.46) ?? NSColor(srgbRed: 0.91, green: 0.41, blue: 0.53, alpha: 0.46)),
                (0.77, 0.98, 0.58, NSColor(srgbRed: 0.48, green: 0.39, blue: 0.86, alpha: 0.44))
            ] {
                let origin = CGPoint(x: bounds.width * x, y: bounds.height * y)
                NSGradient(starting: color, ending: color.withAlphaComponent(0))?.draw(
                    fromCenter: origin, radius: 0, toCenter: origin, radius: bounds.width * r, options: [])
            }
        }
    }
}
