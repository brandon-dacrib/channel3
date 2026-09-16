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
// The mark is a game controller: a d-pad, Select and Start, and two face
// buttons. That layout is unmistakably 8/16-bit, so the retro reference lives in
// the *form* while the rendering follows Apple's current icon language — one
// simple subject, soft dimensional lighting, a rich gradient ground, no outline
// strokes, and real negative space so the parallax layers have room to move.
//
// An earlier pass drew this as literal pixel art with 1px black outlines. It was
// rejected, correctly: at the 400x240 small-icon size blocky edges read as
// damage rather than as style. The only pixel reference that survived is the
// graph-paper grid on the ground.
//
// Everything here is drawn from primitives, so the art is regenerable and
// demonstrably original — nothing is traced, sampled, or derived from
// third-party artwork. The grain uses a seeded PRNG rather than system
// randomness specifically so the output stays byte-for-byte reproducible.
//
//   ground      #121A2B -> #04060B, cyan lift #2B7CF0
//   shell       #4C8BF5 -> #1E4FB8
//   d-pad       #F2F7FF -> #FFFFFF
//   Select/Start #123A86
//   face buttons #BFE4FF, #8FD8FF

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let space = CGColorSpaceCreateDeviceRGB()

let groundTop = rgb(0x121A2B), groundBottom = rgb(0x04060B), groundGlow = rgb(0x2B7CF0, 0.26)
let shellTop = rgb(0x4C8BF5), shellBottom = rgb(0x1E4FB8)
let dpadBottom = rgb(0xF2F7FF), dpadTop = rgb(0xFFFFFF)
let pillColor = rgb(0x123A86)
let button1 = rgb(0xBFE4FF), button2 = rgb(0x8FD8FF)
let wordmark = rgb(0xF2F7FF)

// MARK: - Primitives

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

func roundedRect(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func gradientFill(_ ctx: CGContext, _ path: CGPath, _ top: CGColor, _ bottom: CGColor) {
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let b = path.boundingBox
    ctx.drawLinearGradient(
        CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1])!,
        start: CGPoint(x: b.midX, y: b.maxY), end: CGPoint(x: b.midX, y: b.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}

/// Specular sheen across the upper portion of a shape.
func sheen(_ ctx: CGContext, _ path: CGPath, strength: CGFloat) {
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let b = path.boundingBox
    ctx.drawLinearGradient(
        CGGradient(colorsSpace: space,
                   colors: [rgb(0xFFFFFF, strength), rgb(0xFFFFFF, 0)] as CFArray,
                   locations: [0, 1])!,
        start: CGPoint(x: b.midX, y: b.maxY),
        end: CGPoint(x: b.midX, y: b.midY - b.height * 0.1),
        options: [])
    ctx.restoreGState()
}

/// Seeded PRNG. Deterministic on purpose: the committed art must be reproducible
/// byte-for-byte from this script, which rules out system randomness.
struct Noise {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 11) / CGFloat(UInt64(1) << 53)
    }
}

/// Fine grain clipped to a shape, mixing light and dark specks so a flat
/// gradient reads as a material rather than as paint.
func grain(_ ctx: CGContext, _ path: CGPath, density: CGFloat, dot: CGFloat, seed: UInt64,
           light: CGFloat, dark: CGFloat) {
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let b = path.boundingBox
    var n = Noise(seed)
    for _ in 0..<Int(b.width * b.height / density) {
        let x = b.minX + n.next() * b.width
        let y = b.minY + n.next() * b.height
        ctx.setFillColor(n.next() > 0.5 ? rgb(0xFFFFFF, light) : rgb(0x000A1C, dark))
        ctx.fill(CGRect(x: x, y: y, width: dot, height: dot))
    }
    ctx.restoreGState()
}

/// A rounded polygon through `pts`, every corner given the same radius.
func roundedPolygon(_ pts: [CGPoint], _ radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let n = pts.count
    path.move(to: CGPoint(x: (pts[n - 1].x + pts[0].x) / 2,
                          y: (pts[n - 1].y + pts[0].y) / 2))
    for i in 0..<n {
        path.addArc(tangent1End: pts[i], tangent2End: pts[(i + 1) % n], radius: radius)
    }
    path.closeSubpath()
    return path
}

