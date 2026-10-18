import EmulatorKit
import Foundation
import Channel3API
import Channel3Domain
@testable import Channel3
import XCTest

/// Covers the decision the launch path makes about a downloaded RomM file:
/// hand it to the core as-is, or expand the archive first. Fixtures are
/// synthesized ZIPs — no ROM content is bundled.
@MainActor
final class ROMPreparationTests: XCTestCase {
    private var directory = URL(filePath: NSTemporaryDirectory())

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "ROMPreparationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testPlainROMsAreHandedToTheCoreUnchanged() throws {
        let download = try write(Data([0x00, 0x01, 0x02, 0x03, 0x04]), named: "Game.gb")

        let playable = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download,
            core: .gambatte,
            stagingDirectory: staging
        )

        XCTAssertEqual(playable, download)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staging.path))
    }

    func testZippedROMsAreExpandedForCoresThatCannotReadArchives() throws {
        let contents = Data((0..<2_048).map { UInt8($0 % 251) })
        let download = try write(storedZIP(entries: ["Super Game.gb": contents]), named: "Super Game.zip")

        let playable = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download,
            core: .gambatte,
            stagingDirectory: staging
        )

        XCTAssertEqual(playable.lastPathComponent, "Super Game.gb")
        XCTAssertEqual(try Data(contentsOf: playable), contents)
    }

    func testArcadeROMSetsReachTheCoreStillZipped() throws {
        let download = try write(storedZIP(entries: ["cpu1.rom": Data(repeating: 0xA5, count: 512)]), named: "sf2.zip")

        let playable = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download,
            core: .mame2003Plus,
            stagingDirectory: staging
        )

        XCTAssertEqual(playable, download)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staging.path))
    }

    func testASecondLaunchReusesTheAlreadyExpandedFile() throws {
        let download = try write(storedZIP(entries: ["Game.gb": Data(repeating: 0x11, count: 256)]), named: "Game.zip")

        let first = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download, core: .gambatte, stagingDirectory: staging
        )
        let marker = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes([.modificationDate: marker], ofItemAtPath: first.path)

        let second = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download, core: .gambatte, stagingDirectory: staging
        )

        XCTAssertEqual(second, first)
        let modified = try FileManager.default.attributesOfItem(atPath: second.path)[.modificationDate] as? Date
        XCTAssertEqual(modified, marker, "the expanded ROM was needlessly rewritten")
    }

    func testATruncatedLeftoverIsExpandedAgain() throws {
        let contents = Data(repeating: 0x22, count: 1_024)
        let download = try write(storedZIP(entries: ["Game.gb": contents]), named: "Game.zip")
        let first = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download, core: .gambatte, stagingDirectory: staging
        )
        try Data(repeating: 0x22, count: 8).write(to: first)

        let second = try ServerConnectionCoordinator.playableURL(
            forDownloadAt: download, core: .gambatte, stagingDirectory: staging
        )

        XCTAssertEqual(try Data(contentsOf: second), contents)
    }

    func testUnsupportedArchiveFormatsFailWithAnActionableMessage() throws {
        let download = try write(Data([0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C, 0x00, 0x04]), named: "Game.7z")

        XCTAssertThrowsError(
            try ServerConnectionCoordinator.playableURL(
                forDownloadAt: download, core: .gambatte, stagingDirectory: staging
            )
        ) { error in
            XCTAssertEqual(error as? ROMArchiveError, .unsupportedFormat("7-Zip"))
            XCTAssertEqual(
                error.localizedDescription,
                "7-Zip archives are not supported. Store this ROM uncompressed or as a ZIP in RomM."
            )
        }
    }

    // MARK: - Helpers

    private var staging: URL {
        directory.appending(path: "expanded", directoryHint: .isDirectory)
    }

    private func write(_ data: Data, named name: String) throws -> URL {
        let url = directory.appending(path: name, directoryHint: .notDirectory)
        try data.write(to: url)
        return url
    }

    /// A minimal uncompressed ZIP. Only what these cases need; the archive
    /// reader itself is exercised in depth by `ROMArchiveTests`.
    private func storedZIP(entries: [String: Data]) -> Data {
        var local = Data()
        var central = Data()

        for (path, contents) in entries.sorted(by: { $0.key < $1.key }) {
            let name = Data(path.utf8)
            let crc = Self.crc32(contents)
            let offset = UInt32(local.count)

            local.append(uint32: 0x0403_4B50)
            local.append(uint16: 20)
            local.append(uint16: 0x0800)
            local.append(uint16: 0)                 // stored
            local.append(uint32: 0)                 // time and date
            local.append(uint32: crc)
            local.append(uint32: UInt32(contents.count))
            local.append(uint32: UInt32(contents.count))
            local.append(uint16: UInt16(name.count))
            local.append(uint16: 0)
            local.append(name)
            local.append(contents)

            central.append(uint32: 0x0201_4B50)
            central.append(uint16: 0x0314)
            central.append(uint16: 20)
            central.append(uint16: 0x0800)
            central.append(uint16: 0)
            central.append(uint32: 0)
            central.append(uint32: crc)
            central.append(uint32: UInt32(contents.count))
            central.append(uint32: UInt32(contents.count))
            central.append(uint16: UInt16(name.count))
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint32: UInt32(0o100_644) << 16)
            central.append(uint32: offset)
            central.append(name)
        }

        var archive = local
        let centralOffset = UInt32(archive.count)
        archive.append(central)
        archive.append(uint32: 0x0605_4B50)
        archive.append(uint16: 0)
        archive.append(uint16: 0)
        archive.append(uint16: UInt16(entries.count))
        archive.append(uint16: UInt16(entries.count))
        archive.append(uint32: UInt32(central.count))
        archive.append(uint32: centralOffset)
        archive.append(uint16: 0)
        return archive
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var state: UInt32 = 0xFFFF_FFFF
        for byte in data {
            state ^= UInt32(byte)
            for _ in 0..<8 {
                state = (state & 1) != 0 ? (0xEDB8_8320 ^ (state >> 1)) : (state >> 1)
            }
        }
        return state ^ 0xFFFF_FFFF
    }
}

