import CoreGraphics
@testable import EmulatorKit
import Foundation
import LibretroHostC
import Testing

/// Guards the libretro video pipeline against pixel-format regressions like
/// the one that shipped in TestFlight build 11: the bsnes core relies on the
/// libretro *default* 0RGB1555 format (it never calls SET_PIXEL_FORMAT), and
/// the host originally misread that as 4-byte XRGB8888, garbling every SNES
/// frame. These tests pin the conversion math for all three formats the host
/// accepts and then render a frame end to end so a color or byte-order slip
/// shows up as a concrete pixel mismatch — the code equivalent of a screenshot
/// diff, without needing a ROM or a real core.

private let format0RGB1555 = UInt32(CHANNEL3_PIXEL_FORMAT_0RGB1555.rawValue)
private let formatXRGB8888 = UInt32(CHANNEL3_PIXEL_FORMAT_XRGB8888.rawValue)
private let formatRGB565 = UInt32(CHANNEL3_PIXEL_FORMAT_RGB565.rawValue)

/// Canonical host output layout: 0x00RRGGBB, alpha unused.
private enum Canonical {
    static let red: UInt32 = 0x00FF_0000
    static let green: UInt32 = 0x0000_FF00
    static let blue: UInt32 = 0x0000_00FF
    static let white: UInt32 = 0x00FF_FFFF
    static let black: UInt32 = 0x0000_0000
}

/// Runs the real C converter over a 16-bit source frame (tightly packed).
private func convert16(_ pixels: [UInt16], width: Int, height: Int, format: UInt32) -> [UInt32] {
    var output = [UInt32](repeating: 0, count: width * height)
    pixels.withUnsafeBytes { source in
        output.withUnsafeMutableBufferPointer { destination in
            channel3_libretro_convert_frame(
                format, source.baseAddress, width * MemoryLayout<UInt16>.size,
                UInt32(width), UInt32(height), destination.baseAddress
            )
        }
    }
    return output
}

/// Runs the real C converter over a 32-bit source frame (tightly packed).
private func convert32(_ pixels: [UInt32], width: Int, height: Int, format: UInt32) -> [UInt32] {
    var output = [UInt32](repeating: 0, count: width * height)
    pixels.withUnsafeBytes { source in
        output.withUnsafeMutableBufferPointer { destination in
            channel3_libretro_convert_frame(
                format, source.baseAddress, width * MemoryLayout<UInt32>.size,
                UInt32(width), UInt32(height), destination.baseAddress
            )
        }
    }
    return output
}

@Test func default0RGB1555FrameConvertsToCanonicalColors() {
    // 0RGB1555: 0 RRRRR GGGGG BBBBB. This is the format bsnes emits.
    let red: UInt16 = 0x7C00
    let green: UInt16 = 0x03E0
    let blue: UInt16 = 0x001F
    let white: UInt16 = 0x7FFF
    let output = convert16([red, green, blue, white], width: 4, height: 1, format: format0RGB1555)
    #expect(output == [Canonical.red, Canonical.green, Canonical.blue, Canonical.white])
}

@Test func rgb565FrameConvertsToCanonicalColors() {
    // RGB565: RRRRR GGGGGG BBBBB (Gearsystem emits this).
    let red: UInt16 = 0xF800
    let green: UInt16 = 0x07E0
    let blue: UInt16 = 0x001F
    let white: UInt16 = 0xFFFF
    let output = convert16([red, green, blue, white], width: 4, height: 1, format: formatRGB565)
    #expect(output == [Canonical.red, Canonical.green, Canonical.blue, Canonical.white])
}

@Test func xrgb8888FramePassesThroughUnchanged() {
    // XRGB8888: already the host's canonical layout (BlastEm emits this).
    let input = [Canonical.red, Canonical.green, Canonical.blue, Canonical.white]
    let output = convert32(input, width: 4, height: 1, format: formatXRGB8888)
    #expect(output == input)
}

@Test func converterHonorsSourceStridePadding() {
    // A 2px-wide frame with an extra padding pixel per row must not leak the
    // pad into the output — this catches pitch-handling regressions.
    let pad: UInt16 = 0x0000
    let padded: [UInt16] = [
        0x7C00, 0x03E0, pad, // row 0: red, green, (pad)
        0x001F, 0x7FFF, pad  // row 1: blue, white, (pad)
    ]
    var output = [UInt32](repeating: 0xDEAD_BEEF, count: 4)
    padded.withUnsafeBytes { source in
        output.withUnsafeMutableBufferPointer { destination in
            channel3_libretro_convert_frame(
                format0RGB1555, source.baseAddress, 3 * MemoryLayout<UInt16>.size,
                2, 2, destination.baseAddress
            )
        }
    }
    #expect(output == [Canonical.red, Canonical.green, Canonical.blue, Canonical.white])
}

/// End-to-end "screenshot" check: convert a known frame, build the on-screen
/// CGImage exactly as playback does, rasterize it, and read the pixels back.
/// This covers the whole chain — converter, byte order, alpha, orientation —
/// so a regression anywhere in it surfaces as a wrong corner color.
@Test func renderedFrameMatchesExpectedCornerColors() throws {
    let width = 2
    let height = 2
    // 0RGB1555 quadrants: top-left red, top-right green, bottom-left blue,
    // bottom-right white.
    let source: [UInt16] = [0x7C00, 0x03E0, 0x001F, 0x7FFF]
    let converted = convert16(source, width: width, height: height, format: format0RGB1555)

    let data = converted.withUnsafeBytes { Data($0) }
    let image = try #require(
        LibretroSession.makeFrameImage(pixels: data, width: width, height: height, pitch: width * 4)
    )

    let readback = try #require(rasterizeARGB(image))
    // Row-major, top row first (CGImage origin is top-left for this layout).
    #expect(readback == [Canonical.red, Canonical.green, Canonical.blue, Canonical.white])
}

/// Draws `image` into a fresh premultiplied-first bitmap context and returns
/// its pixels as 0x00RRGGBB, so tests can assert exact colors independent of
/// how the source frame was provided.
private func rasterizeARGB(_ image: CGImage) -> [UInt32]? {
    let width = image.width
    let height = image.height
    var buffer = [UInt32](repeating: 0, count: width * height)
    let bitmapInfo = CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    guard let context = buffer.withUnsafeMutableBytes({ raw in
        CGContext(
            data: raw.baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo
        )
    }) else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return buffer.map { $0 & 0x00FF_FFFF }
}