/// A d-pad as one continuous twelve-cornered plus. Two overlapping rounded rects
/// leave notches where their corners meet, which is visible as damage at icon
/// sizes.
func dpadPath(center: CGPoint, arm: CGFloat, thickness: CGFloat) -> CGPath {
    let a = arm, t = thickness / 2, x = center.x, y = center.y
    return roundedPolygon([
        CGPoint(x: x - t, y: y + a), CGPoint(x: x + t, y: y + a),
        CGPoint(x: x + t, y: y + t), CGPoint(x: x + a, y: y + t),
        CGPoint(x: x + a, y: y - t), CGPoint(x: x + t, y: y - t),
        CGPoint(x: x + t, y: y - a), CGPoint(x: x - t, y: y - a),
        CGPoint(x: x - t, y: y - t), CGPoint(x: x - a, y: y - t),
        CGPoint(x: x - a, y: y + t), CGPoint(x: x - t, y: y + t),
    ], thickness * 0.22)
}

// MARK: - Ground and subject

/// The background layer: gradient, cyan lift, graph-paper grid, grain, vignette.
func drawGround(_ ctx: CGContext, _ W: CGFloat, _ H: CGFloat, grid: Bool = true) {
    ctx.saveGState()
    ctx.addRect(CGRect(x: 0, y: 0, width: W, height: H)); ctx.clip()
    ctx.drawLinearGradient(
        CGGradient(colorsSpace: space, colors: [groundTop, groundBottom] as CFArray,
                   locations: [0, 1])!,
        start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.drawRadialGradient(
        CGGradient(colorsSpace: space,
                   colors: [groundGlow, rgb(0x000000, 0)] as CFArray, locations: [0, 1])!,
        startCenter: CGPoint(x: W * 0.5, y: H * 0.56), startRadius: 0,
        endCenter: CGPoint(x: W * 0.5, y: H * 0.56), endRadius: W * 0.46, options: [])

    if grid {
        // Graph paper: a fine cell with a heavier line every fourth, so the
        // ground has depth instead of one flat mesh.
        let minor = W / 44, lw = max(1, W / 1100)
        ctx.setFillColor(rgb(0xFFFFFF, 0.05))
        var x = minor
        while x < W { ctx.fill(CGRect(x: x, y: 0, width: lw, height: H)); x += minor }
        var y = minor
        while y < H { ctx.fill(CGRect(x: 0, y: y, width: W, height: lw)); y += minor }
        ctx.setFillColor(rgb(0xFFFFFF, 0.075))
        var mx = minor * 4
        while mx < W { ctx.fill(CGRect(x: mx, y: 0, width: lw * 2, height: H)); mx += minor * 4 }
        var my = minor * 4
        while my < H { ctx.fill(CGRect(x: 0, y: my, width: W, height: lw * 2)); my += minor * 4 }
    }
    grain(ctx, CGPath(rect: CGRect(x: 0, y: 0, width: W, height: H), transform: nil),
          density: 170, dot: max(1, W / 900), seed: 0x51ED_2701, light: 0.030, dark: 0.045)
    // Vignette, so the corners sit back and the subject comes forward.
    ctx.drawRadialGradient(
        CGGradient(colorsSpace: space,
                   colors: [rgb(0x000000, 0), rgb(0x000308, 0.42)] as CFArray,
                   locations: [0.55, 1])!,
        startCenter: CGPoint(x: W * 0.5, y: H * 0.5), startRadius: 0,
        endCenter: CGPoint(x: W * 0.5, y: H * 0.5), endRadius: W * 0.72,
        options: [.drawsAfterEndLocation])
    ctx.restoreGState()
}


// MARK: - Pixel wordmark
//
// romm.app sets its wordmark and headline in a bitmap face; that is where its
// retro signal lives, not in its icon. Doing the same here puts the pixels in
// the type — where Apple's icon language has no opinion — instead of in the app
// icon, where blocky edges read as damage at 400x240.
//
// The glyphs are defined here rather than taken from a font, so the wordmark is
// original work with no font-licensing question attached to a shipped asset.

let pixelGlyphs: [Character: [String]] = [
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10101", "10101", "10011", "10001"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
]

/// Width the wordmark will occupy at a given pixel size.
func pixelWordmarkWidth(_ text: String, pixel: CGFloat) -> CGFloat {
    let advance = CGFloat(6)   // 5 wide plus one blank column
    return (CGFloat(text.count) * advance - 1) * pixel
}

/// Draws `text` as bitmap glyphs with the baseline box starting at `origin`
/// (bottom-left). Returns the width drawn.
@discardableResult
func drawPixelWordmark(_ ctx: CGContext, _ text: String, origin: CGPoint,
                       pixel: CGFloat, color: CGColor) -> CGFloat {
    ctx.setFillColor(color)
    var penX = origin.x
    for ch in text {
        guard let rows = pixelGlyphs[ch] else { penX += 6 * pixel; continue }
        for (r, row) in rows.enumerated() {
            for (c, bit) in row.enumerated() where bit == "1" {
                // Rows are top-down; the context is y-up.
                ctx.fill(CGRect(x: penX + CGFloat(c) * pixel,
                                y: origin.y + CGFloat(rows.count - 1 - r) * pixel,
                                width: pixel, height: pixel))
            }
        }
        penX += 6 * pixel
    }
    return penX - origin.x - pixel
}

/// Aspect ratio of the controller shell. Wide enough that the d-pad, both
/// centre pills and both face buttons clear each other — at 2.05:1 three of the
/// four gaps were effectively collisions.
let shellAspect: CGFloat = 2.30

/// The shell alone — the middle parallax layer. Split out from the controls so
/// tvOS can slide them against each other: on focus the d-pad and buttons lift
/// off the face instead of the whole controller moving as one flat sticker.
func drawShell(_ ctx: CGContext, box: CGRect) {
    let radius = box.height * 0.30
    let shell = roundedRect(box, radius)

    // Grounding shadow: most of what makes an icon feel like an object rather
    // than a sticker.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -box.height * 0.055),
                  blur: box.height * 0.16, color: rgb(0x000814, 0.55))
    ctx.addPath(shell); ctx.setFillColor(shellBottom); ctx.fillPath()
    ctx.restoreGState()

    gradientFill(ctx, shell, shellTop, shellBottom)
    grain(ctx, shell, density: 90, dot: max(1, box.height / 260), seed: 0x9E37_79B9,
          light: 0.055, dark: 0.055)
    sheen(ctx, shell, strength: 0.30)

    // A hairline of light along the top edge reads as a lit bevel.
    ctx.saveGState()
    ctx.addPath(shell); ctx.clip()
    ctx.addPath(roundedRect(box.insetBy(dx: box.height * 0.012, dy: box.height * 0.012), radius))
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.5))
    ctx.setLineWidth(box.height * 0.016)
    ctx.strokePath()
    ctx.restoreGState()
}

