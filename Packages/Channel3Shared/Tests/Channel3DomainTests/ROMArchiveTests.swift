import Compression
import Foundation
import Channel3Domain
import XCTest

/// ROM archives are synthesized byte-for-byte in the test, so no ROM content is
/// committed and hostile layouts (traversal, bombs, bad checksums) can be built
/// exactly.
final class ROMArchiveTests: XCTestCase {
    private var directory = URL(filePath: NSTemporaryDirectory())

    override func setUpWithError() throws {
        directory = URL(filePath: NSTemporaryDirectory())
            .appending(path: "ROMArchiveTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Format probing

    func testIdentifiesArchiveFormatsByMagicBytes() throws {
        let zip = try write(archive: ZIPBuilder(entries: [.stored(path: "Game.gb", contents: rom(64))]).data(), named: "a.zip")
        let sevenZip = try write(archive: Data([0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C, 0x00, 0x04]), named: "a.7z")
        let rar = try write(archive: Data([0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00]), named: "a.rar")
        let raw = try write(archive: rom(128), named: "a.gb")

        XCTAssertEqual(ROMArchive.format(of: zip), .zip)
        XCTAssertEqual(ROMArchive.format(of: sevenZip), .sevenZip)
        XCTAssertEqual(ROMArchive.format(of: rar), .rar)
        XCTAssertEqual(ROMArchive.format(of: raw), .other)
        XCTAssertEqual(ROMArchive.format(of: directory.appending(path: "missing.zip")), .other)
    }

    // MARK: - Extraction

    func testExpandsAStoredEntryToItsExactBytes() throws {
        let contents = rom(4_096)
        let url = try write(archive: ZIPBuilder(entries: [.stored(path: "Super Game.gb", contents: contents)]).data(), named: "stored.zip")

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.lastPathComponent, "Super Game.gb")
        XCTAssertEqual(try Data(contentsOf: playable), contents)
    }

    func testExpandsADeflatedEntryToItsExactBytes() throws {
        let contents = rom(200_000)
        let url = try write(archive: ZIPBuilder(entries: [.deflated(path: "Super Game.gbc", contents: contents)]).data(), named: "deflated.zip")

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb", "gbc"], into: staging)

        XCTAssertEqual(try Data(contentsOf: playable), contents)
    }

    func testPrefersTheExtensionTheSelectedCoreAcceptsOverALargerFile() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [
                .stored(path: "readme.txt", contents: rom(10)),
                .stored(path: "scans/cover.png", contents: rom(90_000)),
                .stored(path: "Super Game.gb", contents: rom(1_024))
            ]).data(),
            named: "mixed.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.lastPathComponent, "Super Game.gb")
    }

    func testFallsBackToTheLargestContentFileForAnUnfamiliarExtension() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [
                .stored(path: "notes.nfo", contents: rom(4_000)),
                .stored(path: "Game.xyz", contents: rom(2_048)),
                .stored(path: "small.xyz", contents: rom(16))
            ]).data(),
            named: "unfamiliar.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.lastPathComponent, "Game.xyz")
    }

    func testExpandsCompanionTracksAlongsideASelectedDescriptor() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [
                .stored(path: "Game (Track 1).bin", contents: rom(8_192)),
                .stored(path: "Game.cue", contents: Data("FILE \"Game (Track 1).bin\" BINARY".utf8))
            ]).data(),
            named: "disc.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(
            preferredExtensions: ["cue", "bin", "chd"],
            into: staging
        )

        XCTAssertEqual(playable.lastPathComponent, "Game.cue")
        XCTAssertTrue(FileManager.default.fileExists(atPath: staging.appending(path: "Game (Track 1).bin").path))
    }

    func testSkipsMacOSMetadataEntries() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [
                .stored(path: "__MACOSX/._Game.gb", contents: rom(50_000)),
                .stored(path: ".DS_Store", contents: rom(20_000)),
                .stored(path: "Game.gb", contents: rom(1_024))
            ]).data(),
            named: "macos.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.lastPathComponent, "Game.gb")
    }

    // MARK: - Archive attack defenses

    func testStripsTraversalAndAbsolutePathsSoEntriesStayInsideTheDestination() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [.stored(path: "../../../../etc/Game.gb", contents: rom(64))]).data(),
            named: "traversal.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.path, staging.appending(path: "etc/Game.gb").path)
        XCTAssertTrue(playable.standardizedFileURL.path.hasPrefix(staging.standardizedFileURL.path + "/"))
    }

    func testIgnoresSymbolicLinkEntries() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [
                .symlink(path: "Game.gb", target: "/etc/passwd"),
                .stored(path: "Real Game.gb", contents: rom(512))
            ]).data(),
            named: "symlink.zip"
        )

        let playable = try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)

        XCTAssertEqual(playable.lastPathComponent, "Real Game.gb")
    }

    func testRejectsAnEntryThatExpandsBeyondItsDeclaredSize() throws {
        var builder = ZIPBuilder(entries: [.deflated(path: "Bomb.gb", contents: Data(repeating: 0, count: 5_000_000))])
        builder.declaredUncompressedSize = 1_024

        let url = try write(archive: builder.data(), named: "bomb.zip")

        XCTAssertThrowsError(
            try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)
        ) { error in
            guard case .malformed = error as? ROMArchiveError else {
                return XCTFail("expected a malformed-archive error, got \(error)")
            }
        }
        XCTAssertEqual(try stagedFileNames(), [])
    }

    func testRejectsAnEntryLargerThanTheConfiguredLimit() throws {
        let url = try write(archive: ZIPBuilder(entries: [.stored(path: "Game.gb", contents: rom(4_096))]).data(), named: "large.zip")
        let limits = ROMArchive.Limits(maximumEntryBytes: 1_024, maximumTotalBytes: 1_024)

        XCTAssertThrowsError(
            try ROMArchive(fileURL: url, limits: limits).extractPlayableFile(preferredExtensions: ["gb"], into: staging)
        ) { error in
            guard case .limitExceeded = error as? ROMArchiveError else {
                return XCTFail("expected a limit error, got \(error)")
            }
        }
    }

    func testRejectsACorruptEntryAndLeavesNoPartialFile() throws {
        var builder = ZIPBuilder(entries: [.stored(path: "Game.gb", contents: rom(2_048))])
        builder.corruptChecksum = true

        let url = try write(archive: builder.data(), named: "corrupt.zip")

        XCTAssertThrowsError(
            try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)
        ) { error in
            guard case .malformed = error as? ROMArchiveError else {
                return XCTFail("expected a malformed-archive error, got \(error)")
            }
        }
        XCTAssertEqual(try stagedFileNames(), [])
    }

    func testReportsAPasswordProtectedArchiveClearly() throws {
        var builder = ZIPBuilder(entries: [.stored(path: "Game.gb", contents: rom(256))])
        builder.markEncrypted = true

        let url = try write(archive: builder.data(), named: "encrypted.zip")

        XCTAssertThrowsError(
            try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)
        ) { error in
            XCTAssertEqual(error as? ROMArchiveError, .encrypted)
        }
    }

    func testReportsAnUnsupportedCompressionMethodClearly() throws {
        var builder = ZIPBuilder(entries: [.stored(path: "Game.gb", contents: rom(256))])
        builder.overrideMethod = 93 // Zstandard

        let url = try write(archive: builder.data(), named: "zstd.zip")

        XCTAssertThrowsError(
            try ROMArchive(fileURL: url).extractPlayableFile(preferredExtensions: ["gb"], into: staging)
        ) { error in
            XCTAssertEqual(error as? ROMArchiveError, .unsupportedFormat("compression method 93"))
        }
    }

    func testReportsAnArchiveWithNothingPlayable() throws {
        let url = try write(
            archive: ZIPBuilder(entries: [.stored(path: "readme.txt", contents: rom(32))]).data(),
            named: "empty.zip"
        )

        XCTAssertThrowsError(try ROMArchive(fileURL: url).playableEntry()) { error in
            XCTAssertEqual(error as? ROMArchiveError, .noPlayableFile)
        }
    }

    func testRejectsAFileThatIsNotAnArchive() throws {
        let url = try write(archive: rom(4_096), named: "plain.gb")

        XCTAssertThrowsError(try ROMArchive(fileURL: url)) { error in
            XCTAssertEqual(error as? ROMArchiveError, .notAnArchive)
        }
    }

    // MARK: - Helpers

    private var staging: URL {
        directory.appending(path: "staging", directoryHint: .isDirectory)
    }

    private func stagedFileNames() throws -> [String] {
        guard let enumerator = FileManager.default.enumerator(at: staging, includingPropertiesForKeys: nil) else {
            return []
        }
        return enumerator.compactMap { ($0 as? URL)?.lastPathComponent }.sorted()
    }

    private func write(archive: Data, named name: String) throws -> URL {
        let url = directory.appending(path: name, directoryHint: .notDirectory)
        try archive.write(to: url)
        return url
    }

    /// Deterministic pseudo-content: never real ROM data, but incompressible
    /// enough that DEFLATE fixtures exercise a real stream.
    private func rom(_ count: Int) -> Data {
        var value: UInt32 = 0x1234_5678
        var bytes = [UInt8]()
        bytes.reserveCapacity(count)
        for _ in 0..<count {
            value = value &* 1_664_525 &+ 1_013_904_223
            bytes.append(UInt8(truncatingIfNeeded: value >> 16))
        }
        return Data(bytes)
    }
}

