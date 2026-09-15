import Foundation
import Channel3API
@testable import Channel3
import XCTest

/// The Apple TV keyboard reports one text change per key, so the Search screen
/// is judged by what a single keystroke costs. These tests pin the two things
/// that keep it usable: a keystroke never blanks the grid it just filled, and a
/// term the user has already been shown never goes back to the server.
final class LibrarySearchTests: XCTestCase {
    func testAnEmptyOrBlankTermClearsInsteadOfSearching() {
        var planner = LibrarySearchPlanner()

        XCTAssertEqual(planner.plan(for: ""), .clear)
        XCTAssertEqual(planner.plan(for: "   \n"), .clear)
    }

    func testAFirstTermGoesToTheServerWithNothingToShowMeanwhile() {
        var planner = LibrarySearchPlanner()

        XCTAssertEqual(planner.plan(for: "zelda"), .fetch(term: "zelda", provisional: []))
    }

    func testTermsAreNormalizedSoCasingAndSpacingShareOneRequest() throws {
        var planner = LibrarySearchPlanner()
        let zelda = try game(id: 1, name: "The Legend of Zelda", file: "zelda.nes")
        planner.record([zelda], for: "zelda")

        XCTAssertEqual(planner.plan(for: "  ZELDA "), .cached([zelda]))
    }

    func testARepeatedTermIsAnsweredFromMemoryWithoutAnotherRequest() throws {
        var planner = LibrarySearchPlanner()
        let results = [
            try game(id: 1, name: "Super Mario Bros.", file: "smb.nes"),
            try game(id: 2, name: "Super Metroid", file: "super-metroid.sfc"),
        ]
        planner.record(results, for: "super")

        // Backspacing to a term already typed — the common way to widen a
        // search — has to come back instantly rather than re-querying RomM.
        XCTAssertEqual(planner.plan(for: "super"), .cached(results))
    }

    func testExtendingATermNarrowsTheResultsAlreadyOnScreenWhileFetching() throws {
        var planner = LibrarySearchPlanner()
        let mario = try game(id: 1, name: "Super Mario Bros.", file: "smb.nes")
        let metroid = try game(id: 2, name: "Super Metroid", file: "super-metroid.sfc")
        planner.record([mario, metroid], for: "super")

        XCTAssertEqual(
            planner.plan(for: "super mar"),
            .fetch(term: "super mar", provisional: [mario])
        )
    }

    func testNarrowingUsesTheLongestCachedPrefixNotTheFirstOne() throws {
        var planner = LibrarySearchPlanner()
        let mario = try game(id: 1, name: "Super Mario Bros.", file: "smb.nes")
        let metroid = try game(id: 2, name: "Super Metroid", file: "super-metroid.sfc")
        // A stale, wider page that no longer reflects what the screen shows.
        planner.record([mario, metroid, try game(id: 3, name: "Sonic", file: "sonic.md")], for: "s")
        planner.record([mario, metroid], for: "super")

        guard case let .fetch(_, provisional) = planner.plan(for: "super m") else {
            return XCTFail("extending a cached term should still fetch")
        }
        XCTAssertEqual(provisional, [mario, metroid])
    }

    func testNarrowingAlsoMatchesTheFileNameTheWayRomMDoes() throws {
        var planner = LibrarySearchPlanner()
        // RomM's `search_term` matches the file a game came from as well as
        // its name, so local narrowing must not drop file-name-only matches.
        let metroid = try game(id: 2, name: "Super Metroid", file: "super-metroid.sfc")
        planner.record([metroid], for: "super")

        XCTAssertEqual(
            planner.plan(for: "super-met"),
            .fetch(term: "super-met", provisional: [metroid])
        )
    }

    func testAnUnrelatedTermDoesNotInheritAnotherTermsResults() throws {
        var planner = LibrarySearchPlanner()
        planner.record([try game(id: 1, name: "Super Mario Bros.", file: "smb.nes")], for: "super")

        XCTAssertEqual(planner.plan(for: "zelda"), .fetch(term: "zelda", provisional: []))
    }

