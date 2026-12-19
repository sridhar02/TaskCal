// Draws the app icon at every size the asset catalog needs.
// Run from the repo root: swift scripts/make-icon.swift
import AppKit

let iconset = URL(fileURLWithPath: "TaskCal/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

/// Drawn on a 1024-point canvas with the origin at the bottom left.
func drawIcon() {
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: color(0x6B63FF), ending: color(0xA87AFA))!.draw(in: tile, angle: -45)

    // Calendar page with two binding tabs.
    NSColor.white.setFill()
    NSBezierPath(roundedRect: NSRect(x: 252, y: 232, width: 520, height: 520), xRadius: 96, yRadius: 96).fill()
    for x: CGFloat in [372, 604] {
        NSBezierPath(roundedRect: NSRect(x: x, y: 700, width: 48, height: 116), xRadius: 24, yRadius: 24).fill()
    }

    // Days as task-colored dots; the last one is checked off.
    let dots: [UInt32] = [0xFF6B6B, 0xF7C948, 0x3DD598, 0x5B8DEF, 0xF472B6]
    let centers = [(372, 592), (512, 592), (652, 592), (372, 432), (512, 432)]
    for (hex, c) in zip(dots, centers) {
        color(hex).setFill()
        NSBezierPath(ovalIn: NSRect(x: c.0 - 48, y: c.1 - 48, width: 96, height: 96)).fill()
    }
    color(0x6B63FF).setFill()
    NSBezierPath(ovalIn: NSRect(x: 578, y: 306, width: 252, height: 252)).fill()
    let check = NSBezierPath()
    check.move(to: NSPoint(x: 648, y: 430))
    check.line(to: NSPoint(x: 690, y: 388))
    check.line(to: NSPoint(x: 764, y: 476))
    check.lineWidth = 36
    check.lineCapStyle = .round
    check.lineJoinStyle = .round
    NSColor.white.setStroke()
    check.stroke()
}

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current!.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
        drawIcon()
        try rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: iconset.appendingPathComponent("Contents.json"))
