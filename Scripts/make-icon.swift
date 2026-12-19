import AppKit
import CoreText

// w.1 app icon generator per brand spec:
// tile #1C1B19, ink #F5F0E6, wordmark 70-75% of tile width (enlarged ~18%
// over the original screenshot mark), optical centering by ink centroid,
// period enlarged 20%, flat (no shadow/gradient/border), macOS rounded square.
// Small sizes get a hairline stroke compensation so serifs stay legible in
// the Dock at 32/64px. Renders every iconset size vector-crisp.

let tileColor = NSColor(srgbRed: 0x1C / 255, green: 0x1B / 255, blue: 0x19 / 255, alpha: 1)
let inkColor = NSColor(srgbRed: 0xF5 / 255, green: 0xF0 / 255, blue: 0xE6 / 255, alpha: 1)
let wordmarkFraction: CGFloat = 0.73
let periodScale: CGFloat = 1.20
let tileRadiusFraction: CGFloat = 229.0 / 1024.0

func serifFont(_ size: CGFloat) -> NSFont {
    let base = NSFont.systemFont(ofSize: size)
    let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
    return NSFont(descriptor: descriptor, size: size) ?? base
}

func wordmark(fontSize: CGFloat, stroke: CGFloat, ctx: CGContext) -> (CTLine, CGRect) {
    let font = serifFont(fontSize)
    let dotFont = serifFont(fontSize * periodScale)
    let attr = NSMutableAttributedString(string: "w.1", attributes: [
        .font: font,
        .foregroundColor: inkColor
    ])
    attr.addAttribute(.font, value: dotFont, range: NSRange(location: 1, length: 1))
    if stroke != 0 {
        attr.addAttribute(.strokeWidth, value: stroke, range: NSRange(location: 0, length: 3))
        attr.addAttribute(.strokeColor, value: inkColor, range: NSRange(location: 0, length: 3))
    }
    let line = CTLineCreateWithAttributedString(attr)
    return (line, CTLineGetImageBounds(line, ctx))
}

func makeContext(_ width: Int, _ height: Int) -> CGContext {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    return CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

// Ink centroid of the wordmark alone, for optical (visual weight) centering.
func inkCentroid(bounds: CGRect, line: CTLine) -> CGPoint {
    let w = Int(ceil(bounds.width)) + 4
    let h = Int(ceil(bounds.height)) + 4
    let ctx = makeContext(max(w, 4), max(h, 4))
    ctx.textPosition = CGPoint(x: 2 - bounds.minX, y: 2 - bounds.minY)
    CTLineDraw(line, ctx)
    guard let data = ctx.data else { return CGPoint(x: bounds.midX, y: bounds.midY) }
    let ptr = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
    var sumX: CGFloat = 0, sumY: CGFloat = 0, sumW: CGFloat = 0
    for y in 0..<h {
        for x in 0..<w {
            let a = CGFloat(ptr[(y * w + x) * 4 + 3]) / 255
            if a > 0.05 {
                sumX += CGFloat(x) * a
                sumY += CGFloat(y) * a
                sumW += a
            }
        }
    }
    guard sumW > 0 else { return CGPoint(x: bounds.midX, y: bounds.midY) }
    return CGPoint(x: sumX / sumW - 2 + bounds.minX, y: sumY / sumW - 2 + bounds.minY)
}

func render(size: Int, stroke: CGFloat) -> CGContext {
    let ctx = makeContext(size, size)
    let s = CGFloat(size)
    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
    let radius = s * tileRadiusFraction
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s),
                       cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setFillColor(tileColor.cgColor)
    ctx.fillPath()

    let (_, probe) = wordmark(fontSize: s * 0.4, stroke: stroke, ctx: ctx)
    let fontSize = s * 0.4 * (s * wordmarkFraction) / probe.width
    let (line, bounds) = wordmark(fontSize: fontSize, stroke: stroke, ctx: ctx)
    let centroid = inkCentroid(bounds: bounds, line: line)
    // Blend bbox center with ink centroid: pure centroid over-corrects for
    // the tall "1" and reads off-center; the blend keeps optical balance.
    let anchor = CGPoint(x: (bounds.midX + centroid.x) / 2, y: (bounds.midY + centroid.y) / 2)
    ctx.textPosition = CGPoint(x: s / 2 - anchor.x, y: s / 2 - anchor.y)
    CTLineDraw(line, ctx)
    return ctx
}

func writePNG(_ ctx: CGContext, to path: String) {
    guard let image = ctx.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { exit(1) }
    try? png.write(to: URL(fileURLWithPath: path))
}

let fm = FileManager.default
let iconset = "build/AppIcon.iconset"
try? fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)

// Stroke compensation in % of font point size: hairlines survive Dock sizes.
let sizes: [(Int, String, CGFloat)] = [
    (16, "icon_16x16", -5), (32, "icon_16x16@2x", -5),
    (32, "icon_32x32", -4), (64, "icon_32x32@2x", -4),
    (128, "icon_128x128", -2), (256, "icon_128x128@2x", -2),
    (256, "icon_256x256", 0), (512, "icon_256x256@2x", 0),
    (512, "icon_512x512", 0), (1024, "icon_512x512@2x", 0)
]
for (size, name, stroke) in sizes {
    writePNG(render(size: size, stroke: stroke), to: "\(iconset)/\(name).png")
}
writePNG(render(size: 1024, stroke: 0), to: "Resources/icon-master.png")

print("wordmark width fraction: \(wordmarkFraction)")
print("period scale: \(periodScale)")
print("tile: #1C1B19  ink: #F5F0E6")
print("wrote Resources/icon-master.png and \(iconset)")