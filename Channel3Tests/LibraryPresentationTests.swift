import Channel3API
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

    /// December 2026 App Review follow-up: a first launch has one useful
    /// thing to do, so it starts on the connection screen; a set-up device
    /// and every UI test start where they did before.
    func testFirstLaunchOpensTheConnectionScreenOnlyWhenNothingIsSetUp() {
        XCTAssertTrue(FirstLaunchRouting.opensConnectionScreen(
            environment: [:], savedServerAddress: "", isPaired: false
        ))
        XCTAssertTrue(FirstLaunchRouting.opensConnectionScreen(
            environment: ["HOME": "/"], savedServerAddress: "  ", isPaired: false
        ))
        XCTAssertFalse(FirstLaunchRouting.opensConnectionScreen(
            environment: [:], savedServerAddress: "https://review.channel3.games", isPaired: false
        ))
        XCTAssertFalse(FirstLaunchRouting.opensConnectionScreen(
            environment: [:], savedServerAddress: "", isPaired: true
        ))
        XCTAssertFalse(FirstLaunchRouting.opensConnectionScreen(
            environment: ["CHANNEL3_UI_TEST_RESET_SERVER": "1"], savedServerAddress: "", isPaired: false
        ))
    }

    func testAFullPageMeansMoreMayFollowAndAShortPageEndsTheBrowse() {
        XCTAssertTrue(BrowsePaging.hasMore(received: 60, limit: 60, offset: 0, total: nil))
        XCTAssertFalse(BrowsePaging.hasMore(received: 59, limit: 60, offset: 0, total: nil))
        XCTAssertFalse(BrowsePaging.hasMore(received: 0, limit: 60, offset: 120, total: nil))
    }

    func testAReportedTotalEndsTheBrowseExactly() {
        XCTAssertTrue(BrowsePaging.hasMore(received: 60, limit: 60, offset: 0, total: 120))
        XCTAssertFalse(BrowsePaging.hasMore(received: 60, limit: 60, offset: 60, total: 120))
        // A total below what was actually received is a server oddity, not
        // a reason to keep asking.
        XCTAssertFalse(BrowsePaging.hasMore(received: 60, limit: 60, offset: 0, total: 40))
    }

    func testPrefetchTriggersNearTheEndOnly() {
        XCTAssertFalse(BrowsePaging.shouldPrefetch(index: 0, count: 60))
        XCTAssertFalse(BrowsePaging.shouldPrefetch(index: 47, count: 60))
        XCTAssertTrue(BrowsePaging.shouldPrefetch(index: 48, count: 60))
        XCTAssertTrue(BrowsePaging.shouldPrefetch(index: 59, count: 60))
        XCTAssertFalse(BrowsePaging.shouldPrefetch(index: 0, count: 0))
    }

    func testSortsMapToRomMOrderings() {
        XCTAssertEqual(LibrarySort.name.orderBy, "name")
        XCTAssertEqual(LibrarySort.name.orderDirection, "asc")
        XCTAssertEqual(LibrarySort.newest.orderBy, "id")
        XCTAssertEqual(LibrarySort.newest.orderDirection, "desc")
        XCTAssertEqual(LibrarySort.lastPlayed.orderBy, "last_played")
        XCTAssertEqual(LibrarySort.lastPlayed.orderDirection, "desc")
    }

    func testStateLabelsSayWhenAndWhichEmulator() {
        let now = ISO8601DateFormatter().date(from: "2026-09-17T12:00:00Z")!
        let state = RomMState(
            id: 1, romID: 2, fileName: "game [2026-09-17 10-00-00].state", fileSizeBytes: 10,
            downloadPath: nil, emulator: "gambatte",
            createdAt: "2026-09-17T10:00:00Z", updatedAt: "2026-09-17T10:00:00Z"
        )
        XCTAssertEqual(ROMDetailView.stateLabel(state, now: now), "2 hours ago · gambatte")

        let untagged = RomMState(
            id: 1, romID: 2, fileName: "x.state", fileSizeBytes: 10,
            downloadPath: nil, emulator: nil,
            createdAt: "2026-09-16T12:00:00Z", updatedAt: ""
        )
        XCTAssertEqual(ROMDetailView.stateLabel(untagged, now: now), "1 day ago")
    }
}
