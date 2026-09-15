import Foundation
import CoreGraphics
import ImageIO
import CoreText
import UniformTypeIdentifiers

// Channel 3 brand art generator — the source of every brand image in the app.
//
// Run:  swift Scripts/make-brand-art.swift <output-dir>
// then copy the tree over Channel3/Assets.xcassets. Output sizes match the asset
// catalogue exactly; regenerate rather than editing the PNGs by hand.
//
// The brief was "an icon a four-year-old would remember", which rules out the
// things that normally make an icon look considered: gradients on the subject,
// fine detail, texture, subtle palettes. What a small child remembers is a bold
// silhouette, flat saturated colour, and a number they can name. So the mark is
// a toy television with rabbit-ear antennae and a big 3 on the screen — the
// product name, literally, in the one glyph a four-year-old can already read.
//
// Everything is drawn from primitives here, so the art is regenerable and
// demonstrably original. Nothing is traced, sampled, or derived from
// third-party artwork.
//
//   sky blue ground   #12306E -> #0A1A3C
//   set (body/ears)   #FF4B3E
//   screen            #FFD34E
//   numeral + feet    #12224C

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let space = CGColorSpaceCreateDeviceRGB()

let bgTop    = rgb(0x12306E)
let bgBottom = rgb(0x0A1A3C)
let setRed   = rgb(0xFF4B3E)
let screenY  = rgb(0xFFD34E)
let inkNavy  = rgb(0x12224C)
let cream    = rgb(0xFFF3DE)

func makeContext(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                        bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high
    return ctx
}

func write(_ ctx: CGContext, to path: String) {
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(path)")
}

