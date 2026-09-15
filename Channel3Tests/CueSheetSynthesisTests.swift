import EmulatorKit
import Foundation
@testable import Channel3
import XCTest

/// A CD core is handed a *cue sheet*, not a raw track: the cue describes the
/// track layout and sector mode. RomM serves whatever was uploaded, and a
/// PlayStation title stored as a lone `.bin` with no `.cue` is common — the core
/// rejects it and the user sees "the bundled core rejected this ROM" (reported
/// for Resident Evil - Survivor, which is stored on the paired server as a bare
/// `Resident Evil - Survivor (Europe).bin`).
///
/// These tests use synthesized sector headers, never real disc content.
@MainActor
final class CueSheetSynthesisTests: XCTestCase {
    /// Builds a file whose first 16 bytes are a valid raw-sector header for the
    /// given mode, which is all `discTrackMode` inspects.
    private func makeRawSector(mode: UInt8, in directory: URL, named name: String) throws -> URL {
        var bytes: [UInt8] = [0x00] + Array(repeating: 0xFF, count: 10) + [0x00]
        bytes += [0x00, 0x02, 0x00, mode]
        bytes += Array(repeating: 0x00, count: 2352 - bytes.count)
        let url = directory.appending(path: name, directoryHint: .notDirectory)
        try Data(bytes).write(to: url, options: .atomic)
        return url
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "cue-synthesis-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testReadsTheTrackModeFromARawSectorHeader() throws {
        let directory = try makeDirectory()
        let mode2 = try makeRawSector(mode: 2, in: directory, named: "mode2.bin")
        let mode1 = try makeRawSector(mode: 1, in: directory, named: "mode1.bin")
        XCTAssertEqual(ServerConnectionCoordinator.discTrackMode(of: mode2), "MODE2")
        XCTAssertEqual(ServerConnectionCoordinator.discTrackMode(of: mode1), "MODE1")
    }

    /// No sync pattern means the file is not a raw track — it may be ISO-2048 or
    /// not a disc image at all. Inventing a cue for it would be a guess.
    func testDeclinesToGuessAModeForANonSectorFile() throws {
        let directory = try makeDirectory()
        let url = directory.appending(path: "not-a-disc.bin", directoryHint: .notDirectory)
        try Data(repeating: 0xAB, count: 4096).write(to: url, options: .atomic)
        XCTAssertNil(ServerConnectionCoordinator.discTrackMode(of: url))
    }

    func testWritesACueSheetBesideABareDiscImage() throws {
        let directory = try makeDirectory()
        let staging = directory.appending(path: "staging", directoryHint: .isDirectory)
        let image = try makeRawSector(mode: 2, in: directory, named: "Some Game (Europe).bin")

        let cueURL = try XCTUnwrap(ServerConnectionCoordinator.cueSheetURLIfNeeded(
            for: image,
            core: .pcsxRearmed,
            stagingDirectory: staging
        ))

        XCTAssertEqual(cueURL.pathExtension, "cue")
        let sheet = try String(contentsOf: cueURL, encoding: .utf8)
        XCTAssertTrue(sheet.contains("TRACK 01 MODE2/2352"), sheet)
        // The cue references the image by name, so the image must sit beside it.
        XCTAssertTrue(sheet.contains("FILE \"Some Game (Europe).bin\" BINARY"), sheet)
        let sibling = cueURL.deletingLastPathComponent()
            .appending(path: "Some Game (Europe).bin", directoryHint: .notDirectory)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sibling.path))
    }

    /// A complete upload already has its cue; that one is authoritative and
    /// carries real track boundaries a synthesized sheet cannot recover.
    func testPrefersAnExistingCueSheet() throws {
        let directory = try makeDirectory()
        let image = try makeRawSector(mode: 2, in: directory, named: "Complete.bin")
        let existing = directory.appending(path: "Complete.cue", directoryHint: .notDirectory)
        try "FILE \"Complete.bin\" BINARY\n".write(to: existing, atomically: true, encoding: .utf8)

        let resolved = try ServerConnectionCoordinator.cueSheetURLIfNeeded(
            for: image,
            core: .pcsxRearmed,
            stagingDirectory: directory.appending(path: "staging", directoryHint: .isDirectory)
        )
        XCTAssertEqual(resolved, existing)
    }

    /// Cartridge cores must be handed their ROM untouched.
    func testLeavesNonDiscCoresAlone() throws {
        let directory = try makeDirectory()
        let image = try makeRawSector(mode: 2, in: directory, named: "cart.bin")
        XCTAssertNil(try ServerConnectionCoordinator.cueSheetURLIfNeeded(
            for: image,
            core: .gearsystem,
            stagingDirectory: directory
        ))
    }

    /// libretro says nothing about path length and cores disagree: PCSX-ReARMed
    /// defines `MAXPATHLEN 256` and `strncpy`s into it, so a longer path is
    /// silently truncated and the open fails with "No such file or directory"
    /// for a file that exists. That is what actually made Resident Evil -
    /// Survivor unplayable — the staged path reached exactly 255 characters and
    /// the core was handed one chopped mid-UUID. The cue and the image it
    /// references must both stay inside the budget.
    func testStagedDiscPathsStayWithinTheSmallestKnownCorePathBuffer() throws {
        let directory = try makeDirectory()
        // Long enough that the *path* blows the 256-byte budget, but still a
        // legal filename (the filesystem caps a single component at 255 bytes).
        let longName = String(repeating: "Very Long Game Title ", count: 5) + "(Europe)"
        let image = try makeRawSector(mode: 2, in: directory, named: "\(longName).bin")

        let cueURL = try XCTUnwrap(ServerConnectionCoordinator.cueSheetURLIfNeeded(
            for: image,
            core: .pcsxRearmed,
            stagingDirectory: directory.appending(path: "staging", directoryHint: .isDirectory)
        ))

        let limit = ServerConnectionCoordinator.maximumCorePathLength
        XCTAssertLessThanOrEqual(cueURL.path.count, limit, cueURL.path)

        // The core opens the image named inside the cue, so that path counts too.
        let sheet = try String(contentsOf: cueURL, encoding: .utf8)
        let referenced = try XCTUnwrap(
            sheet.split(separator: "\"").dropFirst().first.map(String.init),
            sheet
        )
        let imagePath = cueURL.deletingLastPathComponent()
            .appending(path: referenced, directoryHint: .notDirectory)
        XCTAssertLessThanOrEqual(imagePath.path.count, limit, imagePath.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: imagePath.path), imagePath.path)
    }

    /// A name that already fits must not be mangled — the staged file should
    /// still be recognisable when debugging a failed launch.
    func testShortNamesArePreservedExactly() throws {
        let directory = try makeDirectory()
        XCTAssertEqual(
            ServerConnectionCoordinator.shortenedBaseName("Some Game (Europe)", in: directory),
            "Some Game (Europe)"
        )
    }

    /// End to end through the real launch path: a bare `.bin` must arrive at the
    /// core as a `.cue`, which is the whole fix.
    func testPlayableURLHandsTheCoreACueSheetForABareBin() throws {
        let directory = try makeDirectory()
        let image = try makeRawSector(mode: 2, in: directory, named: "Bare Game.bin")
        let resolved = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: image,
            core: .pcsxRearmed,
            stagingDirectory: directory.appending(path: "staging", directoryHint: .isDirectory)
        )
        XCTAssertEqual(resolved.pathExtension, "cue")
    }
}
