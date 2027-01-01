// Draws the app icon: a dictionary with a coloured thumb tab for each of the five languages, on cream. 1024×1024, opaque.
// Run: swift tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon.png
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 2 else {
    print("usage: swift tools/make-icon.swift <file.png>")
    exit(2)
}

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func colour(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, 1])! }
func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat = 0, _ fill: CGColor) {
    ctx.setFillColor(fill)
    ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
}

let cream = colour(0.985, 0.955, 0.895), ink = colour(0.13, 0.15, 0.27)
// Catalan, Italian, Spanish, French, English.
let languages = [colour(0.95, 0.67, 0.13), colour(0.20, 0.62, 0.40), colour(0.85, 0.27, 0.22), colour(0.50, 0.38, 0.82), colour(0.24, 0.49, 0.86)]

box(0, 0, 1024, 1024, cream)
for (i, tab) in languages.enumerated() { box(650, 712 - CGFloat(i) * 124, 220, 100, radius: 32, tab) }
box(200, 174, 578, 664, radius: 44, colour(1, 1, 1))  // the pages
box(154, 154, 584, 704, radius: 54, ink)  // the cover
box(232, 154, 16, 704, colour(0.24, 0.27, 0.44))  // the fold by the spine

// The "m" of Mots, centred on the cover.
let font = CTFontCreateWithName("Georgia-Bold" as CFString, 400, nil)
var character: UniChar = 109, glyph = CGGlyph()
CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
let m = CTFontCreatePathForGlyph(font, glyph, nil)!
ctx.translateBy(x: 492 - m.boundingBox.midX, y: 506 - m.boundingBox.midY)
ctx.addPath(m)
ctx.setFillColor(cream)
ctx.fillPath()

let url = URL(filePath: CommandLine.arguments[1])
let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(file, ctx.makeImage()!, nil)
guard CGImageDestinationFinalize(file) else { fatalError("could not write \(url.path)") }
