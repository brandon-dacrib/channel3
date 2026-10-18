import Foundation
@testable import Channel3
import XCTest

/// The in-game menu's bookkeeping (issue #5): a Menu press or the menu
/// chord backs out one page at a time before it resumes, and the slot
/// indicator walks "New slot" plus every listed slot in a ring.
final class GameplayOverlayStateTests: XCTestCase {
    func testOpensAtTheRootAndBacksOutOnePageAtATime() {
        var state = GameplayOverlayState()
        state.show(.coreOptions)
        XCTAssertEqual(state.section, .coreOptions)

        XCTAssertEqual(state.back(), .returnedToMenu)
        XCTAssertEqual(state.section, .menu)
        XCTAssertEqual(state.back(), .resume)
        XCTAssertEqual(state.section, .menu)

        state.show(.video)
        state.open()
        XCTAssertEqual(state.section, .menu, "opening the menu always starts at its root")
    }

    func testSlotRingStartsAtNewSlotAndWrapsBothWays() {
        var state = GameplayOverlayState()
        let slots = [31, 22, 13]
        XCTAssertNil(state.currentSlotID)
        XCTAssertNil(state.slotNumber(among: slots))

        state.stepSlot(by: 1, among: slots)
        XCTAssertEqual(state.currentSlotID, 31)
        XCTAssertEqual(state.slotNumber(among: slots), 1)

        state.stepSlot(by: -1, among: slots)
        XCTAssertNil(state.currentSlotID)
        state.stepSlot(by: -1, among: slots)
        XCTAssertEqual(state.currentSlotID, 13)
        XCTAssertEqual(state.slotNumber(among: slots), 3)
        state.stepSlot(by: 1, among: slots)
        XCTAssertNil(state.currentSlotID, "past the last slot comes New slot again")
    }

    func testASlotDeletedOnTheServerStepsFromNewSlot() {
        var state = GameplayOverlayState()
        state.currentSlotID = 99
        XCTAssertNil(state.slotNumber(among: [31, 22]))
        state.stepSlot(by: 1, among: [31, 22])
        XCTAssertEqual(state.currentSlotID, 31)
    }

    func testWithNoSlotsTheRingIsOnlyNewSlot() {
        var state = GameplayOverlayState()
        state.stepSlot(by: 1, among: [])
        XCTAssertNil(state.currentSlotID)
        state.stepSlot(by: -1, among: [])
        XCTAssertNil(state.currentSlotID)
    }
}
