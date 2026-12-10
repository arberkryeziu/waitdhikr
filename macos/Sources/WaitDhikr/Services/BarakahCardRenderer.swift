import Cocoa
import CoreGraphics

/// Renders a minimalist 1200x630 obsidian-and-gold Barakah Card PNG and copies it to the clipboard.
enum BarakahCardRenderer {
    @discardableResult
    static func copyCardToClipboard(waits: Int, remembrances: Int, reclaimedSeconds: Int) -> Bool {
        let width = 1200
        let height = 630

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ),
        let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
            return false
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let ctx = nsCtx.cgContext
        ctx.setAllowsAntialiasing(true)

        // Obsidian canvas
        ctx.setFillColor(NSColor(calibratedRed: 0.051, green: 0.059, blue: 0.071, alpha: 1.0).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Subtle warm top glow
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let glowColors = [
            NSColor(calibratedRed: 0.90, green: 0.79, blue: 0.55, alpha: 0.14).cgColor,
            NSColor(calibratedRed: 0.90, green: 0.79, blue: 0.55, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: 600, y: 580),
                startRadius: 10,
                endCenter: CGPoint(x: 600, y: 520),
                endRadius: 560,
                options: []
            )
        }

        // Hairline gold frame
        ctx.setStrokeColor(NSColor(calibratedRed: 0.90, green: 0.79, blue: 0.55, alpha: 0.28).cgColor)
        ctx.setLineWidth(1.5)
        ctx.stroke(CGRect(x: 48, y: 48, width: 1104, height: 534))

        let gold = NSColor(calibratedRed: 0.90, green: 0.79, blue: 0.55, alpha: 1.0)
        let ivory = NSColor(calibratedRed: 0.96, green: 0.94, blue: 0.90, alpha: 1.0)
        let muted = NSColor(calibratedRed: 0.96, green: 0.94, blue: 0.90, alpha: 0.58)

        // Label
        ("WAITDHIKR" as NSString).draw(
            at: NSPoint(x: 96, y: 492),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 15, weight: .medium),
                .foregroundColor: gold,
                .kern: 3.0
            ]
        )

        // Headline
        let headlineFont = NSFont(name: "Georgia", size: 54) ?? NSFont.systemFont(ofSize: 52, weight: .medium)
        ("While the machine thinks,\nremember." as NSString).draw(
            at: NSPoint(x: 96, y: 315),
            withAttributes: [
                .font: headlineFont,
                .foregroundColor: ivory
            ]
        )

        // Calm stats line
        let timeStr = reclaimedSeconds < 60 ? "\(reclaimedSeconds)s" : "\(reclaimedSeconds / 60)m"
        let statsText = "\(max(waits, 1)) waits reclaimed · \(remembrances) remembrances · \(timeStr) returned from distraction"
        (statsText as NSString).draw(
            at: NSPoint(x: 96, y: 185),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 21, weight: .regular),
                .foregroundColor: muted
            ]
        )

        // Footer
        ("waitdhikr.pages.dev" as NSString).draw(
            at: NSPoint(x: 96, y: 92),
            withAttributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 15, weight: .regular),
                .foregroundColor: gold.withAlphaComponent(0.75)
            ]
        )

        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            return false
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setData(pngData, forType: .png)
    }
}
