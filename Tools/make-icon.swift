import AppKit
import CoreGraphics

// App icon: a calm blue with a gentle light-to-deep fall, and ONE white hand-drawn symbol — a garage: a pitched
// roof, two walls, and a door with two slats, standing on the ground. 24-point grid, one 1.9 stroke with round
// ends, no fill, opaque on iPhone (TestFlight refuses transparency). Hand-drawn, because Apple's licence does not
// allow SF Symbols in app icons.   Run from the repo:  swift Tools/make-icon.swift
let top = CGColor(red: 0x3B / 255.0, green: 0x7B / 255.0, blue: 0xF0 / 255.0, alpha: 1)
let bottom = CGColor(red: 0x1E / 255.0, green: 0x55 / 255.0, blue: 0xD0 / 255.0, alpha: 1)
func symbol(_ ctx: CGContext) {
    // The roof: two slopes meeting a little off the middle, as if drawn by hand.
    let roof = CGMutablePath()
    roof.move(to: CGPoint(x: 2.9, y: 10.7))
    roof.addCurve(to: CGPoint(x: 12.05, y: 4.1), control1: CGPoint(x: 6.0, y: 8.7), control2: CGPoint(x: 9.1, y: 6.3))
    roof.addCurve(to: CGPoint(x: 21.1, y: 10.6), control1: CGPoint(x: 15.0, y: 6.2), control2: CGPoint(x: 18.1, y: 8.6))
    ctx.addPath(roof)
    // The walls.
    let walls = CGMutablePath()
    walls.move(to: CGPoint(x: 4.9, y: 9.6))
    walls.addCurve(to: CGPoint(x: 5.0, y: 20.0), control1: CGPoint(x: 5.05, y: 13.0), control2: CGPoint(x: 4.9, y: 16.6))
    walls.move(to: CGPoint(x: 19.1, y: 9.5))
    walls.addCurve(to: CGPoint(x: 19.0, y: 20.0), control1: CGPoint(x: 18.95, y: 13.0), control2: CGPoint(x: 19.1, y: 16.6))
    ctx.addPath(walls)
    // The door, open at the bottom, with two slats.
    let door = CGMutablePath()
    door.move(to: CGPoint(x: 8.2, y: 20.0))
    door.addCurve(to: CGPoint(x: 8.3, y: 13.3), control1: CGPoint(x: 8.15, y: 17.8), control2: CGPoint(x: 8.3, y: 15.5))
    door.addCurve(to: CGPoint(x: 15.75, y: 13.25), control1: CGPoint(x: 10.8, y: 13.15), control2: CGPoint(x: 13.3, y: 13.35))
    door.addCurve(to: CGPoint(x: 15.8, y: 20.0), control1: CGPoint(x: 15.7, y: 15.5), control2: CGPoint(x: 15.85, y: 17.8))
    door.move(to: CGPoint(x: 8.35, y: 15.55))
    door.addCurve(to: CGPoint(x: 15.7, y: 15.5), control1: CGPoint(x: 10.8, y: 15.65), control2: CGPoint(x: 13.3, y: 15.45))
    door.move(to: CGPoint(x: 8.3, y: 17.75))
    door.addCurve(to: CGPoint(x: 15.75, y: 17.8), control1: CGPoint(x: 10.8, y: 17.7), control2: CGPoint(x: 13.3, y: 17.9))
    ctx.addPath(door)
    // The ground.
    let ground = CGMutablePath()
    ground.move(to: CGPoint(x: 3.0, y: 20.1))
    ground.addCurve(to: CGPoint(x: 21.0, y: 20.0), control1: CGPoint(x: 9.0, y: 19.95), control2: CGPoint(x: 15.0, y: 20.15))
    ctx.addPath(ground)
    ctx.setLineWidth(1.9); ctx.strokePath()
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.saveGState()
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.clip() } else { ctx.clip(to: rect) }
    let g = CGGradient(colorsSpace: cs, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    ctx.restoreGState()
    let share: CGFloat = 0.78, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off)   // flip so the 24 grid reads top-down like an SVG
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    symbol(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