func roundedPath(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fill(_ ctx: CGContext, _ path: CGPath, _ color: CGColor) {
    ctx.addPath(path); ctx.setFillColor(color); ctx.fillPath()
}

/// A rabbit-ear antenna: a thick rod with a ball on the end. Drawn as a capsule
/// so it stays a clean shape at 400px wide, where a stroked line would thin out.
func antenna(from base: CGPoint, angle: CGFloat, length: CGFloat, thickness: CGFloat) -> (CGPath, CGPoint) {
    let tip = CGPoint(x: base.x + cos(angle) * length, y: base.y + sin(angle) * length)
    let path = CGMutablePath()
    let dx = -sin(angle) * thickness / 2, dy = cos(angle) * thickness / 2
    path.move(to: CGPoint(x: base.x + dx, y: base.y + dy))
    path.addLine(to: CGPoint(x: tip.x + dx, y: tip.y + dy))
    path.addArc(center: tip, radius: thickness / 2, startAngle: angle + .pi / 2,
                endAngle: angle - .pi / 2, clockwise: true)
    path.addLine(to: CGPoint(x: base.x - dx, y: base.y - dy))
    path.addArc(center: base, radius: thickness / 2, startAngle: angle - .pi / 2,
                endAngle: angle + .pi / 2, clockwise: true)
    path.closeSubpath()
    return (path, tip)
}

/// Draws the numeral 3 centred in `rect` and sized so its own optical bounds
/// fill the rect's height. Measured with a probe rather than scaling the
/// context, which keeps the glyph's curves at full rendering quality and makes
/// the resulting size exact instead of approximate.
func drawThree(_ ctx: CGContext, in rect: CGRect, color: CGColor) {
    // The glyph's own ink box, not the line's typographic metrics — line metrics
    // carry ascender and descender padding that a single digit never uses, which
    // would leave the numeral far smaller than the space given to it.
    func inkBox(_ size: CGFloat) -> (CTFont, CGGlyph, CGRect) {
        let font = CTFontCreateWithName("ArialRoundedMTBold" as CFString, size, nil)
        var glyph = CGGlyph()
        var ch = UniChar(("3" as UnicodeScalar).value)
        CTFontGetGlyphsForCharacters(font, &ch, &glyph, 1)
        var box = CGRect.zero
        withUnsafePointer(to: glyph) { g in
            box = CTFontGetBoundingRectsForGlyphs(font, .default, g, nil, 1)
        }
        return (font, glyph, box)
    }

    let probe: CGFloat = 100
    let (_, _, probeBox) = inkBox(probe)
    let (font, glyph, box) = inkBox(probe * rect.height / probeBox.height)

    let origin = CGPoint(x: rect.midX - box.width / 2 - box.minX,
                         y: rect.midY - box.height / 2 - box.minY)
    ctx.setFillColor(color)
    withUnsafePointer(to: glyph) { g in
        withUnsafePointer(to: origin) { o in
            CTFontDrawGlyphs(font, g, o, 1, ctx)
        }
    }
}

/// Draws the television mark to fill `box` (antennae, set, and feet included).
func drawMark(_ ctx: CGContext, box: CGRect, shadow: Bool) {
    let bodyH = box.height * 0.64
    let footH = box.height * 0.05
    let body = CGRect(x: box.minX, y: box.minY + footH,
                      width: box.width, height: bodyH)
    let bodyRadius = body.height * 0.17

    // Antennae first, so the set overlaps their base.
    let earBase = CGPoint(x: body.midX, y: body.maxY - body.height * 0.06)
    let earLen = box.height * 0.34
    let earThick = box.width * 0.045
    let knob = earThick * 1.15
    for angle in [CGFloat.pi * 0.72, CGFloat.pi * 0.28] {
        let (rod, tip) = antenna(from: earBase, angle: angle, length: earLen, thickness: earThick)
        if shadow {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -box.height * 0.012),
                          blur: box.width * 0.02, color: rgb(0x000000, 0.35))
            fill(ctx, rod, setRed)
            ctx.restoreGState()
        } else {
            fill(ctx, rod, setRed)
        }
        ctx.addEllipse(in: CGRect(x: tip.x - knob, y: tip.y - knob, width: knob * 2, height: knob * 2))
        ctx.setFillColor(screenY); ctx.fillPath()
    }

    // Feet.
    let footW = box.width * 0.13
    for x in [body.minX + body.width * 0.16, body.maxX - body.width * 0.16 - footW] {
        fill(ctx, roundedPath(CGRect(x: x, y: box.minY, width: footW, height: footH * 2.1),
                              footH * 0.6), inkNavy)
    }

    // The set.
    if shadow {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -box.height * 0.025),
                      blur: box.width * 0.05, color: rgb(0x000000, 0.45))
        fill(ctx, roundedPath(body, bodyRadius), setRed)
        ctx.restoreGState()
    } else {
        fill(ctx, roundedPath(body, bodyRadius), setRed)
    }

    // Screen, offset left to leave a speaker/dial column like a real set.
    let inset = body.height * 0.13
    let screen = CGRect(x: body.minX + inset, y: body.minY + inset,
                        width: body.width * 0.70, height: body.height - inset * 2)
    fill(ctx, roundedPath(screen, bodyRadius * 0.62), screenY)

    // The 3.
    drawThree(ctx, in: screen.insetBy(dx: screen.width * 0.30, dy: screen.height * 0.10),
              color: inkNavy)

    // Two dials on the right column.
    let dialX = (screen.maxX + body.maxX) / 2
    let dialR = body.height * 0.062
    for y in [body.midY + body.height * 0.16, body.midY - body.height * 0.16] {
        ctx.addEllipse(in: CGRect(x: dialX - dialR, y: y - dialR, width: dialR * 2, height: dialR * 2))
        ctx.setFillColor(screenY); ctx.fillPath()
    }
}

