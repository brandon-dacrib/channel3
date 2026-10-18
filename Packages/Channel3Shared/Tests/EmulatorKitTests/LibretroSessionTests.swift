import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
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

/// The fixture core declares a 4:3 display aspect for its 1×1 frame, so the
/// session must report the declared value and not the pixel aspect.
@MainActor
@Test func sessionReportsTheCoresDeclaredDisplayAspectRatio() throws {
    let marker = unsafeBitCast(
        channel3_test_core_marker as (@convention(c) () -> Void),
        to: UnsafeRawPointer.self
    )
    var info = Dl_info()
    try #require(dladdr(marker, &info) != 0)
    let coreURL = URL(filePath: String(cString: info.dli_fname))
    let romURL = FileManager.default.temporaryDirectory
        .appending(path: "channel3-aspect-\(UUID().uuidString).bin")
    try Data([0x01, 0x02, 0x03, 0x04]).write(to: romURL)

    let session = try LibretroSession(
        bundledCoreURL: coreURL,
        romURL: romURL,
        systemDirectoryURL: FileManager.default.temporaryDirectory
    )
    let ratio = try #require(session.displayAspectRatio)
    #expect(abs(ratio - 4.0 / 3.0) < 0.001)

    session.step()
    #expect(session.displayAspectRatio == ratio)
}

@MainActor
@Test func openOverlayChordIsSelectPlusStartByDefaultAndExitMovedOffIt() {
    let defaults = ControllerInputProvider.defaultShortcuts
    #expect(defaults[.openOverlay]?.isSameChord(as: ControllerShortcut(first: .menu, second: .options)) == true)
    #expect(defaults[.exitGame]?.isSameChord(as: ControllerShortcut(first: .options, second: .menu)) == false)
    // Every default chord is distinct from every other, in either order.
    for (action, chord) in defaults {
        for (other, otherChord) in defaults where other != action {
            #expect(!chord.isSameChord(as: otherChord), "\(action) and \(other) share a chord")
        }
    }
    #expect(ControllerShortcutAction.allCases.first == .openOverlay)
}

@Test func openOverlayChordFiresOnceAndWinsOverAnActionBoundToTheSameChord() {
    var detector = ControllerShortcutDetector()
    let chord = ControllerShortcut(first: .options, second: .menu)
    let shortcuts: [ControllerShortcutAction: ControllerShortcut] = [
        .openOverlay: chord,
        .exitGame: ControllerShortcut(first: .menu, second: .options),
        .saveState: ControllerShortcut(first: .leftShoulder, second: .rightShoulder)
    ]

    #expect(detector.update(pressedBindings: [.options], shortcuts: shortcuts).isEmpty)
    #expect(detector.update(pressedBindings: [.options, .menu], shortcuts: shortcuts) == [.openOverlay])
    #expect(detector.update(pressedBindings: [.options, .menu], shortcuts: shortcuts).isEmpty)
    #expect(detector.update(pressedBindings: [], shortcuts: shortcuts).isEmpty)
    // A different chord still fires alongside.
    #expect(detector.update(pressedBindings: [.options, .menu, .leftShoulder, .rightShoulder], shortcuts: shortcuts) == [.openOverlay, .saveState])
}
