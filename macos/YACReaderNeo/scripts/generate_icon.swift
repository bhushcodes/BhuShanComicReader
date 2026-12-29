import AppKit
import Foundation

// Renders a 1024x1024 Neo-Brutalist comic reader icon to PNG path given as arg 1
let outPath = CommandLine.arguments.dropFirst().first ?? "/tmp/appicon_1024.png"
let size = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: 1.0
    )
}

// Background rounded square (#F5F0E8)
let bgRect = CGRect(x: 56, y: 56, width: 912, height: 912)
let shadowRect = CGRect(x: 84, y: 28, width: 912, height: 912)

color(0x171717).setFill()
NSBezierPath(roundedRect: shadowRect, xRadius: 160, yRadius: 160).fill()

color(0xFFD84D).setFill()
let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: 160, yRadius: 160)
bgPath.fill()
color(0x171717).setStroke()
bgPath.lineWidth = 36
bgPath.stroke()

// Comic Book Page Card (#FFFFFF with hard shadow)
let cardShadow = CGRect(x: 248, y: 176, width: 560, height: 640)
color(0x171717).setFill()
NSBezierPath(roundedRect: cardShadow, xRadius: 28, yRadius: 28).fill()

let cardRect = CGRect(x: 216, y: 208, width: 560, height: 640)
color(0xFFFFFF).setFill()
let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 28, yRadius: 28)
cardPath.fill()
color(0x171717).setStroke()
cardPath.lineWidth = 28
cardPath.stroke()

// Comic Panels inside page
let topPanel = CGRect(x: 264, y: 520, width: 464, height: 270)
color(0xFF6B6B).setFill()
let tpPath = NSBezierPath(rect: topPanel)
tpPath.fill()
color(0x171717).setStroke()
tpPath.lineWidth = 20
tpPath.stroke()

let leftPanel = CGRect(x: 264, y: 260, width: 220, height: 230)
color(0x7AA7FF).setFill()
let lpPath = NSBezierPath(rect: leftPanel)
lpPath.fill()
lpPath.lineWidth = 20
lpPath.stroke()

let rightPanel = CGRect(x: 508, y: 260, width: 220, height: 230)
color(0xA8E6CF).setFill()
let rpPath = NSBezierPath(rect: rightPanel)
rpPath.fill()
rpPath.lineWidth = 20
rpPath.stroke()

// Bold "Y" badge in top panel
let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 170, weight: .black),
    .foregroundColor: color(0x171717)
]
let text = NSAttributedString(string: "BCR", attributes: attrs)
let tSize = text.size()
text.draw(at: NSPoint(x: topPanel.midX - tSize.width / 2, y: topPanel.midY - tSize.height / 2))

NSGraphicsContext.restoreGraphicsState()

if let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: URL(fileURLWithPath: outPath))
}