// MARK: - ZIP fixture builder

private struct ZIPBuilder {
    enum Entry {
        case stored(path: String, contents: Data)
        case deflated(path: String, contents: Data)
        case symlink(path: String, target: String)
    }

    var entries: [Entry]
    /// Overrides the declared expanded size, to model a decompression bomb.
    var declaredUncompressedSize: UInt32?
    var corruptChecksum = false
    var markEncrypted = false
    var overrideMethod: UInt16?

    init(entries: [Entry]) {
        self.entries = entries
    }

    func data() throws -> Data {
        var local = Data()
        var central = Data()
        var count: UInt16 = 0

        for entry in entries {
            let path: String
            let payload: Data
            let expanded: Data
            var method: UInt16
            var mode: UInt32 = 0o100_644

            switch entry {
            case let .stored(entryPath, contents):
                path = entryPath
                payload = contents
                expanded = contents
                method = 0
            case let .deflated(entryPath, contents):
                path = entryPath
                payload = try Self.deflate(contents)
                expanded = contents
                method = 8
            case let .symlink(entryPath, target):
                path = entryPath
                payload = Data(target.utf8)
                expanded = payload
                method = 0
                mode = 0o120_777
            }
            if let overrideMethod { method = overrideMethod }

            let name = Data(path.utf8)
            let crc = corruptChecksum ? UInt32(0xDEAD_BEEF) : Self.crc32(expanded)
            let flags: UInt16 = markEncrypted ? 0x0801 : 0x0800
            let uncompressed = declaredUncompressedSize ?? UInt32(expanded.count)
            let offset = UInt32(local.count)

            local.appendUInt32(0x0403_4B50)
            local.appendUInt16(20)
            local.appendUInt16(flags)
            local.appendUInt16(method)
            local.appendUInt32(0)                       // time and date
            local.appendUInt32(crc)
            local.appendUInt32(UInt32(payload.count))
            local.appendUInt32(uncompressed)
            local.appendUInt16(UInt16(name.count))
            local.appendUInt16(0)
            local.append(name)
            local.append(payload)

            central.appendUInt32(0x0201_4B50)
            central.appendUInt16(0x0314)                // made by Unix, version 2.0
            central.appendUInt16(20)
            central.appendUInt16(flags)
            central.appendUInt16(method)
            central.appendUInt32(0)
            central.appendUInt32(crc)
            central.appendUInt32(UInt32(payload.count))
            central.appendUInt32(uncompressed)
            central.appendUInt16(UInt16(name.count))
            central.appendUInt16(0)                     // extra
            central.appendUInt16(0)                     // comment
            central.appendUInt16(0)                     // disk
            central.appendUInt16(0)                     // internal attributes
            central.appendUInt32(mode << 16)
            central.appendUInt32(offset)
            central.append(name)

            count += 1
        }

        var archive = local
        let centralOffset = UInt32(archive.count)
        archive.append(central)
        archive.appendUInt32(0x0605_4B50)
        archive.appendUInt16(0)
        archive.appendUInt16(0)
        archive.appendUInt16(count)
        archive.appendUInt16(count)
        archive.appendUInt32(UInt32(central.count))
        archive.appendUInt32(centralOffset)
        archive.appendUInt16(0)
        return archive
    }

