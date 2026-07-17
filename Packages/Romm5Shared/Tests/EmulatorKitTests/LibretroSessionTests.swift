@testable import EmulatorKit
import Foundation
import Testing

@MainActor
@Test func libretroSessionRequiresAnAppBundledCore() {
    #expect(throws: LibretroSessionError.missingBundledCore(.gambatte)) {
        _ = try LibretroSession(
            core: .gambatte,
            romURL: URL(filePath: "/tmp/test.gb"),
            systemDirectoryURL: URL(filePath: "/tmp"),
            bundle: Bundle(for: BundleMarker.self)
        )
    }
}

private final class BundleMarker {}

@Test func framePressLatchPreservesATapUntilTheNextFrame() {
    var latch = FramePressLatch()

    latch.update(isPressed: true)
    latch.update(isPressed: false)

    let firstFrame = latch.consume()
    let secondFrame = latch.consume()
    #expect(firstFrame)
    #expect(!secondFrame)
}

@Test func framePressLatchReportsAHeldButtonOnEveryFrame() {
    var latch = FramePressLatch()

    latch.update(isPressed: true)
    let firstHeldFrame = latch.consume()
    let secondHeldFrame = latch.consume()
    #expect(firstHeldFrame)
    #expect(secondHeldFrame)

    latch.update(isPressed: false)
    let releasedFrame = latch.consume()
    #expect(!releasedFrame)
}
