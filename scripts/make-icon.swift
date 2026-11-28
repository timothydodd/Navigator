// Renders Navigator's app icon at 1024×1024.
// Usage: swift scripts/make-icon.swift <output.png>
// (scripts/make-icon.sh turns it into Resources/AppIcon.icns)
import AppKit

let size: CGFloat = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon-1024.png"

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
    let ns = NSGraphicsContext(bitmapImageRep: rep)
else { fatalError("Could not create bitmap") }

NSGraphicsContext.current = ns
let ctx = ns.cgContext
let space = CGColorSpaceCreateDeviceRGB()

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: r, green: g, blue: b, alpha: a)
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Rect with only the top corners rounded (for folder tabs). CG origin is bottom-left.
func topRoundedRect(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: r.minX, y: r.minY))
    p.addLine(to: CGPoint(x: r.minX, y: r.maxY - radius))
    p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX + radius, y: r.maxY), radius: radius)
    p.addLine(to: CGPoint(x: r.maxX - radius, y: r.maxY))
    p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX, y: r.maxY - radius), radius: radius)
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
    p.closeSubpath()
    return p
}

func fillGradient(_ path: CGPath, top: CGColor, bottom: CGColor, in rect: CGRect) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    ctx.restoreGState()
}

ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

// 1. Tile: macOS icon grid — 824pt body centred in 1024, with a soft drop shadow.
let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let tile = roundedRect(tileRect, 185)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0, 0, 0, 0.35))
ctx.addPath(tile)
ctx.setFillColor(color(0.10, 0.36, 0.86))
ctx.fillPath()
ctx.restoreGState()
fillGradient(tile, top: color(0.27, 0.58, 1.00), bottom: color(0.07, 0.29, 0.78), in: tileRect)

// 2. Folder back panel with two tabs on top (the "tabs" in Navigator).
let backRect = CGRect(x: 232, y: 270, width: 560, height: 400)
let backColorTop = color(0.80, 0.89, 1.00)
let backColorBottom = color(0.66, 0.79, 0.98)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: color(0, 0.1, 0.35, 0.35))
// Inactive tab (behind, slightly darker).
let tab2 = topRoundedRect(CGRect(x: 424, y: 640, width: 176, height: 78), 26)
fillGradient(tab2, top: color(0.62, 0.76, 0.97), bottom: color(0.55, 0.70, 0.95), in: CGRect(x: 424, y: 640, width: 176, height: 78))
// Active tab, joined to the back panel.
let tab1 = topRoundedRect(CGRect(x: 232, y: 640, width: 186, height: 90), 28)
fillGradient(tab1, top: backColorTop, bottom: backColorTop, in: CGRect(x: 232, y: 640, width: 186, height: 90))
ctx.restoreGState()

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: color(0, 0.1, 0.35, 0.30))
fillGradient(roundedRect(backRect, 36), top: backColorTop, bottom: backColorBottom, in: backRect)
ctx.restoreGState()
// Re-cover the seam between the active tab and the back panel.
fillGradient(CGPath(rect: CGRect(x: 232, y: 630, width: 186, height: 50), transform: nil),
             top: backColorTop, bottom: backColorTop, in: CGRect(x: 232, y: 630, width: 186, height: 50))

// 3. Folder front panel.
let frontRect = CGRect(x: 232, y: 270, width: 560, height: 330)
let front = roundedRect(frontRect, 36)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 22, color: color(0, 0.12, 0.40, 0.28))
ctx.addPath(front)
ctx.setFillColor(color(1, 1, 1))
ctx.fillPath()
ctx.restoreGState()
fillGradient(front, top: color(1.00, 1.00, 1.00), bottom: color(0.89, 0.94, 1.00), in: frontRect)

// 4. Compass on the folder front.
let center = CGPoint(x: frontRect.midX, y: frontRect.midY - 4)
let ringRadius: CGFloat = 104
ctx.setStrokeColor(color(0.11, 0.39, 0.90))
ctx.setLineWidth(18)
ctx.strokeEllipse(in: CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2))

// Tick marks at N/E/S/W.
ctx.setLineCap(.round)
ctx.setLineWidth(10)
for i in 0..<4 {
    let angle = CGFloat(i) * .pi / 2
    let inner = ringRadius - 30, outer = ringRadius - 16
    ctx.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
    ctx.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
}
ctx.strokePath()

// Needle pointing north-east: warm half forward, blue-grey half back.
ctx.saveGState()
ctx.translateBy(x: center.x, y: center.y)
ctx.rotate(by: -.pi / 4)
let length: CGFloat = 78, halfWidth: CGFloat = 24
let northHalf = CGMutablePath()
northHalf.move(to: CGPoint(x: 0, y: length))
northHalf.addLine(to: CGPoint(x: halfWidth, y: 0))
northHalf.addLine(to: CGPoint(x: -halfWidth, y: 0))
northHalf.closeSubpath()
ctx.addPath(northHalf)
ctx.setFillColor(color(1.00, 0.42, 0.24))
ctx.fillPath()
let southHalf = CGMutablePath()
southHalf.move(to: CGPoint(x: 0, y: -length))
southHalf.addLine(to: CGPoint(x: halfWidth, y: 0))
southHalf.addLine(to: CGPoint(x: -halfWidth, y: 0))
southHalf.closeSubpath()
ctx.addPath(southHalf)
ctx.setFillColor(color(0.42, 0.52, 0.68))
ctx.fillPath()
ctx.restoreGState()

// Centre pin.
ctx.setFillColor(color(1, 1, 1))
ctx.fillEllipse(in: CGRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22))
ctx.setStrokeColor(color(0.11, 0.39, 0.90))
ctx.setLineWidth(5)
ctx.strokeEllipse(in: CGRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22))

NSGraphicsContext.current = nil
guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("PNG encode failed") }
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
