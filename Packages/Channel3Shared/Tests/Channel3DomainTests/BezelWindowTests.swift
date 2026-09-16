import Channel3Domain
import CoreGraphics
import Testing

/// Pins the bezel window detector and the picture-fit rule to the geometry
/// measured on real ScreenScraper bezels (see `docs/romm-scraped-media.md` §3).
struct BezelWindowTests {
    /// A 192×108 stand-in for a 1920×1080 bezel: opaque, with a transparent
    /// window whose corners are rounded like a CRT. Coordinates are top-left.
    private static func bezel(window: CGRect, cornerRadius: CGFloat = 10, opaque: Bool = false) throws -> CGImage {
        let width = 192, height = 108
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        if !opaque {
            // CGContext is bottom-up; flip the top-left window into it.
            let flipped = CGRect(
                x: window.minX, y: CGFloat(height) - window.maxY,
                width: window.width, height: window.height
            )
            context.setBlendMode(.clear)
            context.addPath(CGPath(roundedRect: flipped, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
            context.fillPath()
        }
        return try #require(context.makeImage())
    }

    @Test func findsTheWindowsBoundingBoxInUnitCoordinates() throws {
        // The measured console window: x 244…1676 of 1920, y 3…1075 of 1080.
        let image = try Self.bezel(window: CGRect(x: 24, y: 0, width: 144, height: 108))
        let window = try #require(BezelWindow.detect(in: image, sampleWidth: 192))

        #expect(abs(window.rect.minX - 0.125) < 0.01)
        #expect(abs(window.rect.maxX - 0.875) < 0.01)
        #expect(abs(window.rect.minY - 0) < 0.01)
        #expect(abs(window.rect.maxY - 1) < 0.01)
    }

    @Test func findsAnOffCentreWindowAfterDownsampling() throws {
        let image = try Self.bezel(window: CGRect(x: 60, y: 12, width: 100, height: 80), cornerRadius: 0)
        let window = try #require(BezelWindow.detect(in: image, sampleWidth: 96))

        #expect(abs(window.rect.minX - 60.0 / 192) < 0.02)
        #expect(abs(window.rect.minY - 12.0 / 108) < 0.02)
        #expect(abs(window.rect.width - 100.0 / 192) < 0.03)
        #expect(abs(window.rect.height - 80.0 / 108) < 0.03)
    }

    @Test func reportsNoWindowForASolidOrEmptyBezel() throws {
        let solid = try Self.bezel(window: .zero, opaque: true)
        #expect(BezelWindow.detect(in: solid) == nil)

        let empty = try Self.bezel(window: CGRect(x: 0, y: 0, width: 192, height: 108), cornerRadius: 0)
        #expect(BezelWindow.detect(in: empty) == nil)
    }

    @Test func reportsNoWindowForAnImageWithoutAlpha() throws {
        let context = try #require(CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let image = try #require(context.makeImage())
        #expect(BezelWindow.detect(in: image) == nil)
    }

    // The measured 4:3 CRT window, on a 1920×1080 screen with the bezel edge to edge.
    private static let consoleWindow = BezelWindow(rect: CGRect(
        x: 244.0 / 1920, y: 3.0 / 1080, width: 1432.0 / 1920, height: 1072.0 / 1080
    ))
    private static let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    @Test func aConsolePictureDeclaredFourByThreeFillsTheWindowExactly() {
        // An NES core emits 256×240 but declares 4:3; the window is 1.336.
        let picture = Self.consoleWindow.pictureRect(inBezelDrawnAt: Self.screen, displayAspect: 4.0 / 3.0)

        #expect(abs(picture.minX - 244) < 0.5)
        #expect(abs(picture.width - 1432) < 0.5)
        #expect(abs(picture.minY - 3) < 0.5)
        #expect(abs(picture.height - 1072) < 0.5)
    }

    @Test func aGenesisFrameFillsTheWindowWhenItsPixelsAgreeEvenIfTheCoreDeclaresOtherwise() {
        // BlastEm declares 352/224 for its bordered line buffer but draws
        // 320×224; the pixels are 7% off the window, which a television
        // stretched to 4:3 as well.
        let picture = Self.consoleWindow.pictureRect(
            inBezelDrawnAt: Self.screen, displayAspect: 352.0 / 224.0, pixelAspect: 320.0 / 224.0
        )

        #expect(abs(picture.minX - 244) < 0.5)
        #expect(abs(picture.width - 1432) < 0.5)
        #expect(abs(picture.height - 1072) < 0.5)
    }

    @Test func aCallerMayWidenTheToleranceForACoreThatDeclaresANarrowPicture() {
        // Beetle PCE Fast declares 6/5 × 243/height — 1.215 for a 240-line
        // frame — which is 10% off the window: fitted by default, filled
        // when the caller knows the core and widens the rule.
        let declared: CGFloat = 6.0 / 5.0 * 243.0 / 240.0
        let fitted = Self.consoleWindow.pictureRect(
            inBezelDrawnAt: Self.screen, displayAspect: declared, pixelAspect: 256.0 / 240.0
        )
        #expect(fitted.width < 1432 - 100)

        let filled = Self.consoleWindow.pictureRect(
            inBezelDrawnAt: Self.screen, displayAspect: declared, pixelAspect: 256.0 / 240.0, tolerance: 0.12
        )
        #expect(abs(filled.width - 1432) < 0.5)
        #expect(abs(filled.minX - 244) < 0.5)
    }

    @Test func aPictureOfAnotherShapeIsFittedInsideTheWindowNotStretched() {
        // A Game Boy frame (10:9) under a console bezel: 20% off by either
        // measure, so it keeps its shape, full window height, centred.
        let picture = Self.consoleWindow.pictureRect(
            inBezelDrawnAt: Self.screen, displayAspect: 10.0 / 9.0, pixelAspect: 160.0 / 144.0
        )

        #expect(abs(picture.height - 1072) < 0.5)
        #expect(abs(picture.width - 1072 * 10 / 9) < 0.5)
        #expect(abs(picture.midX - 960) < 0.5)
        #expect(picture.minX > 244)
    }

    @Test func aWiderPictureIsFittedToTheWindowsWidth() {
        // A 16:9-declared picture under the 4:3 window: full width, letterboxed.
        let picture = Self.consoleWindow.pictureRect(inBezelDrawnAt: Self.screen, displayAspect: 16.0 / 9.0)

        #expect(abs(picture.width - 1432) < 0.5)
        #expect(abs(picture.height - 1432 * 9 / 16) < 0.5)
        #expect(abs(picture.midY - 539) < 0.5)
    }

    @Test func theWindowFollowsWhereTheBezelIsDrawn() {
        // A 16:9 bezel fitted on a wider canvas sits centred with side gutters.
        let canvas = CGRect(x: 0, y: 0, width: 2400, height: 1080)
        let bezel = CGRect(x: 240, y: 0, width: 1920, height: 1080)
        let picture = Self.consoleWindow.pictureRect(inBezelDrawnAt: bezel, displayAspect: 4.0 / 3.0)

        #expect(abs(picture.minX - (240 + 244)) < 0.5)
        #expect(picture.maxX < canvas.maxX)
    }
}
