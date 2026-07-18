import Foundation

/// Codec for RetroArch's `RASTATE` save-state container.
///
/// RetroArch — and EmulatorJS, which RomM's web player runs — do not store the
/// raw libretro `retro_serialize` blob directly. They wrap it in a container:
///
/// ```
/// "RASTATE" + version(1)                  // 8-byte header
/// "MEM " + int32LE size + <serialize>     // the raw core snapshot
/// (padding to the next 8-byte boundary)
/// "END " + int32LE 0                       // terminator
/// ```
///
/// Our libretro host serializes/unserializes the raw blob, so to interoperate
/// with states made in (or loaded by) the web player we unwrap the `MEM ` block
/// on load and wrap our snapshots on save. Everything is little-endian; blocks
/// are aligned so each block header starts on an 8-byte boundary.
public enum RetroArchState {
    private static let magic: [UInt8] = Array("RASTATE".utf8) // 7 bytes + 1 version byte
    private static let headerLength = 8
    private static let memTag: [UInt8] = Array("MEM ".utf8)
    private static let endTag: [UInt8] = Array("END ".utf8)

    /// Whether `data` looks like a RASTATE container.
    public static func isContainer(_ data: Data) -> Bool {
        let bytes = [UInt8](data)
        return bytes.count > headerLength && Array(bytes.prefix(magic.count)) == magic
    }

    /// Extracts the raw serialize payload (the `MEM ` block) from a RASTATE
    /// container. Returns nil when `data` is not a container, so callers can pass
    /// a raw state through unchanged.
    public static func serializedState(fromContainer data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > headerLength, Array(bytes.prefix(magic.count)) == magic else { return nil }
        var offset = headerLength
        while offset + 8 <= bytes.count {
            let tag = Array(bytes[offset ..< offset + 4])
            let size = Int(readInt32LE(bytes, at: offset + 4))
            guard size >= 0, offset + 8 + size <= bytes.count else { return nil }
            if tag == memTag {
                return Data(bytes[(offset + 8) ..< (offset + 8 + size)])
            }
            if tag == endTag { return nil }
            offset = align8(offset + 8 + size)
        }
        return nil
    }

    /// Wraps a raw serialize blob in a minimal RASTATE container so RomM's web
    /// player can load states produced on this device.
    public static func container(wrappingSerializedState memory: Data) -> Data {
        var out = [UInt8]()
        out.append(contentsOf: magic)
        out.append(0x01) // version
        appendBlock(&out, tag: memTag, payload: [UInt8](memory))
        appendBlock(&out, tag: endTag, payload: [])
        return Data(out)
    }

    /// Returns the raw serialize bytes to hand `retro_unserialize`, unwrapping a
    /// RASTATE container if present and otherwise passing the data through.
    public static func rawSerializedState(from data: Data) -> Data {
        serializedState(fromContainer: data) ?? data
    }

    private static func appendBlock(_ out: inout [UInt8], tag: [UInt8], payload: [UInt8]) {
        out.append(contentsOf: tag)
        appendInt32LE(&out, Int32(payload.count))
        out.append(contentsOf: payload)
        // Pad so the next block header starts on an 8-byte boundary.
        while out.count % 8 != 0 { out.append(0) }
    }

    private static func readInt32LE(_ bytes: [UInt8], at index: Int) -> Int32 {
        Int32(bytes[index])
            | (Int32(bytes[index + 1]) << 8)
            | (Int32(bytes[index + 2]) << 16)
            | (Int32(bytes[index + 3]) << 24)
    }

    private static func appendInt32LE(_ out: inout [UInt8], _ value: Int32) {
        out.append(UInt8(truncatingIfNeeded: value))
        out.append(UInt8(truncatingIfNeeded: value >> 8))
        out.append(UInt8(truncatingIfNeeded: value >> 16))
        out.append(UInt8(truncatingIfNeeded: value >> 24))
    }

    private static func align8(_ value: Int) -> Int { (value + 7) & ~7 }
}