func drawBackground(_ ctx: CGContext, _ w: CGFloat, _ h: CGFloat) {
    ctx.saveGState()
    ctx.addRect(CGRect(x: 0, y: 0, width: w, height: h)); ctx.clip()
    let g = CGGradient(colorsSpace: space, colors: [bgTop, bgBottom] as CFArray,
                       locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}

// MARK: - Outputs

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "./art"

/// tvOS layered-icon logo layer: transparent, mark inside the parallax safe area
/// so it never clips when the layers shift.
func makeLogoLayer(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    let W = CGFloat(w), H = CGFloat(h)
    let markH = H * 0.74
    let markW = markH * 1.08
    drawMark(ctx, box: CGRect(x: (W - markW) / 2, y: (H - markH) / 2, width: markW, height: markH),
             shadow: w >= 800)
    write(ctx, to: path)
}

func makeBackgroundLayer(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    drawBackground(ctx, CGFloat(w), CGFloat(h))
    write(ctx, to: path)
}

/// Square in-app mark.
func makeAppMark(_ size: Int, _ path: String) {
    let ctx = makeContext(size, size)
    let S = CGFloat(size)
    let markH = S * 0.86
    let markW = markH * 1.08
    drawMark(ctx, box: CGRect(x: (S - markW) / 2, y: (S - markH) / 2, width: markW, height: markH),
             shadow: size >= 512)
    write(ctx, to: path)
}

/// Top shelf banner: the set plus the wordmark.
func makeTopShelf(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    let W = CGFloat(w), H = CGFloat(h)
    drawBackground(ctx, W, H)

    let markH = H * 0.66
    let markW = markH * 1.08
    let fontSize = H * 0.24

    let font = CTFontCreateWithName("ArialRoundedMTBold" as CFString, fontSize, nil)
    let attrs: [CFString: Any] = [
        kCTFontAttributeName: font,
        kCTForegroundColorAttributeName: cream,
        kCTKernAttributeName: fontSize * 0.06,
    ]
    let line = CTLineCreateWithAttributedString(
        CFAttributedStringCreate(nil, "CHANNEL 3" as CFString, attrs as CFDictionary)!)
    let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)

    let gap = H * 0.09
    let startX = (W - (markW + gap + bounds.width)) / 2

    drawMark(ctx, box: CGRect(x: startX, y: (H - markH) / 2, width: markW, height: markH),
             shadow: true)

    ctx.textPosition = CGPoint(x: startX + markW + gap,
                               y: H / 2 - bounds.height / 2 - bounds.minY)
    CTLineDraw(line, ctx)
    write(ctx, to: path)
}

let brand = "\(out)/App Icon & Top Shelf Image.brandassets"
makeLogoLayer(1280, 768, "\(brand)/App Icon - Large.imagestack/Logo.imagestacklayer/Logo.imageset/logo-large.png")
makeLogoLayer(400, 240, "\(brand)/App Icon - Small.imagestack/Logo.imagestacklayer/Logo.imageset/logo-small.png")
makeLogoLayer(800, 480, "\(brand)/App Icon - Small.imagestack/Logo.imagestacklayer/Logo.imageset/logo-small@2x.png")

makeBackgroundLayer(1280, 768, "\(brand)/App Icon - Large.imagestack/Background.imagestacklayer/Background.imageset/background-large.png")
makeBackgroundLayer(400, 240, "\(brand)/App Icon - Small.imagestack/Background.imagestacklayer/Background.imageset/background-small.png")
makeBackgroundLayer(800, 480, "\(brand)/App Icon - Small.imagestack/Background.imagestacklayer/Background.imageset/background-small@2x.png")

makeTopShelf(1920, 720, "\(brand)/Top Shelf Image.imageset/top-shelf.png")
makeTopShelf(3840, 1440, "\(brand)/Top Shelf Image.imageset/top-shelf@2x.png")
makeTopShelf(2320, 720, "\(brand)/Top Shelf Image Wide.imageset/top-shelf-wide.png")
makeTopShelf(4640, 1440, "\(brand)/Top Shelf Image Wide.imageset/top-shelf-wide@2x.png")

makeAppMark(1024, "\(out)/Channel3Mark.imageset/channel3-mark.png")
