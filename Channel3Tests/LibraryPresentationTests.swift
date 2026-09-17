@testable import Channel3
import XCTest

/// The small presentation rules behind the 1.1 card work: counts read as
/// English, and a placeholder cover's colour is stable and spread out.
final class LibraryPresentationTests: XCTestCase {
    func testGameCountsArePluralised() {
        XCTAssertEqual(gameCountLabel(0), "0 games")
        XCTAssertEqual(gameCountLabel(1), "1 game")
        XCTAssertEqual(gameCountLabel(31), "31 games")
    }

    func testPlaceholderHueIsStableAcrossCallsAndCasing() {
        XCTAssertEqual(PlaceholderTint.hue(for: "nes"), PlaceholderTint.hue(for: "nes"))
        XCTAssertEqual(PlaceholderTint.hue(for: "NES"), PlaceholderTint.hue(for: "nes"))
    }

    func testPlaceholderHueStaysOnTheColourWheel() {
        for seed in ["", "nes", "snes", "gb", "a-very-long-platform-slug-with-dashes"] {
            let hue = PlaceholderTint.hue(for: seed)
            XCTAssertGreaterThanOrEqual(hue, 0, seed)
            XCTAssertLessThan(hue, 1, seed)
        }
    }

    func testCommonPlatformSlugsSpreadAcrossTheWheel() {
        // The slugs RomM uses for the bundled systems. A shelf mixing a few
        // of them should not come out all one colour: at least two thirds
        // must land in distinct twelfths of the wheel.
        let slugs = [
            "nes", "snes", "gb", "gbc", "gba", "genesis-slash-megadrive",
            "sms", "gamegear", "atari2600", "atari7800", "c64", "dos",
        ]
        let buckets = Set(slugs.map { Int(PlaceholderTint.hue(for: $0) * 12) })
        XCTAssertGreaterThanOrEqual(buckets.count, 8, "\(buckets)")
    }
}
