import CoreGraphics
import Foundation

/// The transparent window a scraped bezel leaves for the game's picture, and
/// the rule for laying the picture out inside it.
///
/// ScreenScraper's `bezel-16-9` art is a full 1920×1080 frame whose window is
/// **not** the shape of any emulated frame: every console bezel measured on
/// September 16, 2026 (NES, SNES, Genesis, TurboGrafx-16, PlayStation, Atari
/// 2600) cuts the same 4:3 CRT window — about 1432×1072 px with ~100 px rounded
/// corners and slightly barrelled sides — while a Game Boy bezel cuts a
/// straight-edged 10:9 window. A frame fitted to the screen's full height
/// therefore either shows as a hard rectangle floating inside the curved window
/// (NES 256×240 leaves ~140 px of black each side) or runs under the bezel's
/// pillars (Genesis 320×224 hides ~55 px of game each side).
///
/// Detecting the window from the bezel's own alpha and fitting the picture to
/// it fixes both without a per-platform table: the picture reaches the window's
/// edges, the bezel's opaque corners round it off, and nothing is hidden.
public struct BezelWindow: Equatable, Sendable {
    /// The window's bounding box in unit coordinates of the bezel image
    /// (origin top-left, both axes 0…1).
    public var rect: CGRect

    public init(rect: CGRect) {
        self.rect = rect
    }

    /// How far the window's aspect may differ from the picture's before the
    /// picture is fitted inside the window rather than stretched to fill it.
    /// Measured console windows sit within 2% of a declared 4:3 and 7% of a
    /// Genesis frame's own 10:7 (a television stretched that to 4:3 too); the
    /// Game Boy window is within 0.5% of 10:9. A Game Boy under a console
    /// bezel is 20% off, a Game Boy Advance 12%: those are bezels cut for a
    /// different system, and distorting the picture to them would be worse
    /// than a bar.
    public static let stretchTolerance: CGFloat = 0.08

    /// Finds the transparent window in a decoded bezel.
    ///
    /// The alpha channel is resampled to `sampleWidth` pixels across and
    /// scanned for pixels below `alphaThreshold`; the result is their bounding
    /// box. Returns nil when the image has no alpha, when it is all window (a
    /// bezel that frames nothing) or nearly no window (a solid overlay), so the
    /// caller falls back to its ordinary layout.
    public static func detect(
        in image: CGImage,
        sampleWidth: Int = 480,
        alphaThreshold: UInt8 = 128
    ) -> BezelWindow? {
        guard image.width > 0, image.height > 0, sampleWidth > 0 else { return nil }
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return nil
        default: break
        }
        let width = min(sampleWidth, image.width)
        let height = max(1, Int((Double(image.height) * Double(width) / Double(image.width)).rounded()))
        // RGBA rather than an alpha-only context: the Swift overlay wants a
        // colour space, and at a few hundred pixels across the extra bytes
        // are immaterial.
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        var minX = width, maxX = -1, minY = height, maxY = -1
        var transparent = 0
        // Bitmap memory holds the top row first, so `y` is already top-down.
        for y in 0..<height {
            let rowStart = y * width
            for x in 0..<width where pixels[(rowStart + x) * 4 + 3] < alphaThreshold {
                transparent += 1
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let coverage = Double(transparent) / Double(width * height)
        guard coverage > 0.05, coverage < 0.98 else { return nil }
        let rect = CGRect(
            x: CGFloat(minX) / CGFloat(width),
            y: CGFloat(minY) / CGFloat(height),
            width: CGFloat(maxX - minX + 1) / CGFloat(width),
            height: CGFloat(maxY - minY + 1) / CGFloat(height)
        )
        return BezelWindow(rect: rect)
    }

    /// The window's bounds on screen, given where the bezel image is drawn.
    public func rect(inBezelDrawnAt bezelRect: CGRect) -> CGRect {
        CGRect(
            x: bezelRect.minX + rect.minX * bezelRect.width,
            y: bezelRect.minY + rect.minY * bezelRect.height,
            width: rect.width * bezelRect.width,
            height: rect.height * bezelRect.height
        )
    }

    /// Where to draw the game's picture so it fills the window.
    ///
    /// - Parameters:
    ///   - bezelRect: where the bezel image is drawn, in the same coordinates
    ///     the result is wanted in.
    ///   - displayAspect: the aspect (width / height) the picture is meant to
    ///     be shown at — the core's declared display aspect when it has one,
    ///     otherwise the frame's pixel aspect.
    ///   - pixelAspect: the frame's own width / height, when it differs from
    ///     `displayAspect`. A core's declaration is not always the shape of
    ///     the picture it draws (BlastEm declares its bordered line buffer's
    ///     ratio, 1.57, for a 320×224 frame), so either notion agreeing with
    ///     the window counts as the window having been cut for this picture.
    ///   - tolerance: how far the window may be from either aspect and still
    ///     be filled; `stretchTolerance` unless a core is known to declare a
    ///     narrower picture than the television showed.
    ///
    /// When the window's aspect is within `tolerance` of either aspect, the
    /// picture takes the window's exact bounds: the remaining difference is
    /// the curvature of the CRT shape, which a television stretched into too.
    /// Otherwise the picture keeps `displayAspect` and is fitted, centred,
    /// inside the window.
    public func pictureRect(
        inBezelDrawnAt bezelRect: CGRect,
        displayAspect: CGFloat,
        pixelAspect: CGFloat? = nil,
        tolerance: CGFloat = BezelWindow.stretchTolerance
    ) -> CGRect {
        let window = rect(inBezelDrawnAt: bezelRect)
        guard window.width > 0, window.height > 0, displayAspect > 0 else { return window }
        let windowAspect = window.width / window.height
        let candidates = [displayAspect, pixelAspect].compactMap { $0 }.filter { $0 > 0 }
        if candidates.contains(where: { abs(windowAspect / $0 - 1) <= tolerance }) {
            return window
        }
        var size = window.size
        if windowAspect > displayAspect {
            size.width = window.height * displayAspect
        } else {
            size.height = window.width / displayAspect
        }
        return CGRect(
            x: window.midX - size.width / 2,
            y: window.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }
}
