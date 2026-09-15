import Compression
import Foundation

public enum ROMArchiveError: LocalizedError, Equatable {
    case notAnArchive
    case unsupportedFormat(String)
    case malformed(String)
    case encrypted
    case limitExceeded(String)
    case noPlayableFile

    public var errorDescription: String? {
        switch self {
        case .notAnArchive:
            "This file is not a ZIP archive."
        case let .unsupportedFormat(name):
            "\(name) archives are not supported. Store this ROM uncompressed or as a ZIP in RomM."
        case .malformed:
            "This ROM archive is damaged and could not be opened."
        case .encrypted:
            "This ROM archive is password-protected."
        case let .limitExceeded(detail):
            "This ROM archive is too large to expand on this device (\(detail))."
        case .noPlayableFile:
            "This ROM archive does not contain a playable file."
        }
    }
}

/// A read-only ZIP reader for ROM archives, used to turn a downloaded archive
/// into the playable file a libretro core expects. Only the central directory
/// is held in memory; entry contents stream through a fixed buffer to disk, so
/// memory overhead stays independent of ROM size.
///
/// Cores that consume ZIP containers themselves (the MAME family, DOSBox Pure)
/// must never be routed through here — see `BundledLibretroCore`.
public struct ROMArchive {
    public struct Limits: Sendable {
        /// Central-directory entries considered before the archive is rejected.
        public var maximumEntryCount: Int
        /// Expanded bytes allowed for any single entry.
        public var maximumEntryBytes: UInt64
        /// Expanded bytes allowed across every entry written for one launch.
        public var maximumTotalBytes: UInt64

        public init(
            maximumEntryCount: Int = 4_096,
            maximumEntryBytes: UInt64 = 2 << 30,
            maximumTotalBytes: UInt64 = 4 << 30
        ) {
            self.maximumEntryCount = maximumEntryCount
            self.maximumEntryBytes = maximumEntryBytes
            self.maximumTotalBytes = maximumTotalBytes
        }

        public static let `default` = Limits()
    }

    public struct Entry: Sendable, Equatable {
        /// The name exactly as stored in the archive.
        public let storedPath: String
        /// The stored name reduced to a safe relative path: no absolute roots,
        /// no `..` components, no drive letters.
        public let relativePath: String
        public let compressedSize: UInt64
        public let uncompressedSize: UInt64
        public let isDirectory: Bool
        public let isEncrypted: Bool
        /// True for entries whose Unix mode marks them a symlink. Writing one
        /// would produce a file whose contents are a path, so they are skipped.
        public let isSymbolicLink: Bool

        let crc32: UInt32
        let method: UInt16
        let localHeaderOffset: UInt64

        public var fileExtension: String {
            (relativePath as NSString).pathExtension.lowercased()
        }
    }

    public let entries: [Entry]
    private let fileURL: URL
    private let limits: Limits

    /// File extensions that never name playable content, so they are ignored
    /// when picking an entry out of a multi-file archive. Also used by the ROM
    /// detail screen to keep manuals and cover scans out of the file picker, so
    /// both selection paths agree on what counts as content.
    public static let ignoredExtensions: Set<String> = [
        "txt", "nfo", "diz", "md", "html", "htm", "url", "log",
        "jpg", "jpeg", "png", "gif", "bmp", "pdf",
        "sfv", "md5", "sha1", "xml", "dat", "ds_store"
    ]

    /// Descriptor formats that name their own companion files. When one of
    /// these is selected the whole archive is expanded so the referenced
    /// tracks land beside it.
    public static let descriptorExtensions: Set<String> = [
        "cue", "m3u", "m3u8", "gdi", "ccd", "toc", "pbp"
    ]

    // MARK: - Format probing

    /// Identifies a downloaded file by magic bytes. RomM stores whatever the
    /// user uploaded, so a "ROM" may really be an archive.
    public enum Format: Equatable, Sendable {
        case zip
        case sevenZip
        case rar
        case other
    }

