import Foundation
@testable import Channel3
import XCTest

/// The gameplay screen must say why nothing responds when no game controller
/// is connected — App Review's Apple TV had only the Siri Remote and reported
/// a title screen as a stuck loading bar. These pin when the notice appears.
final class ControllerRequirementNoticeTests: XCTestCase {
    func testNoticeAppearsOnlyWhileRunningUnpausedWithoutAController() {
        XCTAssertTrue(ControllerRequirementNotice.isNeeded(connectedControllers: 0, isRunning: true, isPaused: false))
        XCTAssertFalse(ControllerRequirementNotice.isNeeded(connectedControllers: 1, isRunning: true, isPaused: false), "a controller is what the notice asks for")
        XCTAssertFalse(ControllerRequirementNotice.isNeeded(connectedControllers: 0, isRunning: false, isPaused: false), "before the first frame the loading label is the message")
        XCTAssertFalse(ControllerRequirementNotice.isNeeded(connectedControllers: 0, isRunning: true, isPaused: true), "the pause menu explains itself")
    }

    func testNoticeNamesTheRemoteAsPauseAndExitOnly() {
        XCTAssertTrue(ControllerRequirementNotice.title.contains("game controller"))
        XCTAssertTrue(ControllerRequirementNotice.detail.contains("Siri Remote"))
        XCTAssertTrue(ControllerRequirementNotice.detailScreenCaption.contains("required"))
    }
}
