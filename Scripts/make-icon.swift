import AppKit
import CoreText

// Generates the w.1 app icon master: rounded dark tile, white serif wordmark
// occupying 75% of the tile width. Optional argument: reference image to
// sample the tile/text colors from; otherwise baked brand constants are used.

let size = 1024
let tileRadius: CGFloat = 229
let wordmarkFraction: CGFloat = 0.75

var tileColor = NSColor(srgbRed: 0x25 / 255, green: 0x25 / 255, blue: 0x25 / 255, alpha: 1)
var inkColor = NSColor(srgbRed: 0xFE / 255, green: 0xFE / 255, blue: 0xFE / 255, alpha: 1)

if CommandLine.arguments.count > 1,
   let ref = NSImage(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])),
   let cg = ref.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    let rep = NSBitmapImageRep(cgImage: cg)
    if let sampled = rep.colorAt(x: rep.pixelsWide / 2, y: Int(Double(rep.pixelsHigh) * 0.12)) {
        tileColor = sampled
    }
    var best: CGFloat = -1
    var bestColor = inkColor
    for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
        for x in stride(from: 0, to: rep.pixelsWide, by: 3) {
            guard let c = rep.colorAt(x: x, y: y) else { continue }
            let lum = 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
            if lum > best { best = lum; bestColor = c }
        }
    }
    inkColor = bestColor
    print("sampled tile=\(tileColor) ink=\(inkColor)")
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
let tile = CGPath(roundedRect: CGRect(x: 0, y: 0, width: size, height: size),
                  cornerWidth: tileRadius, cornerHeight: tileRadius, transform: nil)
ctx.addPath(tile)
ctx.setFillColor(tileColor.cgColor)
ctx.fillPath()

func wordmark(fontSize: CGFloat) -> (CTLine, CGRect) {
    let base = NSFont.systemFont(ofSize: fontSize)
    let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
    let font = NSFont(descriptor: descriptor, size: fontSize) ?? base
    let attr = NSAttributedString(string: "w.1", attributes: [
        .font: font,
        .foregroundColor: inkColor
    ])
    let line = CTLineCreateWithAttributedString(attr)
    return (line, CTLineGetImageBounds(line, ctx))
}

let (_, probe) = wordmark(fontSize: 400)
let scaled = 400 * (CGFloat(size) * wordmarkFraction) / probe.width
let (line, bounds) = wordmark(fontSize: scaled)
ctx.textPosition = CGPoint(x: CGFloat(size) / 2 - bounds.midX, y: CGFloat(size) / 2 - bounds.midY)
CTLineDraw(line, ctx)

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
let out = URL(fileURLWithPath: "Resources/icon-master.png")
try png.write(to: out)
print("wordmark width fraction: \(bounds.width / CGFloat(size))")
print("wrote \(out.path)")