    func testTheCacheEvictsTheLeastRecentlyUsedTerm() throws {
        var planner = LibrarySearchPlanner(capacity: 2)
        let first = try game(id: 1, name: "Alpha", file: "alpha.gb")
        let second = try game(id: 2, name: "Beta", file: "beta.gb")
        let third = try game(id: 3, name: "Gamma", file: "gamma.gb")
        planner.record([first], for: "alpha")
        planner.record([second], for: "beta")
        // Re-reading "alpha" makes "beta" the oldest entry.
        XCTAssertEqual(planner.plan(for: "alpha"), .cached([first]))
        planner.record([third], for: "gamma")

        XCTAssertEqual(planner.plan(for: "alpha"), .cached([first]))
        XCTAssertEqual(planner.plan(for: "beta"), .fetch(term: "beta", provisional: []))
    }

    func testResetForgetsEverythingSoARefreshedLibraryIsNotServedStale() throws {
        var planner = LibrarySearchPlanner()
        planner.record([try game(id: 1, name: "Super Mario Bros.", file: "smb.nes")], for: "super")

        planner.reset()

        XCTAssertEqual(planner.plan(for: "super"), .fetch(term: "super", provisional: []))
    }

    // MARK: - On-device index

    func testAnEmptyIndexIsNotReadySoTheScreenStillAsksTheServer() {
        XCTAssertFalse(LibrarySearchIndex().isReady)
        XCTAssertTrue(LibrarySearchIndex().results(for: "mario", limit: 60).isEmpty)
    }

    func testTheIndexRanksTitlePrefixesAboveIncidentalMatches() throws {
        let index = LibrarySearchIndex(games: [
            try game(id: 1, name: "Bomberman", file: "mario-clone.nes"),
            try game(id: 2, name: "Super Mario Bros.", file: "smb.nes"),
            try game(id: 3, name: "Mario Kart", file: "mario-kart.sfc"),
        ])

        // The title starting with the term, then a word inside the title
        // starting with it, then a match only the file name carries.
        XCTAssertEqual(
            index.results(for: "mario", limit: 60).map(\.displayName),
            ["Mario Kart", "Super Mario Bros.", "Bomberman"]
        )
    }

    func testTheIndexMatchesFileNamesButRanksThemLast() throws {
        let index = LibrarySearchIndex(games: [
            try game(id: 1, name: "Contra", file: "probotector.nes"),
            try game(id: 2, name: "Probotector II", file: "probo2.nes"),
        ])

        XCTAssertEqual(
            index.results(for: "probotector", limit: 60).map(\.displayName),
            ["Probotector II", "Contra"]
        )
    }

    func testTheIndexIgnoresCaseAndSurroundingSpace() throws {
        let index = LibrarySearchIndex(games: [try game(id: 1, name: "Metroid", file: "metroid.nes")])

        XCTAssertEqual(index.results(for: "  METROID ", limit: 60).map(\.id), [1])
        XCTAssertTrue(index.results(for: "   ", limit: 60).isEmpty)
    }

    func testTheIndexHonoursTheResultLimit() throws {
        let games = try (1...80).map { try game(id: $0, name: "Mario \($0)", file: "mario\($0).nes") }
        let index = LibrarySearchIndex(games: games)

        XCTAssertEqual(index.results(for: "mario", limit: 60).count, 60)
        XCTAssertEqual(index.count, 80)
    }

    /// `RomMGame` is decode-only, so fixtures come through the same JSON path
    /// the app uses rather than a test-only initializer.
    private func game(id: Int, name: String, file: String) throws -> RomMGame {
        let json = """
        {
          "id": \(id),
          "name": "\(name)",
          "fs_name_no_tags": "\(file)",
          "platform_display_name": "Nintendo Entertainment System",
          "platform_slug": "nes",
          "created_at": "2026-01-01T00:00:00Z",
          "files": []
        }
        """
        return try JSONDecoder().decode(RomMGame.self, from: Data(json.utf8))
    }
}
