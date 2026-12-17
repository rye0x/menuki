// Draws the 1024px app icon: a soft squircle with a two-tone usage ring.
// Usage: swift Tools/make-icon.swift out.png
import AppKit

let SIZE: CGFloat = 1024
let TILE_INSET: CGFloat = 100
let TEAL = NSColor(srgbRed: 0.19, green: 0.69, blue: 0.78, alpha: 1)
let INDIGO = NSColor(srgbRed: 0.36, green: 0.35, blue: 0.84, alpha: 1)

func drawTile(in rect: CGRect) {
    let path = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    NSColor.white.setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: NSColor(white: 1, alpha: 1), ending: NSColor(white: 0.90, alpha: 1))!
        .draw(in: path, angle: -90)
}

func drawArc(center: CGPoint, radius: CGFloat, from start: CGFloat, to end: CGFloat, color: NSColor, width: CGFloat) {
    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
    arc.lineWidth = width
    arc.lineCapStyle = .round
    color.setStroke()
    arc.stroke()
}

let image = NSImage(size: NSSize(width: SIZE, height: SIZE), flipped: false) { _ in
    let tile = CGRect(x: TILE_INSET, y: TILE_INSET, width: SIZE - 2 * TILE_INSET, height: SIZE - 2 * TILE_INSET)
    drawTile(in: tile)
    let center = CGPoint(x: tile.midX, y: tile.midY)
    let radius = tile.width * 0.30
    let width = tile.width * 0.085
    drawArc(center: center, radius: radius, from: 90, to: -270, color: NSColor(white: 0, alpha: 0.07), width: width)
    drawArc(center: center, radius: radius, from: 90, to: -60, color: TEAL, width: width)
    drawArc(center: center, radius: radius, from: -100, to: -205, color: INDIGO, width: width)
    let dot = tile.width * 0.075
    NSColor(white: 0.15, alpha: 1).setFill()
    NSBezierPath(ovalIn: CGRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)).fill()
    return true
}

let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
