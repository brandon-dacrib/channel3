import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
import Testing

/// Drives the real libretro host against a purpose-built fixture core (see
/// `TestLibretroCore.c`) to prove battery SRAM round-trips through the whole
/// chain: `LibretroSession.loadBatterySave` writes into the core's
/// `RETRO_MEMORY_SAVE_RAM`, and `batterySave()` reads the same bytes back. The
/// app ships no loadable core into unit tests, so the fixture stands in for one.
@MainActor
struct BatterySaveTests {
    /// Resolves the fixture core's on-disk path via `dladdr` on its marker
    /// symbol, so the host can dlopen it exactly like a bundled core.
    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    /// Writes a throwaway ROM the host can `fopen`; the fixture ignores its
    /// contents but the host requires a non-empty file on disk.
    private static func makeROM() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "channel3-battery-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: url)
        return url
    }

    private func makeSession() throws -> LibretroSession {
        try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: Self.makeROM(),
            systemDirectoryURL: FileManager.default.temporaryDirectory
        )
    }

    @Test func batterySaveRoundTripsThroughTheCore() throws {
        let session = try makeSession()

        // The fixture reports a fixed-size battery, so a save is available.
        let initial = try #require(session.batterySave())
        #expect(!initial.isEmpty)

        // Write a distinct pattern, then read it straight back.
        let written = Data((0..<initial.count).map { UInt8(($0 * 7 + 3) & 0xFF) })
        #expect(session.loadBatterySave(written))
        #expect(session.batterySave() == written)
    }

    @Test func loadBatterySaveRejectsAMismatchedSize() throws {
        let session = try makeSession()
        let size = try #require(session.batterySave()).count

        // A save whose length doesn't match the core's SRAM must be refused,
        // not truncated — it does not belong to this game/core.
        #expect(!session.loadBatterySave(Data(count: size + 1)))
        #expect(!session.loadBatterySave(Data()))
    }

    @Test func playerInputsReachDistinctLibretroPorts() throws {
        let session = try makeSession()
        var playerOne = GameInput()
        playerOne.primary = true
        var playerTwo = GameInput()
        playerTwo.start = true
        var playerThree = GameInput()
        playerThree.up = true
        var playerFour = GameInput()
        playerFour.primary = true
        playerFour.start = true
        playerFour.up = true

        session.step([playerOne, playerTwo, playerThree, playerFour])

        let snapshot = try #require(session.batterySave())
        #expect(Array(snapshot.prefix(4)) == [1, 2, 4, 7])
    }
}
