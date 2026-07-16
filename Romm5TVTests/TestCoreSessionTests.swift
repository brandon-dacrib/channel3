import EmulatorKit
import XCTest

@MainActor
final class TestCoreSessionTests: XCTestCase {
    func testCoreProducesAFrameAndAdvances() {
        let core = TestCoreSession.shared
        core.reset()
        let initialChecksum = core.checksum()
        let initialFrame = core.framesRendered

        var input = GameInput()
        input.right = true
        core.step(input)

        XCTAssertEqual(core.framesRendered, initialFrame + 1)
        XCTAssertNotEqual(core.checksum(), initialChecksum)
    }
}
