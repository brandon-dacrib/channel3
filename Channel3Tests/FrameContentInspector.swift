import CoreGraphics
import Foundation

/// Decides whether an emulated frame carries an actual picture rather than one
/// flat colour.
///
/// This is the assertion the core suites were missing. A core with no BIOS, a
/// failed autostart, or a stalled CPU still calls `video_refresh` every frame,
/// so counting frames proves only that the core is spinning — not that anything
/// was drawn. Every "is this platform actually working?" claim rests on this
/// function, so it is a named type with its own tests rather than a private
/// helper buried in one suite.
enum FrameContentInspector {
    /// Sampling density per axis. The question is "is there any variation at
    /// all", so a sparse grid answers it as well as a full scan while keeping
    /// a 24-core run quick.
    static let samplesPerAxis = 16

    /// A one-line description of what a frame actually contains, for failure
    /// messages. "every sample #000000" and "every sample #6C5EB5" are very
    /// different diagnoses — the first means nothing rendered, the second means
    /// the machine powered on and drew its background but no content.
    static func describe(_ image: CGImage) -> String {
        let size = "\(image.width)x\(image.height)"
        guard let colour = uniformColour(image) else {
            return "\(size), varied content"
        }
        return String(format: "%@, every sample #%02X%02X%02X", size, colour.0, colour.1, colour.2)
    }

    /// The single colour every sampled pixel shares, or nil when they differ.
    static func uniformColour(_ image: CGImage) -> (UInt8, UInt8, UInt8)? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var reference: (UInt8, UInt8, UInt8)?
        for row in 0..<samplesPerAxis {
            for column in 0..<samplesPerAxis {
                let x = column * width / samplesPerAxis
                let y = row * height / samplesPerAxis
                let offset = (y * width + x) * 4
                let sample = (pixels[offset], pixels[offset + 1], pixels[offset + 2])
                guard let first = reference else {
                    reference = sample
                    continue
                }
                if sample != first { return nil }
            }
        }
        return reference
    }

    /// True when at least two sampled pixels differ.
    ///
    /// Deliberately the weakest useful assertion: it treats *any* variation as
    /// a picture. A real emulator frame — even a mostly-black title screen —
    /// varies somewhere, while a core that never draws produces one flat
    /// colour. Anything stricter would start failing legitimately dark frames.
    static func hasVisibleContent(_ image: CGImage) -> Bool {
        uniformColour(image) == nil && image.width > 0 && image.height > 0
    }
}
