import AppKit

let folder = URL(filePath: CommandLine.arguments[1])
let dev = CommandLine.arguments[2] == "debug"
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)!
        let factor = CGFloat(pixels) / 128
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let base = NSBezierPath(roundedRect: NSRect(x: 10, y: 10, width: 108, height: 108),
                                xRadius: 25, yRadius: 25)
        NSGradient(starting: NSColor(srgbRed: 0.18, green: 0.57, blue: 1, alpha: 1),
                   ending: NSColor(srgbRed: 0.05, green: 0.2, blue: 0.76, alpha: 1))!.draw(in: base, angle: -90)
        for (row, positions) in [[39, 56, 88], [39, 72, 89], [55, 72, 89]].enumerated() {
            let y = CGFloat(40 + row * 24)
            NSColor.white.withAlphaComponent(0.65).setFill()
            NSRect(x: 26, y: y - 2, width: 76, height: 4).fill()
            NSColor.white.setFill()
            for x in positions {
                NSBezierPath(roundedRect: NSRect(x: CGFloat(x - 7), y: y - 10, width: 14, height: 20),
                             xRadius: 6, yRadius: 6).fill()
            }
        }
        if dev {
            NSColor.systemOrange.setFill()
            NSBezierPath(roundedRect: NSRect(x: 59, y: 4, width: 65, height: 32),
                         xRadius: 10, yRadius: 10).fill()
            ("DEV" as NSString).draw(at: NSPoint(x: 68, y: 8), withAttributes: [
                .font: NSFont.systemFont(ofSize: 20, weight: .black), .foregroundColor: NSColor.black
            ])
        }
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try image.representation(using: .png, properties: [:])!.write(to: folder.appending(path: filename))
    }
}