/// Covers the two decisions the ROM detail screen makes before Play: which of a
/// RomM entry's files boots, and whether the platform can be played at all.
@MainActor
final class ROMDetailSelectionTests: XCTestCase {
    // MARK: - File ranking

    func testCoreDeclaredExtensionOutranksABundledManual() {
        let files = [
            file(id: 1, "Read Me.txt", isTopLevel: true),
            file(id: 2, "Cover.png"),
            file(id: 3, "Example.gb")
        ]

        let ranked = rankedLaunchFiles(files, core: .gambatte)

        // The manual and the cover scan are not launch candidates at all, so
        // the picker never offers them and Play cannot default to one.
        XCTAssertEqual(ranked.map(\.id), [3])
    }

    func testDescriptorOutranksTheTracksItReferences() {
        let files = [
            file(id: 1, "Example (Track 01).bin"),
            file(id: 2, "Example.cue"),
            file(id: 3, "Example (Track 02).bin")
        ]

        let ranked = rankedLaunchFiles(files, core: .pcsxRearmed)

        // A .cue names its own tracks; booting a raw track instead is the
        // classic way a disc game starts at the wrong place or not at all.
        XCTAssertEqual(ranked.first?.id, 2)
    }

    func testEveryDiscOfAMultiDiscSetStaysSelectable() {
        let files = [
            file(id: 1, "Example (Disc 1).cue", isTopLevel: true),
            file(id: 2, "Example (Disc 2).cue")
        ]

        let ranked = rankedLaunchFiles(files, core: .pcsxRearmed)

        // Both discs must remain in the list: the old launch path took
        // `files.first(where: \.isTopLevel)` and gave no way to reach disc 2.
        XCTAssertEqual(ranked.count, 2)
        XCTAssertEqual(Set(ranked.map(\.id)), [1, 2])
        XCTAssertEqual(ranked.first?.id, 1, "The top-level file breaks the tie")
    }

    func testAnEntryOfOnlyDocumentsStillOffersItsFiles() {
        let files = [file(id: 1, "Read Me.txt"), file(id: 2, "Scan.png")]

        let ranked = rankedLaunchFiles(files, core: .gambatte)

        // Better to offer a doomed choice than to claim the entry has no files.
        XCTAssertEqual(Set(ranked.map(\.id)), [1, 2])
    }

    func testRankingPrefersTheExtensionTheChosenCoreDeclares() {
        let files = [file(id: 1, "Example.gg"), file(id: 2, "Example.sms")]

        // Gearsystem declares both; mGBA declares neither, so it must not
        // silently reorder them into a false preference.
        XCTAssertEqual(rankedLaunchFiles(files, core: .gearsystem).count, 2)
        XCTAssertEqual(rankedLaunchFiles(files, core: .mgba).map(\.id), [1, 2])
    }