    public static func format(of url: URL) -> Format {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return .other }
        defer { try? handle.close() }
        guard let magic = try? handle.read(upToCount: 8), magic.count >= 4 else { return .other }
        let bytes = [UInt8](magic)
        if bytes[0] == 0x50, bytes[1] == 0x4B,
           (bytes[2] == 0x03 && bytes[3] == 0x04) || (bytes[2] == 0x05 && bytes[3] == 0x06) {
            return .zip
        }
        if bytes.count >= 6, Array(bytes[0..<6]) == [0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C] {
            return .sevenZip
        }
        if bytes.count >= 6, Array(bytes[0..<4]) == [0x52, 0x61, 0x72, 0x21] {
            return .rar
        }
        return .other
    }

    // MARK: - Central directory

    public init(fileURL: URL, limits: Limits = .default) throws {
        self.fileURL = fileURL
        self.limits = limits

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        let fileSize = try handle.seekToEnd()
        guard fileSize >= 22 else { throw ROMArchiveError.notAnArchive }

        let directory = try Self.readCentralDirectory(handle: handle, fileSize: fileSize)
        var parsed: [Entry] = []
        var reader = ByteReader(bytes: directory.bytes)
        for _ in 0..<directory.entryCount {
            guard let entry = try Self.readCentralDirectoryEntry(&reader) else { break }
            parsed.append(entry)
            if parsed.count > limits.maximumEntryCount {
                throw ROMArchiveError.limitExceeded("\(limits.maximumEntryCount) files maximum")
            }
        }
        entries = parsed
    }

    private static func readCentralDirectory(
        handle: FileHandle,
        fileSize: UInt64
    ) throws -> (bytes: [UInt8], entryCount: Int) {
        // The end-of-central-directory record sits within the last 22 bytes
        // plus a comment of at most 65,535 bytes.
        let searchLength = UInt64(min(fileSize, 22 + 65_535))
        try handle.seek(toOffset: fileSize - searchLength)
        guard let tail = try handle.read(upToCount: Int(searchLength)) else {
            throw ROMArchiveError.malformed("unreadable end of archive")
        }
        let tailBytes = [UInt8](tail)
        guard tailBytes.count >= 22 else { throw ROMArchiveError.notAnArchive }

        var eocd: Int?
        var index = tailBytes.count - 22
        while index >= 0 {
            if tailBytes[index] == 0x50, tailBytes[index + 1] == 0x4B,
               tailBytes[index + 2] == 0x05, tailBytes[index + 3] == 0x06 {
                eocd = index
                break
            }
            index -= 1
        }
        guard let eocd else { throw ROMArchiveError.notAnArchive }

        var reader = ByteReader(bytes: tailBytes, offset: eocd + 4)
        _ = try reader.readUInt16()                              // this disk
        _ = try reader.readUInt16()                              // disk with central directory
        _ = try reader.readUInt16()                              // entries on this disk
        let totalEntries = try reader.readUInt16()
        let directorySize = try reader.readUInt32()
        let directoryOffset = try reader.readUInt32()

        // ZIP64 replaces these fields with sentinels. Rather than half-read a
        // 64-bit archive, refuse it: no console ROM needs one, and the app
        // loads content into memory anyway.
        guard totalEntries != 0xFFFF, directorySize != 0xFFFF_FFFF, directoryOffset != 0xFFFF_FFFF else {
            throw ROMArchiveError.unsupportedFormat("ZIP64")
        }
        guard UInt64(directoryOffset) + UInt64(directorySize) <= fileSize else {
            throw ROMArchiveError.malformed("central directory outside the archive")
        }
        guard directorySize <= 16 << 20 else {
            throw ROMArchiveError.limitExceeded("oversized file index")
        }

        try handle.seek(toOffset: UInt64(directoryOffset))
        guard let directory = try handle.read(upToCount: Int(directorySize)),
              directory.count == Int(directorySize) else {
            throw ROMArchiveError.malformed("truncated central directory")
        }
        return ([UInt8](directory), Int(totalEntries))
    }

    private static func readCentralDirectoryEntry(_ reader: inout ByteReader) throws -> Entry? {
        guard reader.remaining >= 46 else { return nil }
        let signature = try reader.readUInt32()
        guard signature == 0x0201_4B50 else { return nil }

        _ = try reader.readUInt16()                              // version made by
        let versionMadeByHost = reader.bytes[reader.offset - 1]
        _ = try reader.readUInt16()                              // version needed
        let flags = try reader.readUInt16()
        let method = try reader.readUInt16()
        _ = try reader.readUInt32()                              // modification time and date
        let crc = try reader.readUInt32()
        let compressedSize = try reader.readUInt32()
        let uncompressedSize = try reader.readUInt32()
        let nameLength = Int(try reader.readUInt16())
        let extraLength = Int(try reader.readUInt16())
        let commentLength = Int(try reader.readUInt16())
        _ = try reader.readUInt16()                              // disk number start
        _ = try reader.readUInt16()                              // internal attributes
        let externalAttributes = try reader.readUInt32()
        let localHeaderOffset = try reader.readUInt32()
        let nameBytes = try reader.readBytes(nameLength)
        _ = try reader.readBytes(extraLength)
        _ = try reader.readBytes(commentLength)

        guard compressedSize != 0xFFFF_FFFF, uncompressedSize != 0xFFFF_FFFF,
              localHeaderOffset != 0xFFFF_FFFF else {
            throw ROMArchiveError.unsupportedFormat("ZIP64")
        }

        // Bit 11 marks a UTF-8 name; otherwise the spec says code page 437.
        // Latin-1 is a close, lossless-to-round-trip stand-in for the ASCII
        // names real ROM archives use.
        let storedPath = (flags & 0x0800) != 0
            ? String(decoding: nameBytes, as: UTF8.self)
            : String(bytes: nameBytes, encoding: .isoLatin1) ?? String(decoding: nameBytes, as: UTF8.self)

        // Only Unix-created archives carry a mode in the high 16 bits.
        let isUnixHost = versionMadeByHost == 3
        let mode = UInt16(truncatingIfNeeded: externalAttributes >> 16)
        let isSymbolicLink = isUnixHost && (mode & 0xF000) == 0xA000

        return Entry(
            storedPath: storedPath,
            relativePath: sanitize(storedPath),
            compressedSize: UInt64(compressedSize),
            uncompressedSize: UInt64(uncompressedSize),
            isDirectory: storedPath.hasSuffix("/") || storedPath.hasSuffix("\\"),
            isEncrypted: (flags & 0x0001) != 0,
            isSymbolicLink: isSymbolicLink,
            crc32: crc,
            method: method,
            localHeaderOffset: UInt64(localHeaderOffset)
        )
    }

    /// Reduces a stored name to a relative path that can only ever land inside
    /// the destination directory. Traversal, absolute roots, and Windows drive
    /// prefixes are dropped rather than trusted.
    static func sanitize(_ storedPath: String) -> String {
        var path = storedPath.replacingOccurrences(of: "\\", with: "/")
        if let colon = path.firstIndex(of: ":"), path.distance(from: path.startIndex, to: colon) == 1 {
            path = String(path[path.index(after: colon)...])
        }
        let components = path.split(separator: "/").filter { $0 != "." && $0 != ".." && !$0.isEmpty }
        return components.joined(separator: "/")
    }

    // MARK: - Selection

    /// Picks the entry a core should be handed. `preferredExtensions` comes
    /// from the selected core's accepted content types; it is a preference, not
    /// a filter, so an unusual extension still launches instead of failing.
    public func playableEntry(preferredExtensions: [String] = []) throws -> Entry {
        let preferred = Set(preferredExtensions.map { $0.lowercased() })
        let candidates = entries.filter { entry in
            guard !entry.isDirectory, !entry.isSymbolicLink, !entry.relativePath.isEmpty else { return false }
            guard entry.uncompressedSize > 0 else { return false }
            let components = entry.relativePath.split(separator: "/")
            guard !components.contains("__MACOSX") else { return false }
            guard let name = components.last, !name.hasPrefix("._"), !name.hasPrefix(".") else { return false }
            return !Self.ignoredExtensions.contains(entry.fileExtension)
        }
        guard !candidates.isEmpty else { throw ROMArchiveError.noPlayableFile }

        let ranked = candidates.sorted { lhs, rhs in
            let lhsRank = Self.rank(lhs, preferred: preferred)
            let rhsRank = Self.rank(rhs, preferred: preferred)
            if lhsRank != rhsRank { return lhsRank < rhsRank }
            if lhs.uncompressedSize != rhs.uncompressedSize { return lhs.uncompressedSize > rhs.uncompressedSize }
            return lhs.relativePath < rhs.relativePath
        }
        let chosen = ranked[0]
        guard !chosen.isEncrypted else { throw ROMArchiveError.encrypted }
        return chosen
    }

    /// Lower sorts first: a descriptor the core needs, then a core-declared
    /// extension, then anything else (largest wins among equals).
    private static func rank(_ entry: Entry, preferred: Set<String>) -> Int {
        let ext = entry.fileExtension
        if preferred.contains(ext), descriptorExtensions.contains(ext) { return 0 }
        if preferred.contains(ext) { return 1 }
        if descriptorExtensions.contains(ext) { return 2 }
        return 3
    }

    // MARK: - Extraction

    /// Expands the playable entry into `directory` and returns its location.
    /// Descriptor formats (`.cue`, `.m3u`, …) reference sibling tracks by name,
    /// so those archives are expanded whole; everything else writes one file.
    @discardableResult
    public func extractPlayableFile(
        preferredExtensions: [String] = [],
        into directory: URL
    ) throws -> URL {
        let entry = try playableEntry(preferredExtensions: preferredExtensions)
        let needsCompanions = Self.descriptorExtensions.contains(entry.fileExtension)
        let wanted = needsCompanions
            ? entries.filter { !$0.isDirectory && !$0.isSymbolicLink && !$0.isEncrypted && !$0.relativePath.isEmpty }
            : [entry]

        let total = wanted.reduce(UInt64(0)) { $0 + $1.uncompressedSize }
        guard total <= limits.maximumTotalBytes else {
            throw ROMArchiveError.limitExceeded("\(total / (1 << 20)) MB expanded")
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var playableURL: URL?
        for candidate in wanted {
            let destination = try extract(candidate, into: directory)
            if candidate == entry { playableURL = destination }
        }
        guard let playableURL else { throw ROMArchiveError.noPlayableFile }
        return playableURL
    }

    /// Writes one entry beneath `directory`, verifying its CRC before the file
    /// is published under its final name.
    @discardableResult
    public func extract(_ entry: Entry, into directory: URL) throws -> URL {
        guard !entry.isEncrypted else { throw ROMArchiveError.encrypted }
        guard entry.uncompressedSize <= limits.maximumEntryBytes else {
            throw ROMArchiveError.limitExceeded("\(entry.uncompressedSize / (1 << 20)) MB file")
        }

        let destination = directory.appending(path: entry.relativePath, directoryHint: .notDirectory)
        let resolvedRoot = directory.standardizedFileURL.path
        guard destination.standardizedFileURL.path.hasPrefix(resolvedRoot + "/") else {
            throw ROMArchiveError.malformed("entry escapes the destination directory")
        }
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        let dataOffset = try Self.contentOffset(of: entry, handle: handle)
        try handle.seek(toOffset: dataOffset)

        let partial = destination.appendingPathExtension("partial")
        try? FileManager.default.removeItem(at: partial)
        guard FileManager.default.createFile(atPath: partial.path, contents: nil) else {
            throw ROMArchiveError.malformed("could not stage \(entry.relativePath)")
        }
        let output = try FileHandle(forWritingTo: partial)

        do {
            let checksum: UInt32
            switch entry.method {
            case 0:
                checksum = try Self.copyStored(entry: entry, from: handle, to: output)
            case 8:
                checksum = try Self.inflate(entry: entry, from: handle, to: output)
            default:
                throw ROMArchiveError.unsupportedFormat("compression method \(entry.method)")
            }
            try output.close()
            guard checksum == entry.crc32 else {
                throw ROMArchiveError.malformed("checksum mismatch for \(entry.relativePath)")
            }
        } catch {
            try? output.close()
            try? FileManager.default.removeItem(at: partial)
            throw error
        }

        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: partial, to: destination)
        return destination
    }

    /// The local file header repeats the name and extra fields with their own
    /// lengths, so the content offset can only be resolved by reading it.
    private static func contentOffset(of entry: Entry, handle: FileHandle) throws -> UInt64 {
        try handle.seek(toOffset: entry.localHeaderOffset)
        guard let header = try handle.read(upToCount: 30), header.count == 30 else {
            throw ROMArchiveError.malformed("truncated local header")
        }
        var reader = ByteReader(bytes: [UInt8](header))
        let signature = try reader.readUInt32()
        guard signature == 0x0403_4B50 else {
            throw ROMArchiveError.malformed("bad local header for \(entry.relativePath)")
        }
        reader.offset = 26
        let nameLength = UInt64(try reader.readUInt16())
        let extraLength = UInt64(try reader.readUInt16())
        return entry.localHeaderOffset + 30 + nameLength + extraLength
    }

    private static func copyStored(entry: Entry, from input: FileHandle, to output: FileHandle) throws -> UInt32 {
        var remaining = entry.compressedSize
        var crc = CRC32()
        while remaining > 0 {
            let chunkSize = Int(min(remaining, 1 << 18))
            guard let chunk = try input.read(upToCount: chunkSize), chunk.count == chunkSize else {
                throw ROMArchiveError.malformed("truncated entry \(entry.relativePath)")
            }
            crc.update(chunk)
            try output.write(contentsOf: chunk)
            remaining -= UInt64(chunkSize)
        }
        return crc.value
    }

    private static func inflate(entry: Entry, from input: FileHandle, to output: FileHandle) throws -> UInt32 {
        let inputCapacity = 1 << 16
        let outputCapacity = 1 << 18
        let inputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: inputCapacity)
        let outputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: outputCapacity)
        defer {
            inputBuffer.deallocate()
            outputBuffer.deallocate()
        }

        let stream = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
        defer { stream.deallocate() }
        // ZIP stores raw DEFLATE, which is what COMPRESSION_ZLIB decodes.
        guard compression_stream_init(stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw ROMArchiveError.malformed("decompressor unavailable")
        }
        defer { compression_stream_destroy(stream) }

        stream.pointee.dst_ptr = outputBuffer
        stream.pointee.dst_size = outputCapacity
        stream.pointee.src_size = 0

        var remaining = entry.compressedSize
        var written: UInt64 = 0
        var crc = CRC32()
        var flags: Int32 = 0
        var idleRounds = 0

        while true {
            if stream.pointee.src_size == 0 {
                if remaining > 0 {
                    let chunkSize = Int(min(remaining, UInt64(inputCapacity)))
                    guard let chunk = try input.read(upToCount: chunkSize), chunk.count == chunkSize else {
                        throw ROMArchiveError.malformed("truncated entry \(entry.relativePath)")
                    }
                    chunk.copyBytes(to: inputBuffer, count: chunkSize)
                    stream.pointee.src_ptr = UnsafePointer(inputBuffer)
                    stream.pointee.src_size = chunkSize
                    remaining -= UInt64(chunkSize)
                }
                if remaining == 0 { flags = Int32(COMPRESSION_STREAM_FINALIZE.rawValue) }
            }

            let status = compression_stream_process(stream, flags)
            guard status == COMPRESSION_STATUS_OK || status == COMPRESSION_STATUS_END else {
                throw ROMArchiveError.malformed("corrupt compressed data in \(entry.relativePath)")
            }

            let produced = outputCapacity - stream.pointee.dst_size
            if produced > 0 {
                written += UInt64(produced)
                // The declared size is the contract; a stream that overruns it
                // is either corrupt or a decompression bomb.
                guard written <= entry.uncompressedSize else {
                    throw ROMArchiveError.malformed("entry \(entry.relativePath) exceeds its declared size")
                }
                try output.write(contentsOf: Data(bytesNoCopy: outputBuffer, count: produced, deallocator: .none))
                crc.update(UnsafeBufferPointer(start: outputBuffer, count: produced))
                stream.pointee.dst_ptr = outputBuffer
                stream.pointee.dst_size = outputCapacity
                idleRounds = 0
            } else {
                idleRounds += 1
                guard idleRounds < 4 else {
                    throw ROMArchiveError.malformed("stalled decompressing \(entry.relativePath)")
                }
            }

            if status == COMPRESSION_STATUS_END { break }
        }

        guard written == entry.uncompressedSize else {
            throw ROMArchiveError.malformed("truncated entry \(entry.relativePath)")
        }
        return crc.value
    }
}

