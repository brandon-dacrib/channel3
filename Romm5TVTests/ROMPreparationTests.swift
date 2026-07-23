import EmulatorKit
import Foundation
import Romm5Domain
@testable import Romm5TV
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