/// The controls alone — the front parallax layer.
func drawControls(_ ctx: CGContext, box: CGRect) {
    // D-pad, raised. A recess would need an inner shadow, and an inner shadow
    // traces the plus's inner corners — which reads as five separate blocks.
    // No pattern on it: grain only, so it has surface without decoration.
    let dpad = dpadPath(center: CGPoint(x: box.minX + box.width * 0.185, y: box.midY),
                        arm: box.height * 0.26, thickness: box.height * 0.185)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -box.height * 0.018),
                  blur: box.height * 0.05, color: rgb(0x001233, 0.45))
    ctx.addPath(dpad); ctx.setFillColor(dpadBottom); ctx.fillPath()
    ctx.restoreGState()
    gradientFill(ctx, dpad, dpadTop, dpadBottom)
    grain(ctx, dpad, density: 55, dot: max(1, box.height / 300), seed: 0xC2B2_AE35,
          light: 0.075, dark: 0.065)
    sheen(ctx, dpad, strength: 0.28)

    // Select and Start: a tight pair, as on the hardware.
    let pw = box.height * 0.20, ph = box.height * 0.105
    for px in [box.minX + box.width * 0.454, box.minX + box.width * 0.566] {
        let pill = roundedRect(CGRect(x: px - pw / 2, y: box.midY - ph / 2,
                                      width: pw, height: ph), ph / 2)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -ph * 0.28), blur: ph * 0.7,
                      color: rgb(0x001233, 0.40))
        ctx.addPath(pill); ctx.setFillColor(pillColor); ctx.fillPath()
        ctx.restoreGState()
        sheen(ctx, pill, strength: 0.30)
    }

    // Two face buttons, raised.
    let br = box.height * 0.125
    for (i, cx) in [box.minX + box.width * 0.755, box.minX + box.width * 0.90].enumerated() {
        let disc = CGPath(ellipseIn: CGRect(x: cx - br, y: box.midY - br,
                                            width: br * 2, height: br * 2), transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -br * 0.22), blur: br * 0.5,
                      color: rgb(0x001233, 0.5))
        ctx.addPath(disc); ctx.setFillColor(i == 0 ? button1 : button2); ctx.fillPath()
        ctx.restoreGState()
        sheen(ctx, disc, strength: 0.42)
    }
}

