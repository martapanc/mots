// Draws the app icon: a flower with a petal for each language, in the app's colours, on warm cream. The petals go
// round in rainbow order, so that neighbours blend into clean colours where they overlap. 1024×1024, opaque.
// Run: swift tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

let cream = CGGradient(colorsSpace: space, colors: [rgb(0xFBE6C4), rgb(0xFFF8EA)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(cream, start: .zero, end: CGPoint(x: 0, y: S), options: [])

// Clockwise from the top: Catalan, Spanish, French, English, Italian. `blend`: the overlap with the next petal.
let petals: [(color: UInt32, blend: UInt32)] = [
    (0xF6A81C, 0xE8621A), (0xE0403A, 0x9C2466), (0x7D55D1, 0x3F3DA8), (0x3579E6, 0x137A86), (0x35AD66, 0x86A81E),
]
// A petal is a drop: round outside, and narrowing to a point just past the centre of the flower.
let drop = CGMutablePath()
drop.move(to: CGPoint(x: 0, y: -14))
drop.addCurve(to: CGPoint(x: 0, y: 392), control1: CGPoint(x: 212, y: 120), control2: CGPoint(x: 212, y: 392))
drop.addCurve(to: CGPoint(x: 0, y: -14), control1: CGPoint(x: -212, y: 392), control2: CGPoint(x: -212, y: 120))
drop.closeSubpath()

// The flower is a little taller above its centre than below: 476 centres it on the icon.
let paths = petals.indices.map { i in
    var place = CGAffineTransform(translationX: S / 2, y: 476).rotated(by: -CGFloat(i) * 2 * .pi / 5)
    return drop.copy(using: &place)!
}
for (path, petal) in zip(paths, petals) {
    ctx.addPath(path); ctx.setFillColor(rgb(petal.color)); ctx.fillPath()
}
for i in petals.indices {
    ctx.addPath(paths[i].intersection(paths[(i + 1) % 5])); ctx.setFillColor(rgb(petals[i].blend)); ctx.fillPath()
}

let image = ctx.makeImage()!
let outs = CommandLine.arguments.dropFirst().isEmpty ? ["icon.png"] : Array(CommandLine.arguments.dropFirst())
for out in outs {
    let dest = CGImageDestinationCreateWithURL(URL(filePath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(out)")
}
