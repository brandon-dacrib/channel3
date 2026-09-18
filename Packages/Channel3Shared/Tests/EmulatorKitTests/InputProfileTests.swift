import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
import Testing

/// Proves the per-core input translation that build 50 showed was missing:
/// the provider synthesised D-pad presses from the left stick for every core,
/// and Mupen64Plus-Next handed them to GoldenEye 007 as real D-pad input
/// (pushing forward looked down). The pure tests pin the Nintendo 64 table
/// from `LibretroInputProfile`; the fixture-core tests prove the session
/// applies the profile on the way into `retro_run`.
@MainActor
struct InputProfileTests {
    private static let stickThreshold = LibretroInputProfile.dpadSynthesisThreshold

    // MARK: Pure translation

    @Test func digitalConsolesSteerWithTheLeftStickAsWellAsTheDPad() {
        var input = GameInput()
        input.leftStickY = 1
        input.leftStickX = -1
        let output = LibretroInputProfile.retroPad.retroPadInput(for: input)
        #expect(output.up && output.left)
        #expect(!output.down && !output.right)

        var padOnly = GameInput()
        padOnly.down = true
        #expect(LibretroInputProfile.retroPad.retroPadInput(for: padOnly).down)

        var belowThreshold = GameInput()
        belowThreshold.leftStickY = Self.stickThreshold
        #expect(!LibretroInputProfile.retroPad.retroPadInput(for: belowThreshold).up,
                "travel at the threshold is not a press; only beyond it")
    }

    @Test func digitalConsolesKeepEveryButtonUnchanged() {
        var input = GameInput()
        input.primary = true; input.secondary = true; input.tertiary = true; input.quaternary = true
        input.leftShoulder = true; input.rightShoulder = true
        input.leftTrigger = true; input.rightTrigger = true
        input.start = true; input.select = true
        input.rightStickX = 0.25; input.rightStickY = -0.75
        let output = LibretroInputProfile.retroPad.retroPadInput(for: input)
        #expect(output.primary && output.secondary && output.tertiary && output.quaternary)
        #expect(output.leftShoulder && output.rightShoulder && output.leftTrigger && output.rightTrigger)
        #expect(output.start && output.select)
        #expect(output.rightStickX == 0.25 && output.rightStickY == -0.75)
    }

    @Test func nintendo64LeavesTheDPadAloneWhenTheStickMoves() {
        var input = GameInput()
        input.leftStickY = 1   // full forward on the control stick
        input.leftStickX = 1
        let output = LibretroInputProfile.nintendo64.retroPadInput(for: input)
        #expect(!output.up && !output.down && !output.left && !output.right,
                "the control stick must never press the N64 D-pad")
        #expect(output.leftStickY == 1 && output.leftStickX == 1, "the stick itself still reaches the core")

        var pad = GameInput()
        pad.up = true
        pad.left = true
        let padOutput = LibretroInputProfile.nintendo64.retroPadInput(for: pad)
        #expect(padOutput.up && padOutput.left && !padOutput.down && !padOutput.right)
    }

    /// The alt-map table from `emulate_game_controller_via_libretro.c`:
    /// N64 A ← libretro B, N64 B ← Y, C-up ← X, C-left ← L, C-down ← A,
    /// C-right ← R, Z ← L2, R ← R2, L ← Select.
    @Test func nintendo64PutsEachButtonOnTheLibretroIdTheCoreReadsForIt() {
        func only(_ configure: (inout GameInput) -> Void) -> GameInput {
            var input = GameInput()
            configure(&input)
            return LibretroInputProfile.nintendo64.retroPadInput(for: input)
        }
        func pressed(_ input: GameInput) -> Set<String> {
            var set = Set<String>()
            if input.primary { set.insert("A") }
            if input.secondary { set.insert("B") }
            if input.tertiary { set.insert("Y") }
            if input.quaternary { set.insert("X") }
            if input.leftShoulder { set.insert("L") }
            if input.rightShoulder { set.insert("R") }
            if input.leftTrigger { set.insert("L2") }
            if input.rightTrigger { set.insert("R2") }
            if input.select { set.insert("Select") }
            if input.start { set.insert("Start") }
            return set
        }

        #expect(pressed(only { $0.primary = true }) == ["B"], "physical A is N64 A, which the core reads from libretro B")
        #expect(pressed(only { $0.secondary = true }) == ["Y"], "physical B is N64 B, which the core reads from libretro Y")
        #expect(pressed(only { $0.tertiary = true }) == ["X"], "physical Y is C-up (libretro X)")
        #expect(pressed(only { $0.quaternary = true }) == ["L"], "physical X is C-left (libretro L)")
        #expect(pressed(only { $0.leftShoulder = true }) == ["Select"], "N64 L is read from libretro Select")
        #expect(pressed(only { $0.rightShoulder = true }) == ["R2"], "N64 R is read from libretro R2")
        #expect(pressed(only { $0.leftTrigger = true }) == ["L2"], "Z is read from libretro L2")
        #expect(pressed(only { $0.start = true }) == ["Start"])
        #expect(pressed(only { $0.select = true }).isEmpty, "the N64 has no Select")
        #expect(pressed(only { $0.rightTrigger = true }).isEmpty, "the right trigger has no N64 button")
        #expect(pressed(GameInput()).isEmpty)
    }

    @Test func nintendo64PassesBothSticksThrough() {
        var input = GameInput()
        input.leftStickX = -0.5; input.leftStickY = 0.5
        input.rightStickX = 1; input.rightStickY = -1
        let output = LibretroInputProfile.nintendo64.retroPadInput(for: input)
        #expect(output.leftStickX == -0.5 && output.leftStickY == 0.5)
        #expect(output.rightStickX == 1 && output.rightStickY == -1)
    }

    @Test func onlyMupen64PlusNextUsesTheNintendo64Profile() {
        for core in BundledLibretroCore.allCases {
            #expect(core.inputProfile == (core == .mupen64plusNext ? .nintendo64 : .retroPad), "\(core)")
        }
        #expect(BundledLibretroCore.mupen64plusNext.launchCoreOptions["mupen64plus-alt-map"] == "True",
                "the profile's table only holds with the core's independent C-button map")
    }

    // MARK: Through the host

    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    /// Runs one frame through a fresh fixture session and returns its SRAM.
    /// The host allows one live session at a time, so the session is scoped
    /// to this call and released on return.
    private static func sram(_ profile: LibretroInputProfile, after inputs: [GameInput]) throws -> Data {
        let rom = FileManager.default.temporaryDirectory
            .appending(path: "channel3-profile-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: rom)
        let session = try LibretroSession(
            bundledCoreURL: fixtureCoreURL(),
            romURL: rom,
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            inputProfile: profile
        )
        for input in inputs { session.step([input]) }
        return try #require(session.batterySave())
    }

    /// The fixture records port 0's joypad as bits: A (id 8) = 1, Start = 2,
    /// Up (id 4) = 4, L2 = 8, R2 = 16.
    @Test func theSessionTranslatesThroughItsProfileBeforeRetroRun() throws {
        var stickForward = GameInput()
        stickForward.leftStickY = 1
        #expect(try Self.sram(.retroPad, after: [stickForward])[0] & 4 == 4,
                "a digital core sees the stick as D-pad up")
        #expect(try Self.sram(.nintendo64, after: [stickForward])[0] & 4 == 0,
                "the N64 core must not see D-pad up from the stick")

        var physicalA = GameInput()
        physicalA.primary = true
        physicalA.rightShoulder = true
        let sram = try Self.sram(.nintendo64, after: [physicalA])
        #expect(sram[0] & 1 == 0, "physical A becomes libretro B (N64 A), never libretro A")
        #expect(sram[0] & 16 == 16, "the right shoulder becomes libretro R2 (N64 R)")
    }
}