/// Shell and controls together, for the surfaces that are not layered: the top
/// shelf banner and the in-app mark.
func drawController(_ ctx: CGContext, box: CGRect) {
    drawShell(ctx, box: box)
    drawControls(ctx, box: box)
}


/// Controller box centred in a canvas, at `widthFraction` of its width.
func controllerBox(_ W: CGFloat, _ H: CGFloat, widthFraction: CGFloat) -> CGRect {
    let cw = W * widthFraction
    let ch = cw / shellAspect
    return CGRect(x: (W - cw) / 2, y: (H - ch) / 2, width: cw, height: ch)
}

// MARK: - Outputs

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "./art"
/// The wordmark is set in the bitmap face. romm.app does the same thing, and it
/// is the right place for the retro signal: pixels in the type read as genre,
/// where pixels in the app icon read as damage at 400x240 and fight Apple's icon
/// language. Pass "avenir" to render the earlier proportional version instead.
let usePixelWordmark = !(CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "avenir")

/// tvOS layered-icon background layer: opaque and full bleed, as tvOS requires.
func makeBackgroundLayer(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    drawGround(ctx, CGFloat(w), CGFloat(h))
    write(ctx, to: path)
}

/// tvOS layered-icon foreground layers: transparent, subject inside the parallax
/// safe area so it never clips when the layers shift.
func makeShellLayer(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    drawShell(ctx, box: controllerBox(CGFloat(w), CGFloat(h), widthFraction: 0.60))
    write(ctx, to: path)
}

func makeControlsLayer(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    drawControls(ctx, box: controllerBox(CGFloat(w), CGFloat(h), widthFraction: 0.60))
    write(ctx, to: path)
}

/// Top shelf banner: the controller plus the wordmark, centred.
func makeTopShelf(_ w: Int, _ h: Int, _ path: String) {
    let ctx = makeContext(w, h)
    let W = CGFloat(w), H = CGFloat(h)
    drawGround(ctx, W, H)

    let ch = H * 0.46
    let cw = ch * shellAspect
    let gap = H * 0.10

    if usePixelWordmark {
        let pixel = (H * 0.14) / 7          // glyphs are 7 pixels tall
        let textW = pixelWordmarkWidth("CHANNEL 3", pixel: pixel)
        let startX = (W - (cw + gap + textW)) / 2
        drawController(ctx, box: CGRect(x: startX, y: (H - ch) / 2, width: cw, height: ch))
        drawPixelWordmark(ctx, "CHANNEL 3",
                          origin: CGPoint(x: startX + cw + gap, y: H / 2 - pixel * 3.5),
                          pixel: pixel, color: wordmark)
    } else {
        let fontSize = H * 0.22
        let font = CTFontCreateWithName("AvenirNext-DemiBold" as CFString, fontSize, nil)
        let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(
            nil, "CHANNEL 3" as CFString,
            [kCTFontAttributeName: font,
             kCTForegroundColorAttributeName: wordmark,
             kCTKernAttributeName: fontSize * 0.08] as CFDictionary)!)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        let startX = (W - (cw + gap + bounds.width)) / 2
        drawController(ctx, box: CGRect(x: startX, y: (H - ch) / 2, width: cw, height: ch))
        ctx.textPosition = CGPoint(x: startX + cw + gap,
                                   y: H / 2 - bounds.height / 2 - bounds.minY)
        CTLineDraw(line, ctx)
    }
    write(ctx, to: path)
}

/// Square in-app mark. The controller is 2.3:1, so on a bare square canvas it
/// would render as a thin strip; presenting it as a rounded tile keeps it
/// legible at the 58pt and 86pt sizes the app actually uses.
func makeAppMark(_ size: Int, _ path: String) {
    let ctx = makeContext(size, size)
    let S = CGFloat(size)
    let tile = roundedRect(CGRect(x: 0, y: 0, width: S, height: S), S * 0.22)
    ctx.saveGState()
    ctx.addPath(tile); ctx.clip()
    drawGround(ctx, S, S)
    ctx.restoreGState()
    drawController(ctx, box: controllerBox(S, S, widthFraction: 0.80))
    write(ctx, to: path)
}