    // MARK: - Platform support

    func testUnmappedPlatformIsReportedAsUnplayableWithAReason() {
        let support = platformSupport(forRomMPlatformSlug: "sega-pico")

        XCTAssertEqual(support, .unmappedPlatform)
        XCTAssertFalse(support.isPlayable)
        XCTAssertNil(support.core)
        XCTAssertNotNil(support.shortReason)
        XCTAssertEqual(
            support.explanation(platformName: "Sega Pico"),
            "No bundled Libretro core is available for Sega Pico."
        )
    }

    func testMappedButUnbundledCoreIsUnplayableAndNamesTheCore() {
        // The test bundle carries no core frameworks, so this exercises the
        // "catalogue knows a core, this build does not ship it" branch.
        let support = platformSupport(
            forRomMPlatformSlug: "gb",
            in: Bundle(for: ROMDetailSelectionTests.self)
        )

        XCTAssertEqual(support, .coreNotBundled(.gambatte))
        XCTAssertFalse(support.isPlayable)
        XCTAssertEqual(support.core, .gambatte)
        XCTAssertEqual(
            support.explanation(platformName: "Game Boy"),
            "Gambatte supports Game Boy in RomM's EmulatorJS catalogue, but that tvOS core is not bundled in this build yet."
        )
    }

    func testBundledPlatformIsPlayableAndCarriesNoReason() {
        let support = platformSupport(forRomMPlatformSlug: "gb")

        XCTAssertEqual(support, .supported(.gambatte))
        XCTAssertTrue(support.isPlayable)
        XCTAssertNil(support.shortReason)
        XCTAssertNil(support.explanation(platformName: "Game Boy"))
    }

    func testPlatformSupportFallsBackToTheFilesystemSlug() throws {
        // RomM installs differ in which slug matches the catalogue; a library
        // organised by folder name must not be written off as unsupported.
        let platform = try JSONDecoder().decode(RomMPlatform.self, from: Data("""
        {"id":1,"slug":"gameboy-custom","fs_slug":"gb","name":"Game Boy","rom_count":3}
        """.utf8))

        XCTAssertEqual(platformSupport(for: platform), .supported(.gambatte))
    }

    // MARK: - Library visibility

    /// Since build 43 the library shows only what this build can play, so a
    /// platform whose core is deliberately unbundled (Sega 32X), needs firmware
    /// (ColecoVision), or has no core in RomM's catalogue (ScummVM) is absent
    /// rather than shaded. Nintendo 64 has been playable since build 50.
    func testLibraryHidesEveryPlatformThisBuildCannotPlay() throws {
        let platforms = try [
            ("gb", "Game Boy"), ("sega32", "Sega 32X"), ("colecovision", "ColecoVision"),
            ("scummvm", "ScummVM"), ("atari7800", "Atari 7800"), ("n64", "Nintendo 64"),
        ].enumerated().map { index, entry in
            try JSONDecoder().decode(RomMPlatform.self, from: Data("""
            {"id":\(index + 1),"slug":"\(entry.0)","name":"\(entry.1)","rom_count":1}
            """.utf8))
        }

        XCTAssertEqual(playablePlatforms(platforms).map(\.slug), ["gb", "atari7800", "n64"])
        // The test bundle carries no cores, so nothing is playable there.
        XCTAssertTrue(playablePlatforms(platforms, in: Bundle(for: ROMDetailSelectionTests.self)).isEmpty)
    }

    func testLibraryHidesGamesFromPlatformsItCannotPlay() throws {
        let games = try [
            (1, "gb"), (2, "sega32"), (3, "gb"), (4, "colecovision"), (5, "scummvm"), (6, "jaguar"),
        ].map { id, slug in
            try JSONDecoder().decode(RomMGame.self, from: Data("""
            {"id":\(id),"name":"Game \(id)","fs_name_no_tags":"game\(id)","platform_slug":"\(slug)",
             "platform_display_name":"\(slug)","created_at":"2026-01-01T00:00:00Z","files":[]}
            """.utf8))
        }

        XCTAssertEqual(playableGames(games).map(\.id), [1, 3, 6])
        XCTAssertTrue(playableGames(games, in: Bundle(for: ROMDetailSelectionTests.self)).isEmpty)
    }

    // MARK: - Firmware from RomM

