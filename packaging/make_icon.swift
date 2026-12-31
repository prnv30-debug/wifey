import AppKit
import CoreGraphics

// Draws the Wifey app icon at every iconset size.
// Usage: swift make_icon.swift <output.iconset>

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset")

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
    ("icon_512x512@2x.png", 1024),
]

func drawIcon(pixels: Int) -> Data? {
    let size = CGFloat(pixels)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    guard let gctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = gctx
    let ctx = gctx.cgContext
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

    // Rounded red tile with a soft diagonal gradient.
    let inset = size * 0.055
    let tile = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = size * 0.225
    let tilePath = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(tilePath)
    ctx.clip()
    let colors = [
        CGColor(red: 1.00, green: 0.40, blue: 0.36, alpha: 1.0),
        CGColor(red: 0.87, green: 0.13, blue: 0.13, alpha: 1.0),
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: size * 0.15, y: size * 0.95),
            end: CGPoint(x: size * 0.85, y: size * 0.05),
            options: []
        )
    }
    ctx.resetClip()

    // White Wi-Fi glyph: a dot with three rounded arcs above it.
    let cx = size * 0.5
    let cy = size * 0.305
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round)
    ctx.setLineWidth(size * 0.062)
    let radii: [CGFloat] = [0.15, 0.27, 0.39]
    let start = CGFloat.pi * 0.22
    let end = CGFloat.pi * 0.78
    for r in radii {
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: size * r, startAngle: start, endAngle: end, clockwise: false)
        ctx.strokePath()
    }
    let dot = size * 0.058
    ctx.fillEllipse(in: CGRect(x: cx - dot, y: cy - dot, width: dot * 2, height: dot * 2))

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
for (name, pixels) in specs {
    guard let data = drawIcon(pixels: pixels) else {
        fputs("Could not draw icon \(name)\n", stderr)
        exit(1)
    }
    try data.write(to: outDir.appendingPathComponent(name))
}
print("iconset ready: \(outDir.path)")
