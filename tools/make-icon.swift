// Draws the app icon: a white card on a deep red-to-orange gradient, with a heavy rounded "M" and four dots in
// the colours the app uses for Catalan, Italian, Spanish and English. 1024×1024, opaque (no transparency).
// Run: swift tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit
import CoreText
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Background: wine red at the bottom left to warm orange at the top right, with a soft glow.
let warm = CGGradient(colorsSpace: space, colors: [rgb(0x5E1224), rgb(0xB32B2E), rgb(0xF08A3C)] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(warm, start: CGPoint(x: 0, y: 0), end: CGPoint(x: S, y: S), options: [])
let glow = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.20), rgb(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 800, y: 880), startRadius: 0, endCenter: CGPoint(x: 800, y: 880), endRadius: 700, options: [])

// The card: a dictionary page, slightly lifted.
let card = CGRect(x: 212, y: 212, width: 600, height: 600)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 50, color: rgb(0x2A0610, 0.45))
ctx.addPath(CGPath(roundedRect: card, cornerWidth: 110, cornerHeight: 110, transform: nil))
ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillPath()
ctx.restoreGState()

// "M", rounded and heavy, in wine red.
let base = NSFont.systemFont(ofSize: 330, weight: .black)
let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: 330) ?? base
let line = CTLineCreateWithAttributedString(NSAttributedString(string: "M", attributes: [.font: font, .foregroundColor: rgb(0x5E1224)]))
let b = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
ctx.textPosition = CGPoint(x: card.midX - b.midX, y: card.midY + 50 - b.midY)
CTLineDraw(line, ctx)

// Four dots: Catalan, Italian, Spanish, English.
let dots: [UInt32] = [0xDB8C00, 0x29944F, 0xCC332E, 0x336BCC]
let r: CGFloat = 30, gap: CGFloat = 34
let total = CGFloat(dots.count) * 2 * r + CGFloat(dots.count - 1) * gap
for (i, hex) in dots.enumerated() {
    let x = card.midX - total / 2 + r + CGFloat(i) * (2 * r + gap)
    ctx.addEllipse(in: CGRect(x: x - r, y: card.minY + 140 - r, width: 2 * r, height: 2 * r))
    ctx.setFillColor(rgb(hex)); ctx.fillPath()
}

let image = ctx.makeImage()!
let outs = CommandLine.arguments.dropFirst().isEmpty ? ["icon.png"] : Array(CommandLine.arguments.dropFirst())
for out in outs {
    let dest = CGImageDestinationCreateWithURL(URL(filePath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(out)")
}
