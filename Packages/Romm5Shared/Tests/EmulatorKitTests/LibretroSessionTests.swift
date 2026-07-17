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

@Test func controllerShortcutFiresOnceUntilChordIsReleased() {
    var detector = ControllerShortcutDetector()
    let shortcut = ControllerShortcut(first: .leftShoulder, second: .rightShoulder)
    let shortcuts: [ControllerShortcutAction: ControllerShortcut] = [.saveState: shortcut]

    #expect(detector.update(pressedBindings: [.leftShoulder], shortcuts: shortcuts).isEmpty)
    #expect(detector.update(pressedBindings: [.leftShoulder, .rightShoulder], shortcuts: shortcuts) == [.saveState])
    #expect(detector.update(pressedBindings: [.leftShoulder, .rightShoulder], shortcuts: shortcuts).isEmpty)
    #expect(detector.update(pressedBindings: [], shortcuts: shortcuts).isEmpty)
    #expect(detector.update(pressedBindings: [.leftShoulder, .rightShoulder], shortcuts: shortcuts) == [.saveState])
}

@Test func controllerShortcutRejectsTheSameButtonTwice() {
    var detector = ControllerShortcutDetector()
    let shortcuts: [ControllerShortcutAction: ControllerShortcut] = [
        .exitGame: ControllerShortcut(first: .menu, second: .menu)
    ]

    #expect(detector.update(pressedBindings: [.menu], shortcuts: shortcuts).isEmpty)
}