// MARK: - Vector master
//
// tvOS layered app icons and the tvOS App Store icon are PNG-only: Apple takes
// no SVG or PDF for either, and each layer must be supplied at its exact pixel
// size. So the shipped icon cannot be vector. What can be vector — and should
// be, for the website, store marketing, and press — is the master the PNGs are
// derived from. The geometry constants below are the same ones drawCcontroller
// uses, so the SVG and the rasters cannot drift.

/// SVG path data for the twelve-cornered rounded plus, in y-down SVG space.
func svgRoundedPlus(cx: CGFloat, cy: CGFloat, arm a: CGFloat, thickness th: CGFloat) -> String {
    let t = th / 2, r = th * 0.22
    let pts = [
        CGPoint(x: cx - t, y: cy - a), CGPoint(x: cx + t, y: cy - a),
        CGPoint(x: cx + t, y: cy - t), CGPoint(x: cx + a, y: cy - t),
        CGPoint(x: cx + a, y: cy + t), CGPoint(x: cx + t, y: cy + t),
        CGPoint(x: cx + t, y: cy + a), CGPoint(x: cx - t, y: cy + a),
        CGPoint(x: cx - t, y: cy + t), CGPoint(x: cx - a, y: cy + t),
        CGPoint(x: cx - a, y: cy - t), CGPoint(x: cx - t, y: cy - t),
    ]
    let n = pts.count
    func unit(_ from: CGPoint, _ to: CGPoint) -> CGPoint {
        let dx = to.x - from.x, dy = to.y - from.y
        let len = (dx * dx + dy * dy).squareRoot()
        return CGPoint(x: dx / len, y: dy / len)
    }
    func f(_ v: CGFloat) -> String { String(format: "%.2f", v) }

    var segments: [(start: CGPoint, end: CGPoint, sweep: Int)] = []
    for i in 0..<n {
        let prev = pts[(i + n - 1) % n], cur = pts[i], next = pts[(i + 1) % n]
        let din = unit(prev, cur), dout = unit(cur, next)
        // Clockwise traversal in y-down space: a positive cross product is a
        // convex (right) turn, which is SVG sweep-flag 1.
        let cross = din.x * dout.y - din.y * dout.x
        segments.append((CGPoint(x: cur.x - din.x * r, y: cur.y - din.y * r),
                         CGPoint(x: cur.x + dout.x * r, y: cur.y + dout.y * r),
                         cross > 0 ? 1 : 0))
    }
    var d = "M \(f(segments[0].start.x)) \(f(segments[0].start.y))"
    for i in 0..<n {
        let s = segments[i]
        d += " A \(f(r)) \(f(r)) 0 0 \(s.sweep) \(f(s.end.x)) \(f(s.end.y))"
        let nextStart = segments[(i + 1) % n].start
        d += " L \(f(nextStart.x)) \(f(nextStart.y))"
    }
    return d + " Z"
}

