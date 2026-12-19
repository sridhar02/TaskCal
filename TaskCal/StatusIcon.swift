import AppKit

/// Menu bar icon: plain template calendar, or a calendar on a rounded
/// background filled with the first unfinished task's color.
enum StatusIcon {
    static func image(color: NSColor?) -> NSImage {
        let base = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)

        guard let color else {
            let plain = NSImage(systemSymbolName: "calendar", accessibilityDescription: "TaskCal")?
                .withSymbolConfiguration(base) ?? NSImage()
            plain.isTemplate = true
            return plain
        }

        let glyphColor: NSColor = isLight(color) ? .black : .white
        let config = base.applying(NSImage.SymbolConfiguration(paletteColors: [glyphColor]))
        let symbol = NSImage(systemSymbolName: "calendar", accessibilityDescription: "TaskCal")?
            .withSymbolConfiguration(config) ?? NSImage()

        let size = NSSize(width: 24, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let bg = NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 0.5), xRadius: 4, yRadius: 4)
            color.setFill()
            bg.fill()
            let s = symbol.size
            symbol.draw(in: NSRect(x: (rect.width - s.width) / 2,
                                   y: (rect.height - s.height) / 2,
                                   width: s.width, height: s.height))
            return true
        }
        image.isTemplate = false
        return image
    }

    static func isLight(_ color: NSColor) -> Bool {
        guard let c = color.usingColorSpace(.sRGB) else { return false }
        let lum = 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
        return lum > 0.6
    }
}