// MARK: - Byte reading

private struct ByteReader {
    let bytes: [UInt8]
    var offset: Int

    init(bytes: [UInt8], offset: Int = 0) {
        self.bytes = bytes
        self.offset = offset
    }

    var remaining: Int { bytes.count - offset }

    mutating func readUInt16() throws -> UInt16 {
        guard remaining >= 2 else { throw ROMArchiveError.malformed("unexpected end of archive index") }
        defer { offset += 2 }
        return UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
    }

    mutating func readUInt32() throws -> UInt32 {
        guard remaining >= 4 else { throw ROMArchiveError.malformed("unexpected end of archive index") }
        defer { offset += 4 }
        return UInt32(bytes[offset])
            | UInt32(bytes[offset + 1]) << 8
            | UInt32(bytes[offset + 2]) << 16
            | UInt32(bytes[offset + 3]) << 24
    }

    mutating func readBytes(_ count: Int) throws -> [UInt8] {
        guard count >= 0, remaining >= count else {
            throw ROMArchiveError.malformed("unexpected end of archive index")
        }
        defer { offset += count }
        return Array(bytes[offset..<(offset + count)])
    }
}

/// The CRC-32 every ZIP entry carries. Verifying it turns a partial download or
/// a bit-rotted archive into a clear error instead of a core that rejects the
/// ROM for no visible reason.
private struct CRC32 {
    private static let table: [UInt32] = (0..<256).map { index -> UInt32 in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value & 1) != 0 ? (0xEDB8_8320 ^ (value >> 1)) : (value >> 1)
        }
        return value
    }

    private var state: UInt32 = 0xFFFF_FFFF

    var value: UInt32 { state ^ 0xFFFF_FFFF }

    mutating func update(_ data: Data) {
        data.withUnsafeBytes { raw in
            update(raw.bindMemory(to: UInt8.self))
        }
    }

    mutating func update(_ buffer: UnsafeBufferPointer<UInt8>) {
        var current = state
        for byte in buffer {
            current = Self.table[Int((current ^ UInt32(byte)) & 0xFF)] ^ (current >> 8)
        }
        state = current
    }
}
