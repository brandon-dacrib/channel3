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

    // MARK: Detail screen showcase (December 24, 2026)

    /// A portrait cover keeps the slot it always had; anything else gets a
    /// slot of its own shape instead of being cropped to that one. The
    /// landscape case is a North American Nintendo 64 box, whose title was
    /// cut to its second half.
    func testCoverSlotTakesTheCoversShape() {
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: 3.0 / 4.0), CGSize(width: 270, height: 360))
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: 1000.0 / 730.0), CGSize(width: 420, height: 307))
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: 1), CGSize(width: 360, height: 360))
        // Until the art loads, and for a title with none, the portrait slot.
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: nil), CGSize(width: 270, height: 360))
    }

    func testFeaturedStillIsNotLetterboxed() {
        // 4:3 used to sit in a 600 pt panel with a 60 pt bar on each side.
        XCTAssertEqual(ROMDetailLayout.mediaSize(aspect: 4.0 / 3.0), CGSize(width: 480, height: 360))
        XCTAssertEqual(ROMDetailLayout.mediaSize(aspect: nil), CGSize(width: 480, height: 360))
        XCTAssertEqual(ROMDetailLayout.mediaSize(aspect: 160.0 / 144.0), CGSize(width: 400, height: 360))
        XCTAssertEqual(ROMDetailLayout.mediaSize(aspect: 240.0 / 160.0), CGSize(width: 540, height: 360))
        XCTAssertEqual(ROMDetailLayout.mediaSize(aspect: 16.0 / 9.0), CGSize(width: 600, height: 338))
    }

    /// A sleeve scan or a banner must not turn its slot into a sliver, and no
    /// shape may push a slot past its box: the showcase is a fixed 440 pt and
    /// the title needs what is left between the two.
    func testShowcaseSlotsStayInsideTheirBoxes() {
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: 3), CGSize(width: 420, height: 280))
        XCTAssertEqual(ROMDetailLayout.coverSize(aspect: 0.25), CGSize(width: 216, height: 360))
        for step in 1...400 {
            let aspect = CGFloat(step) / 50
            for (size, bounds) in [
                (ROMDetailLayout.coverSize(aspect: aspect), ROMDetailLayout.coverBounds),
                (ROMDetailLayout.mediaSize(aspect: aspect), ROMDetailLayout.mediaBounds),
            ] {
                XCTAssertLessThanOrEqual(size.width, bounds.width, "\(aspect)")
                XCTAssertLessThanOrEqual(size.height, bounds.height, "\(aspect)")
                XCTAssertGreaterThanOrEqual(min(size.width, size.height), 200, "\(aspect)")
            }
        }
        // The widest cover and the widest still together still leave the
        // title a usable column in the 1564 pt panel (two 40 pt gaps).
        XCTAssertGreaterThanOrEqual(
            1564 - ROMDetailLayout.coverBounds.width - ROMDetailLayout.mediaBounds.width - 80, 440
        )
    }

    func testAnImageWithNoSizeHasNoShape() {
        XCTAssertNil(ROMDetailLayout.aspect(of: .zero))
        XCTAssertNil(ROMDetailLayout.aspect(of: CGSize(width: 320, height: 0)))
        XCTAssertNil(ROMDetailLayout.aspect(of: CGSize(width: CGFloat.nan, height: 240)))
        XCTAssertEqual(ROMDetailLayout.aspect(of: CGSize(width: 640, height: 480)) ?? 0, 4.0 / 3.0, accuracy: 0.0001)
    }

    #if DEBUG
    /// The fixture the layout UI tests open: its art is drawn in the shapes
    /// the screen has to cope with, and its paths never leave the fixture root.
    func testDetailFixtureDrawsTheShapesItNames() throws {
        let game = try XCTUnwrap(ROMDetailFixture.game("n64:wide"))
        XCTAssertEqual(game.platformSlug, "n64")
        XCTAssertEqual(game.files.count, 1)
        let cover = try XCTUnwrap(game.coverPath.flatMap(ROMDetailFixture.artwork(path:)))
        XCTAssertEqual(cover.size, CGSize(width: 1000, height: 730))
        let still = try XCTUnwrap(game.media.stillPath.flatMap(ROMDetailFixture.artwork(path:)))
        XCTAssertEqual(still.size, CGSize(width: 640, height: 480))
        XCTAssertEqual(game.media.screenPaths.count, 3)

        XCTAssertNil(try XCTUnwrap(ROMDetailFixture.game("gb:none")).coverPath)
        XCTAssertNil(ROMDetailFixture.game(""))
        XCTAssertNil(ROMDetailFixture.artwork(path: "/assets/romm/resources/roms/1/cover.png"))
        XCTAssertEqual(ROMDetailFixture.states(count: 3, romID: game.id).map(\.romID), [game.id, game.id, game.id])
    }
    #endif
}
