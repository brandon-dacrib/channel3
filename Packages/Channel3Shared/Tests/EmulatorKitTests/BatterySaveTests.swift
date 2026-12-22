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

    @Test func saveStateRoundTripsThroughTheCore() throws {
        let session = try makeSession()
        let size = try session.saveState().count
        #expect(size > 0)

        let written = Data((0..<size).map { UInt8(($0 * 11 + 5) & 0xFF) })
        try session.loadState(written)
        #expect(try session.saveState() == written)
    }

    /// A state comes from the server, so its length is whatever was stored
    /// there. The fixture restores the way careless real cores do — it copies
    /// its whole declared size whatever length it is told — so a host that
    /// hands over the short buffer as it is lets the core read past the end.
    ///
    /// The short state is a slice of a larger buffer filled with 0xFF, which
    /// makes the over-read visible instead of merely undefined: without the
    /// host's zero-filled copy, the bytes after the slice come back as 0xFF.
    @Test func aShortSaveStateIsNeverReadPastItsEnd() throws {
        let session = try makeSession()
        let size = try session.saveState().count
        try #require(size > 4)
        try session.loadState(Data(repeating: 0xAA, count: size))

        // The slice must not start at index 0: `Data` copies a short slice
        // from the front into inline storage, which would hide the buffer
        // behind it. From further in, it shares the backing bytes.
        let backing = Data(repeating: 0xFF, count: size * 4)
        let short = backing[size..<(size + 4)]
        try session.loadState(short)

        let restored = try session.saveState()
        #expect(Array(restored.prefix(4)) == [0xFF, 0xFF, 0xFF, 0xFF])
        #expect(restored.dropFirst(4).allSatisfy { $0 == 0 })
    }

    @Test func aSaveStateLongerThanTheCoreExpectsIsPassedThrough() throws {
        let session = try makeSession()
        let size = try session.saveState().count

        // Cores with variable-size states accept more than the size they
        // report up front, so a longer state is the core's to judge.
        let long = Data((0..<(size * 2)).map { UInt8($0 & 0xFF) })
        try session.loadState(long)
        #expect(try session.saveState() == long.prefix(size))
    }
}