    private static func deflate(_ data: Data) throws -> Data {
        let capacity = data.count + 4_096
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { destination -> Int in
            data.withUnsafeBytes { source in
                compression_encode_buffer(
                    destination.bindMemory(to: UInt8.self).baseAddress!,
                    capacity,
                    source.bindMemory(to: UInt8.self).baseAddress!,
                    data.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard written > 0 else {
            throw ROMArchiveError.malformed("test fixture could not be compressed")
        }
        return output.prefix(written)
    }

    static func crc32(_ data: Data) -> UInt32 {
        var table = [UInt32](repeating: 0, count: 256)
        for index in 0..<256 {
            var value = UInt32(index)
            for _ in 0..<8 {
                value = (value & 1) != 0 ? (0xEDB8_8320 ^ (value >> 1)) : (value >> 1)
            }
            table[index] = value
        }
        var state: UInt32 = 0xFFFF_FFFF
        for byte in data {
            state = table[Int((state ^ UInt32(byte)) & 0xFF)] ^ (state >> 8)
        }
        return state ^ 0xFFFF_FFFF
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        append(contentsOf: [UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)])
    }

    mutating func appendUInt32(_ value: UInt32) {
        append(contentsOf: [
            UInt8(truncatingIfNeeded: value),
            UInt8(truncatingIfNeeded: value >> 8),
            UInt8(truncatingIfNeeded: value >> 16),
            UInt8(truncatingIfNeeded: value >> 24)
        ])
    }
}
