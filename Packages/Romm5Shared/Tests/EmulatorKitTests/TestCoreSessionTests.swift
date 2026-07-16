import EmulatorKit
import Testing

@MainActor
@Test func testCoreProducesFramesAndRespondsToInput() {
    let core = TestCoreSession.shared
    core.reset()
    let initialChecksum = core.checksum()
    let initialFrame = core.framesRendered

    var input = GameInput()
    input.right = true
    core.step(input)

    #expect(core.framesRendered == initialFrame + 1)
    #expect(core.checksum() != initialChecksum)
}