    private func platform(_ slug: String, id: Int = 1, firmware: [(id: Int, name: String, missing: Bool)] = []) throws -> RomMPlatform {
        let rows = firmware.map {
            """
            {"id":\($0.id),"platform_id":\(id),"file_name":"\($0.name)","file_size_bytes":100,"missing_from_fs":\($0.missing)}
            """
        }.joined(separator: ",")
        return try JSONDecoder().decode(RomMPlatform.self, from: Data("""
        {"id":\(id),"slug":"\(slug)","name":"\(slug)","rom_count":1,"firmware":[\(rows)]}
        """.utf8))
    }

    /// A BIOS-dependent core is playable exactly when RomM holds the firmware
    /// it looks for: a system that works in RomM's player works here.
    func testBIOSPlatformIsPlayableWhenRomMHoldsTheFirmware() throws {
        XCTAssertEqual(
            platformSupport(for: try platform("saturn")),
            .requiresBIOS(.mednafenSaturn)
        )
        XCTAssertEqual(
            platformSupport(for: try platform("saturn", firmware: [(31, "SEGA_101.BIN", false)])),
            .supported(.mednafenSaturn)
        )
        // A file RomM lists but has lost from disk does not count, and neither
        // does an unrelated upload.
        XCTAssertEqual(
            platformSupport(for: try platform("saturn", firmware: [(31, "sega_101.bin", true), (32, "readme.txt", false)])),
            .requiresBIOS(.mednafenSaturn)
        )
        XCTAssertEqual(
            platformSupport(for: try platform("colecovision", firmware: [(40, "coleco.rom", false)])),
            .supported(.gearColeco)
        )
        XCTAssertEqual(
            platformSupport(for: try platform("pc-fx", firmware: [(41, "pcfx.rom", false)])),
            .supported(.mednafenPcfx)
        )
    }

    func testGamesOnBIOSPlatformsAreShownOnceRomMHoldsTheFirmware() throws {
        let saturnGame = try JSONDecoder().decode(RomMGame.self, from: Data("""
        {"id":7,"name":"Nights","fs_name_no_tags":"nights","platform_slug":"saturn",
         "platform_display_name":"Sega Saturn","created_at":"2026-01-01T00:00:00Z","files":[]}
        """.utf8))

        // Platforms not loaded yet, or loaded without firmware: hidden.
        XCTAssertTrue(playableGames([saturnGame]).isEmpty)
        XCTAssertTrue(playableGames([saturnGame], platforms: [try platform("saturn", id: 9)]).isEmpty)
        XCTAssertEqual(platformSupport(forGame: saturnGame, platforms: []), .requiresBIOS(.mednafenSaturn))

        let withFirmware = try platform("saturn", id: 9, firmware: [(31, "sega_101.bin", false)])
        XCTAssertEqual(playableGames([saturnGame], platforms: [withFirmware]).map(\.id), [7])
        XCTAssertEqual(platformSupport(forGame: saturnGame, platforms: [withFirmware]), .supported(.mednafenSaturn))
    }

    // MARK: - Last played

    func testLastPlayedReadsBothTimestampShapesRomMSends() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let anHourEarlier = "2026-05-29T10:26:40Z"

        XCTAssertNotNil(ROMDetailView.lastPlayedDescription(anHourEarlier, now: now))
        XCTAssertNotNil(
            ROMDetailView.lastPlayedDescription("2026-05-29T10:26:40.123Z", now: now)
        )
        XCTAssertNil(ROMDetailView.lastPlayedDescription(nil, now: now))
        XCTAssertNil(ROMDetailView.lastPlayedDescription("", now: now))
        XCTAssertNil(ROMDetailView.lastPlayedDescription("never", now: now))
    }

    private func file(id: Int, _ name: String, isTopLevel: Bool = false) -> RomMGameFile {
        try! JSONDecoder().decode(RomMGameFile.self, from: Data("""
        {"id":\(id),"file_name":"\(name)","is_top_level":\(isTopLevel)}
        """.utf8))
    }
}

private extension Data {
    mutating func append(uint16 value: UInt16) {
        append(contentsOf: [UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)])
    }

    mutating func append(uint32 value: UInt32) {
        append(contentsOf: [
            UInt8(truncatingIfNeeded: value),
            UInt8(truncatingIfNeeded: value >> 8),
            UInt8(truncatingIfNeeded: value >> 16),
            UInt8(truncatingIfNeeded: value >> 24)
        ])
    }
}
