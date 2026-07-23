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

@Test func coresThatLoadArchivesThemselvesAreDistinguishedFromCoresThatNeedAnExpandedROM() {
    // MAME-family romsets are defined by their zip and DOSBox Pure mounts one
    // as a drive, so those archives must reach the core untouched.
    #expect(BundledLibretroCore.mame2003Plus.acceptsArchivedContent)
    #expect(BundledLibretroCore.mame2003.acceptsArchivedContent)
    #expect(BundledLibretroCore.fbneo.acceptsArchivedContent)
    #expect(BundledLibretroCore.dosboxPure.acceptsArchivedContent)

    #expect(!BundledLibretroCore.gambatte.acceptsArchivedContent)
    #expect(!BundledLibretroCore.mgba.acceptsArchivedContent)
    #expect(!BundledLibretroCore.bsnes.acceptsArchivedContent)
    #expect(!BundledLibretroCore.puae.acceptsArchivedContent)
}

@Test func everyBundledCoreDeclaresLowercasedContentExtensions() {
    for core in BundledLibretroCore.allCases {
        let extensions = core.contentExtensions
        #expect(!extensions.isEmpty, "\(core.displayName) declares no content extensions")
        #expect(extensions.allSatisfy { $0 == $0.lowercased() && !$0.hasPrefix(".") })
        #expect(Set(extensions).count == extensions.count, "\(core.displayName) repeats an extension")
    }
}
