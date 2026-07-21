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

@Test func controllerButtonMapDefaultsMatchFaceButtons() {
    let map = ControllerButtonMap.default

    #expect(map.binding(for: .primary) == .buttonA)
    #expect(map.binding(for: .secondary) == .buttonB)
    #expect(map.binding(for: .tertiary) == .buttonY)
    #expect(map.binding(for: .quaternary) == .buttonX)
    #expect(map.binding(for: .leftShoulder) == .leftShoulder)
    #expect(map.binding(for: .rightShoulder) == .rightShoulder)
}

@Test func controllerButtonMapRoutesRemappedControlToEmulatorButton() {
    var map = ControllerButtonMap.default
    map.setBinding(.buttonX, for: .primary)
    map.setBinding(.buttonA, for: .quaternary)
    map.setBinding(.leftTrigger, for: .leftShoulder)

    // Player is pressing only the physical X and left trigger controls.
    let held: Set<ControllerBinding> = [.buttonX, .leftTrigger]
    var input = GameInput()
    map.apply(to: &input) { held.contains($0) }

    #expect(input.primary)          // X now drives the emulator A button
    #expect(input.leftShoulder)     // left trigger now drives L
    #expect(!input.quaternary)      // emulator X is now on physical A, which is idle
    #expect(!input.secondary)       // emulator B still on physical B, which is idle
}

@Test func controllerShortcutRejectsTheSameButtonTwice() {
    var detector = ControllerShortcutDetector()
    let shortcuts: [ControllerShortcutAction: ControllerShortcut] = [
        .exitGame: ControllerShortcut(first: .menu, second: .menu)
    ]

    #expect(detector.update(pressedBindings: [.menu], shortcuts: shortcuts).isEmpty)
}
