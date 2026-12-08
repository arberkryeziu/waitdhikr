#!/usr/bin/env swift
import Cocoa
import CoreGraphics

// Renders a minimalist, artistic 1024x1024 WaitDhikr macOS app icon
// (dark obsidian surface, subtle warm radial halo, geometric ring, delicate gold crescent & breathing orb)
guard CommandLine.arguments.count >= 2 else {
    print("Usage: generate-icon.swift <output-iconset-dir>")
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ),
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS squircle inset (standard 10% breathing margin for icon canvas)
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.035, color: NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.addPath(squircle)
    ctx.setFillColor(NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.09, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Deep obsidian vertical gradient
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.11, green: 0.125, blue: 0.155, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.045, green: 0.052, blue: 0.068, alpha: 1.0).cgColor
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: s * 0.5, y: rect.maxY), end: CGPoint(x: s * 0.5, y: rect.minY), options: [])
    }

    let center = CGPoint(x: s * 0.5, y: s * 0.5)

    // Warm golden-hour ambient glow behind the crescent
    let glowColors = [
        NSColor(calibratedRed: 0.92, green: 0.78, blue: 0.50, alpha: 0.26).cgColor,
        NSColor(calibratedRed: 0.92, green: 0.78, blue: 0.50, alpha: 0.06).cgColor,
        NSColor(calibratedRed: 0.92, green: 0.78, blue: 0.50, alpha: 0.0).cgColor
    ] as CFArray
    if let glowGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 0.45, 1.0]) {
        ctx.drawRadialGradient(
            glowGrad,
            startCenter: CGPoint(x: center.x + s * 0.04, y: center.y + s * 0.04),
            startRadius: 0,
            endCenter: center,
            endRadius: rect.width * 0.52,
            options: []
        )
    }

    // Whisper-thin breathing halo ring
    ctx.setStrokeColor(NSColor(calibratedRed: 0.92, green: 0.80, blue: 0.56, alpha: 0.16).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.004))
    let haloRadius = rect.width * 0.345
    ctx.strokeEllipse(in: CGRect(x: center.x - haloRadius, y: center.y - haloRadius, width: haloRadius * 2, height: haloRadius * 2))

    // Artistic crescent: outer circle clipped by subtracted inner circle
    ctx.saveGState()
    let moonRadius = rect.width * 0.235
    let moonCenter = CGPoint(x: center.x - rect.width * 0.015, y: center.y - rect.width * 0.01)

    // Even-odd mask to carve a crisp, slender crescent
    let crescentPath = CGMutablePath()
    crescentPath.addEllipse(in: CGRect(x: moonCenter.x - moonRadius, y: moonCenter.y - moonRadius, width: moonRadius * 2, height: moonRadius * 2))

    // Draw crescent into a transparency layer so the cutout is razor sharp
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    let goldColors = [
        NSColor(calibratedRed: 0.98, green: 0.90, blue: 0.70, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.84, green: 0.67, blue: 0.38, alpha: 1.0).cgColor
    ] as CFArray
    ctx.addPath(crescentPath)
    ctx.clip()
    if let moonGrad = CGGradient(colorsSpace: colorSpace, colors: goldColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            moonGrad,
            start: CGPoint(x: moonCenter.x - moonRadius, y: moonCenter.y + moonRadius),
            end: CGPoint(x: moonCenter.x + moonRadius, y: moonCenter.y - moonRadius),
            options: []
        )
    }
    // Carve out the inner shadow circle
    ctx.setBlendMode(.clear)
    let cutRadius = moonRadius * 0.87
    let cutCenter = CGPoint(x: moonCenter.x + moonRadius * 0.42, y: moonCenter.y + moonRadius * 0.26)
    ctx.fillEllipse(in: CGRect(x: cutCenter.x - cutRadius, y: cutCenter.y - cutRadius, width: cutRadius * 2, height: cutRadius * 2))
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Single luminous breathing orb cradled inside the crescent
    let orbCenter = CGPoint(x: center.x + rect.width * 0.095, y: center.y + rect.width * 0.065)
    let orbHaloR = rect.width * 0.068
    ctx.setFillColor(NSColor(calibratedRed: 0.95, green: 0.84, blue: 0.60, alpha: 0.22).cgColor)
    ctx.fillEllipse(in: CGRect(x: orbCenter.x - orbHaloR, y: orbCenter.y - orbHaloR, width: orbHaloR * 2, height: orbHaloR * 2))

    let orbR = rect.width * 0.032
    ctx.setFillColor(NSColor(calibratedRed: 0.99, green: 0.94, blue: 0.82, alpha: 0.96).cgColor)
    ctx.fillEllipse(in: CGRect(x: orbCenter.x - orbR, y: orbCenter.y - orbR, width: orbR * 2, height: orbR * 2))

    // Subtle glass rim highlight on squircle border
    ctx.restoreGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.004))
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let png = renderIcon(size: px) {
        try png.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(name)"))
    }
}

print("Generated iconset at \(iconsetPath)")
