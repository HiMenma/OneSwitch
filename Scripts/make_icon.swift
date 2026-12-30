import AppKit
import CoreGraphics

// Renders the original OneSwitch app icon into the asset catalog.
// Usage: swift Scripts/make_icon.swift

let outputDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("OneSwitch/Resources/Assets.xcassets/AppIcon.appiconset")

func makeBaseImage() -> NSImage {
    let size = NSSize(width: 1024, height: 1024)
    return NSImage(size: size, flipped: false) { _ in
        guard let context = NSGraphicsContext.current?.cgContext else { return false }
        context.setShouldAntialias(true)
        context.interpolationQuality = .high

        let colorSpace = CGColorSpaceCreateDeviceRGB()

        // Icon tile with transparent margin, continuous-looking rounded corners.
        let tileRect = CGRect(x: 72, y: 72, width: 880, height: 880)
        let tilePath = CGPath(roundedRect: tileRect, cornerWidth: 206, cornerHeight: 206, transform: nil)
        context.saveGState()
        context.addPath(tilePath)
        context.clip()

        let backgroundColors = [
            CGColor(colorSpace: colorSpace, components: [0.245, 0.175, 0.105, 1.0])!,
            CGColor(colorSpace: colorSpace, components: [0.060, 0.048, 0.040, 1.0])!
        ] as CFArray
        let backgroundGradient = CGGradient(colorsSpace: colorSpace, colors: backgroundColors, locations: [0.0, 1.0])!
        context.drawLinearGradient(
            backgroundGradient,
            start: CGPoint(x: 220, y: 960),
            end: CGPoint(x: 820, y: 120),
            options: []
        )

        // Warm light pool behind the main toggle.
        let glowColors = [
            CGColor(colorSpace: colorSpace, components: [1.0, 0.70, 0.34, 0.28])!,
            CGColor(colorSpace: colorSpace, components: [1.0, 0.70, 0.34, 0.0])!
        ] as CFArray
        let glowGradient = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0])!
        context.drawRadialGradient(
            glowGradient,
            startCenter: CGPoint(x: 512, y: 700),
            startRadius: 20,
            endCenter: CGPoint(x: 512, y: 700),
            endRadius: 460,
            options: []
        )

        // Subtle top-left sheen.
        let sheenColors = [
            CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.16])!,
            CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.0])!
        ] as CFArray
        let sheenGradient = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0])!
        context.drawLinearGradient(
            sheenGradient,
            start: CGPoint(x: 180, y: 920),
            end: CGPoint(x: 560, y: 560),
            options: []
        )
        context.restoreGState()

        // Inner rim highlight.
        context.saveGState()
        let rimRect = tileRect.insetBy(dx: 10, dy: 10)
        let rimPath = CGPath(roundedRect: rimRect, cornerWidth: 196, cornerHeight: 196, transform: nil)
        context.addPath(rimPath)
        context.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 0.93, 0.84, 0.22])!)
        context.setLineWidth(5)
        context.strokePath()
        context.restoreGState()

        // Lower toggle (off): soft glass capsule with knob on the left.
        let lowerTrack = CGRect(x: 252, y: 292, width: 436, height: 156)
        context.saveGState()
        context.addPath(CGPath(roundedRect: lowerTrack, cornerWidth: 78, cornerHeight: 78, transform: nil))
        context.clip()
        context.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.11])!)
        context.fill(lowerTrack)
        context.restoreGState()

        let lowerKnob = CGRect(x: 326, y: 338, width: 64, height: 64)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.35])!)
        context.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 0.97, 0.92, 0.72])!)
        context.fillEllipse(in: lowerKnob)
        context.restoreGState()

        // Main toggle (on): amber capsule with a glass knob on the right.
        let mainTrack = CGRect(x: 196, y: 504, width: 632, height: 276)
        context.saveGState()
        context.addPath(CGPath(roundedRect: mainTrack, cornerWidth: 138, cornerHeight: 138, transform: nil))
        context.clip()
        let amberColors = [
            CGColor(colorSpace: colorSpace, components: [1.0, 0.80, 0.46, 1.0])!,
            CGColor(colorSpace: colorSpace, components: [0.94, 0.56, 0.14, 1.0])!
        ] as CFArray
        let amberGradient = CGGradient(colorsSpace: colorSpace, colors: amberColors, locations: [0.0, 1.0])!
        context.drawLinearGradient(
            amberGradient,
            start: CGPoint(x: 300, y: 800),
            end: CGPoint(x: 760, y: 500),
            options: []
        )
        // Top gloss on the amber track.
        let glossColors = [
            CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.32])!,
            CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.0])!
        ] as CFArray
        let glossGradient = CGGradient(colorsSpace: colorSpace, colors: glossColors, locations: [0.0, 1.0])!
        context.drawLinearGradient(
            glossGradient,
            start: CGPoint(x: 512, y: 782),
            end: CGPoint(x: 512, y: 650),
            options: []
        )
        context.restoreGState()

        // Knob shadow + glass knob.
        let knobRect = CGRect(x: 566, y: 542, width: 200, height: 200)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: CGColor(colorSpace: colorSpace, components: [0.18, 0.08, 0.0, 0.45])!)
        context.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 0.98, 0.94, 0.96])!)
        context.fillEllipse(in: knobRect)
        context.restoreGState()

        context.saveGState()
        context.addEllipse(in: knobRect)
        context.clip()
        let knobColors = [
            CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.95])!,
            CGColor(colorSpace: colorSpace, components: [0.98, 0.91, 0.80, 0.80])!
        ] as CFArray
        let knobGradient = CGGradient(colorsSpace: colorSpace, colors: knobColors, locations: [0.0, 1.0])!
        context.drawLinearGradient(
            knobGradient,
            start: CGPoint(x: 640, y: 740),
            end: CGPoint(x: 690, y: 548),
            options: []
        )
        // Small refraction arc.
        context.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.75])!)
        context.setLineWidth(8)
        context.addArc(center: CGPoint(x: 666, y: 642), radius: 68, startAngle: .pi * 0.62, endAngle: .pi * 1.08, clockwise: false)
        context.strokePath()
        context.restoreGState()

        // Tiny accent dot on the left of the main track.
        context.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 0.98, 0.92, 0.65])!)
        context.fillEllipse(in: CGRect(x: 286, y: 630, width: 24, height: 24))

        return true
    }
}

func writePNG(image: NSImage, pixelSize: Int, to url: URL) {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }
    bitmap.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize), from: .zero, operation: .copy, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()
    if let data = bitmap.representation(using: .png, properties: [:]) {
        try? data.write(to: url)
    }
}

let base = makeBaseImage()
let sizes = [16, 32, 64, 128, 256, 512, 1024]
for size in sizes {
    let url = outputDirectory.appendingPathComponent("icon_\(size).png")
    writePNG(image: base, pixelSize: size, to: url)
    print("wrote \(url.lastPathComponent)")
}
