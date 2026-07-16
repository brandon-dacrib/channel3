import CoreGraphics
import Foundation
import TestCoreC

public struct GameInput: Sendable {
    public var up = false
    public var down = false
    public var left = false
    public var right = false
    public var primary = false
    public var secondary = false
    public var tertiary = false
    public var quaternary = false
    public var leftShoulder = false
    public var rightShoulder = false
    public var start = false
    public var select = false

    public init() {}
}

@MainActor
public final class TestCoreSession: ObservableObject {
    public static let shared = TestCoreSession()

    @Published public private(set) var frame: CGImage
    @Published public private(set) var framesRendered: UInt64 = 0

    private init() {
        frame = Self.makeImage(data: Data(count: Self.byteCount))
    }

    public func reset() {
        test_core_reset()
        publishFrame()
    }

    public func step(_ input: GameInput = GameInput()) {
        test_core_step(TestCoreInput(
            up: input.up ? 1 : 0,
            down: input.down ? 1 : 0,
            left: input.left ? 1 : 0,
            right: input.right ? 1 : 0,
            primary: input.primary ? 1 : 0,
            secondary: input.secondary ? 1 : 0
        ))
        publishFrame()
    }

    public func checksum() -> UInt64 { test_core_checksum() }

    private static let width = Int(TestCoreWidth)
    private static let height = Int(TestCoreHeight)
    private static let byteCount = width * height * 4

    private static func makeImage(data: Data) -> CGImage {
        CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: CGDataProvider(data: data as CFData)!,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
    }

    private func publishFrame() {
        frame = Self.makeImage(data: Data(bytes: test_core_framebuffer(), count: Self.byteCount))
        framesRendered = test_core_frame_count()
    }
}
