import AppKit

enum MenuBarIcon {
    /// Original template icon: a single rounded toggle with its knob on the right.
    static func make() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setShouldAntialias(true)

            let trackRect = NSRect(x: 1.4, y: 4.6, width: 15.2, height: 8.8)
            let track = NSBezierPath(roundedRect: trackRect, xRadius: 4.4, yRadius: 4.4)
            track.lineWidth = 1.7
            NSColor.black.setStroke()
            track.stroke()

            let knob = NSBezierPath(ovalIn: NSRect(x: 10.7, y: 7.3, width: 3.6, height: 3.6))
            NSColor.black.setFill()
            knob.fill()

            // Small tick at the left end keeps the icon readable at 1x.
            let tick = NSBezierPath(ovalIn: NSRect(x: 4.2, y: 8.35, width: 1.5, height: 1.5))
            tick.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
