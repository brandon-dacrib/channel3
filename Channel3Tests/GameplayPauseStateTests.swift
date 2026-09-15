import Foundation
@testable import Channel3
import XCTest

/// Locks down the pause bookkeeping behind the in-gameplay pause overlay. The
/// Apple TV remote's Menu press reaches the gameplay view on two independent
/// paths (the microGamepad Menu handler and SwiftUI's `onExitCommand`), which
/// can both fire for a single physical press once the overlay re-enables focus
/// routing. `GameplayPauseState` debounces so one press is one decision; these
/// tests fail if that guarantee or the toggle direction regresses.
final class GameplayPauseStateTests: XCTestCase {
    func testFirstMenuPressRequestsPause() {
        var state = GameplayPauseState(debounce: 0.3)
        XCTAssertEqual(state.menuPress(at: Date(timeIntervalSinceReferenceDate: 0)), .pause)
    }

    func testSecondPressWithinDebounceIsIgnored() {
        var state = GameplayPauseState(debounce: 0.3)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        XCTAssertEqual(state.menuPress(at: start), .pause)
        state.setPaused(true)
        // The paired second delivery of the same physical press must not
        // immediately toggle back to resume.
        XCTAssertEqual(state.menuPress(at: start.addingTimeInterval(0.05)), .ignored)
        XCTAssertTrue(state.isPaused)
    }

    func testPressAfterDebounceResumesWhenPaused() {
        var state = GameplayPauseState(debounce: 0.3)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        XCTAssertEqual(state.menuPress(at: start), .pause)
        state.setPaused(true)
        XCTAssertEqual(state.menuPress(at: start.addingTimeInterval(0.4)), .resume)
        state.setPaused(false)
        XCTAssertFalse(state.isPaused)
    }

    func testDistinctPressesTogglePauseAndResume() {
        var state = GameplayPauseState(debounce: 0.3)
        var now = Date(timeIntervalSinceReferenceDate: 0)
        func press() -> GameplayPauseState.MenuOutcome {
            let outcome = state.menuPress(at: now)
            switch outcome {
            case .pause: state.setPaused(true)
            case .resume: state.setPaused(false)
            case .ignored: break
            }
            now = now.addingTimeInterval(0.4)
            return outcome
        }
        XCTAssertEqual(press(), .pause)
        XCTAssertEqual(press(), .resume)
        XCTAssertEqual(press(), .pause)
        XCTAssertTrue(state.isPaused)
    }

    func testStartsUnpaused() {
        XCTAssertFalse(GameplayPauseState().isPaused)
    }
}