/// Writes the mark as a standalone SVG. Transparent ground, so it can sit on
/// any surface; the grain is an feTurbulence filter rather than baked specks,
/// which keeps the file resolution-independent.
func writeMarkSVG(_ path: String) {
    let W: CGFloat = 920, H: CGFloat = 400   // 2.30:1, the shell aspect
    let radius = H * 0.30
    let dpadCX = W * 0.185, dpadCY = H / 2
    let pw = H * 0.20, ph = H * 0.105
    let br = H * 0.125
    func f(_ v: CGFloat) -> String { String(format: "%.2f", v) }
    func hex(_ c: UInt32) -> String { String(format: "#%06X", c) }

    var s = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(Int(W)) \(Int(H))" width="\(Int(W))" height="\(Int(H))" role="img" aria-label="Channel 3">
      <title>Channel 3</title>
      <defs>
        <linearGradient id="shell" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stop-color="\(hex(0x4C8BF5))"/><stop offset="1" stop-color="\(hex(0x1E4FB8))"/>
        </linearGradient>
        <linearGradient id="dpad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stop-color="\(hex(0xFFFFFF))"/><stop offset="1" stop-color="\(hex(0xF2F7FF))"/>
        </linearGradient>
        <linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.30"/>
          <stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/>
        </linearGradient>
        <filter id="grain" x="0" y="0" width="100%" height="100%">
          <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" result="n"/>
          <feColorMatrix in="n" type="saturate" values="0" result="g"/>
          <feComponentTransfer in="g" result="gt">
            <feFuncA type="table" tableValues="0 0.06"/>
          </feComponentTransfer>
          <feComposite in="gt" in2="SourceGraphic" operator="in"/>
        </filter>
        <clipPath id="shellClip">
          <rect x="0" y="0" width="\(f(W))" height="\(f(H))" rx="\(f(radius))" ry="\(f(radius))"/>
        </clipPath>
      </defs>

      <rect x="0" y="0" width="\(f(W))" height="\(f(H))" rx="\(f(radius))" ry="\(f(radius))" fill="url(#shell)"/>
      <rect x="0" y="0" width="\(f(W))" height="\(f(H))" rx="\(f(radius))" ry="\(f(radius))" fill="#8CA9D2" filter="url(#grain)" clip-path="url(#shellClip)"/>
      <rect x="0" y="0" width="\(f(W))" height="\(f(H))" rx="\(f(radius))" ry="\(f(radius))" fill="url(#gloss)"/>
      <rect x="\(f(H * 0.012))" y="\(f(H * 0.012))" width="\(f(W - H * 0.024))" height="\(f(H - H * 0.024))" rx="\(f(radius))" ry="\(f(radius))" fill="none" stroke="#FFFFFF" stroke-opacity="0.5" stroke-width="\(f(H * 0.016))"/>

      <path d="\(svgRoundedPlus(cx: dpadCX, cy: dpadCY, arm: H * 0.26, thickness: H * 0.185))" fill="url(#dpad)"/>

      <rect x="\(f(W * 0.454 - pw / 2))" y="\(f(H / 2 - ph / 2))" width="\(f(pw))" height="\(f(ph))" rx="\(f(ph / 2))" fill="\(hex(0x123A86))"/>
      <rect x="\(f(W * 0.566 - pw / 2))" y="\(f(H / 2 - ph / 2))" width="\(f(pw))" height="\(f(ph))" rx="\(f(ph / 2))" fill="\(hex(0x123A86))"/>

      <circle cx="\(f(W * 0.755))" cy="\(f(H / 2))" r="\(f(br))" fill="\(hex(0xBFE4FF))"/>
      <circle cx="\(f(W * 0.90))" cy="\(f(H / 2))" r="\(f(br))" fill="\(hex(0x8FD8FF))"/>
    </svg>
    """
    s = s.replacingOccurrences(of: "\n    ", with: "\n")
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                             withIntermediateDirectories: true)
    try? s.write(to: url, atomically: true, encoding: .utf8)
    print("wrote \(path)")
}

let brand = "\(out)/App Icon & Top Shelf Image.brandassets"
makeShellLayer(1280, 768, "\(brand)/App Icon - Large.imagestack/Shell.imagestacklayer/Shell.imageset/shell-large.png")
makeShellLayer(400, 240, "\(brand)/App Icon - Small.imagestack/Shell.imagestacklayer/Shell.imageset/shell-small.png")
makeShellLayer(800, 480, "\(brand)/App Icon - Small.imagestack/Shell.imagestacklayer/Shell.imageset/shell-small@2x.png")

makeControlsLayer(1280, 768, "\(brand)/App Icon - Large.imagestack/Controls.imagestacklayer/Controls.imageset/controls-large.png")
makeControlsLayer(400, 240, "\(brand)/App Icon - Small.imagestack/Controls.imagestacklayer/Controls.imageset/controls-small.png")
makeControlsLayer(800, 480, "\(brand)/App Icon - Small.imagestack/Controls.imagestacklayer/Controls.imageset/controls-small@2x.png")

makeBackgroundLayer(1280, 768, "\(brand)/App Icon - Large.imagestack/Background.imagestacklayer/Background.imageset/background-large.png")
makeBackgroundLayer(400, 240, "\(brand)/App Icon - Small.imagestack/Background.imagestacklayer/Background.imageset/background-small.png")
makeBackgroundLayer(800, 480, "\(brand)/App Icon - Small.imagestack/Background.imagestacklayer/Background.imageset/background-small@2x.png")

makeTopShelf(1920, 720, "\(brand)/Top Shelf Image.imageset/top-shelf.png")
makeTopShelf(3840, 1440, "\(brand)/Top Shelf Image.imageset/top-shelf@2x.png")
makeTopShelf(2320, 720, "\(brand)/Top Shelf Image Wide.imageset/top-shelf-wide.png")
makeTopShelf(4640, 1440, "\(brand)/Top Shelf Image Wide.imageset/top-shelf-wide@2x.png")

makeAppMark(1024, "\(out)/Channel3Mark.imageset/channel3-mark.png")

writeMarkSVG("\(out)/channel3-mark.svg")
