import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
import Testing

/// Proves the host's analog input contract, added for Nintendo 64. The
/// fixture core reads port 0's sticks the way Mupen64Plus-Next does
/// (`RETRO_DEVICE_ANALOG`, left/right index, X/Y id) and records them in SRAM.
@MainActor
struct AnalogInputTests {
    /// Matches `TEST_CORE_ANALOG_RESULT_BASE` in the fixture core.
    private static let analogBase = 32

    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    private static func makeSession() throws -> LibretroSession {
        let rom = FileManager.default.temporaryDirectory
            .appending(path: "channel3-analog-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: rom)
        return try LibretroSession(
            bundledCoreURL: fixtureCoreURL(),
            romURL: rom,
            systemDirectoryURL: FileManager.default.temporaryDirectory
        )
    }

    private static func axis(_ sram: Data, _ slot: Int) -> Int16 {
        let offset = analogBase + slot * 2
        return Int16(bitPattern: UInt16(sram[offset]) << 8 | UInt16(sram[offset + 1]))
    }

    @Test func sticksReachTheCoreInLibretroRangeWithYInverted() throws {
        let session = try Self.makeSession()
        var input = GameInput()
        input.leftStickX = 1
        input.leftStickY = 1      // up on the controller…
        input.rightStickX = -0.5
        input.rightStickY = -1    // …down on the controller.
        session.step([input])

        let sram = try #require(session.batterySave())
        #expect(Self.axis(sram, 0) == 0x7FFF)     // left X
        #expect(Self.axis(sram, 1) == -0x7FFF)    // left Y: libretro's positive Y is down
        #expect(Self.axis(sram, 2) == -0x4000)    // right X (−0.5 × 0x7FFF, rounded)
        #expect(Self.axis(sram, 3) == 0x7FFF)     // right Y
    }

    @Test func triggersMapToTheSecondShoulderPair() throws {
        let session = try Self.makeSession()
        var input = GameInput()
        input.leftTrigger = true
        var playerTwo = GameInput()
        playerTwo.rightTrigger = true
        session.step([input, playerTwo])

        let sram = try #require(session.batterySave())
        #expect(sram[0] == 8, "port 0 should report L2 only")
        #expect(sram[1] == 16, "port 1 should report R2 only")
    }

    @Test func digitalCoresSeeNothingNewFromAnIdleController() throws {
        // Every existing core reads only the joypad ids; the analog fields
        // default to rest so an untouched GameInput is indistinguishable
        // from the pre-analog contract.
        let session = try Self.makeSession()
        session.step([GameInput()])
        let sram = try #require(session.batterySave())
        #expect(Array(sram.prefix(4)) == [0, 0, 0, 0])
        #expect((0..<4).allSatisfy { Self.axis(sram, $0) == 0 })
    }

    @Test func axisConversionClampsAndRounds() {
        #expect(GameInput.libretroAxis(2) == 0x7FFF)
        #expect(GameInput.libretroAxis(-2) == -0x7FFF)
        #expect(GameInput.libretroAxis(0) == 0)
        #expect(GameInput.libretroAxis(0.5, invert: true) == -0x4000)
    }
}
