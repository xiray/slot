import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let variants: [(name: String, points: Int, scale: Int)] = [
    ("icon_16x16.png", 16, 1),
    ("icon_16x16@2x.png", 16, 2),
    ("icon_32x32.png", 32, 1),
    ("icon_32x32@2x.png", 32, 2),
    ("icon_128x128.png", 128, 1),
    ("icon_128x128@2x.png", 128, 2),
    ("icon_256x256.png", 256, 1),
    ("icon_256x256@2x.png", 256, 2),
    ("icon_512x512.png", 512, 1),
    ("icon_512x512@2x.png", 512, 2)
]

func render(pixels: Int) -> Data? {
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

    NSGraphicsContext.saveGraphicsState()
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = context
    let cg = context.cgContext
    let scale = CGFloat(pixels) / 1024.0
    cg.scaleBy(x: scale, y: scale)
    cg.setShouldAntialias(true)

    // Background card
    let cardRect = NSRect(x: 58, y: 58, width: 908, height: 908)
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 208, yRadius: 208)

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: NSColor.black.withAlphaComponent(0.28).cgColor)
    NSColor(calibratedRed: 0.32, green: 0.36, blue: 0.95, alpha: 1).setFill()
    cardPath.fill()
    cg.restoreGState()

    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.36, green: 0.47, blue: 1.0, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.62, green: 0.36, blue: 0.98, alpha: 1.0)
    )
    gradient?.draw(in: cardPath, angle: -55)

    // Soft highlight
    let highlight = NSBezierPath(ovalIn: NSRect(x: 120, y: 520, width: 620, height: 420))
    NSColor.white.withAlphaComponent(0.10).setFill()
    highlight.fill()

    // 3 x 3 grid of slots
    let cell: CGFloat = 148
    let spacing: CGFloat = 54
    let total = cell * 3 + spacing * 2
    let start = (1024 - total) / 2
    for row in 0..<3 {
        for col in 0..<3 {
            let index = row * 3 + col
            let rect = NSRect(
                x: start + CGFloat(col) * (cell + spacing),
                y: start + CGFloat(row) * (cell + spacing),
                width: cell,
                height: cell
            )
            let path = NSBezierPath(roundedRect: rect, xRadius: cell * 0.30, yRadius: cell * 0.30)
            if index == 4 {
                cg.saveGState()
                cg.setShadow(offset: .zero, blur: 42, color: NSColor.white.withAlphaComponent(0.55).cgColor)
                NSColor.white.withAlphaComponent(0.98).setFill()
                path.fill()
                cg.restoreGState()
                // Center dot
                let dot = NSBezierPath(ovalIn: rect.insetBy(dx: cell * 0.33, dy: cell * 0.33))
                NSColor(calibratedRed: 0.40, green: 0.42, blue: 0.98, alpha: 1).setFill()
                dot.fill()
            } else {
                NSColor.white.withAlphaComponent(0.34).setFill()
                path.fill()
            }
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for variant in variants {
    let pixels = variant.points * variant.scale
    guard let data = render(pixels: pixels) else {
        fatalError("Failed to render \(variant.name)")
    }
    try data.write(to: iconset.appendingPathComponent(variant.name))
}

print("Generated iconset at \(iconset.path)")
