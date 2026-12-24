import XCTest

/// The ROM detail screen's layout, opened on a drawn fixture game so no
/// server has to be paired (`ROMDetailFixture`): a landscape cover, a 4:3
/// title screen, and the longest core name in the bundle — the combination a
/// North American Nintendo 64 title brings, and the one the screen was
/// photographed breaking on (December 24, 2026).
@MainActor
final class ROMDetailLayoutUITests: XCTestCase {
    /// The action row used to squeeze four titled buttons into the column
    /// beside About: the labels broke mid-word ("Add Fa-vorite",
    /// "Con-trolle-r"), and the row came out at three different heights.
    func testActionRowIsOneRowOfWholeLabelsInReachingOrder() {
        let app = launch("n64:wide", name: "detail-n64-wide")
        let play = app.buttons["rom-detail-play"]
        let favorite = app.buttons["rom-detail-favorite"]
        let controller = app.buttons["rom-detail-controller-profile"]
        let more = app.buttons["rom-detail-more"]
        let row = [play, favorite, controller, more]
        for button in row { XCTAssertTrue(button.exists, "\(button) is missing") }

        // One line each: a wrapped label made its button 137 pt tall.
        for button in [favorite, controller, more] {
            XCTAssertEqual(button.frame.height, favorite.frame.height, accuracy: 1)
            XCTAssertEqual(button.frame.minY, favorite.frame.minY, accuracy: 1)
            XCTAssertLessThan(button.frame.height, 100, "\(button.label) wrapped")
        }
        // Play is focused, so it is drawn a little larger about the same centre.
        XCTAssertEqual(play.frame.midY, favorite.frame.midY, accuracy: 2)

        // Left to right without overlap, and clear of the About column.
        for (left, right) in zip(row, row.dropFirst()) {
            XCTAssertLessThanOrEqual(left.frame.maxX, right.frame.minX, "\(left.label) overlaps \(right.label)")
        }
        let about = app.staticTexts["About"]
        XCTAssertTrue(about.exists)
        XCTAssertLessThan(more.frame.maxX + 24, about.frame.minX, "the row runs into About")
        XCTAssertEqual(play.frame.minY, about.frame.minY, accuracy: 8, "the row and About start on one line")

        // The remote walks the row in the same order. A SwiftUI Menu holds
        // focus on an unnamed wrapper around its button, so each step is
        // judged by where the focused element is, not by which one it is.
        XCTAssertTrue(play.hasFocus, "Play is the default focus")
        for next in [favorite, controller, more] {
            XCUIRemote.shared.press(.right)
            XCTAssertTrue(waitForFocus(in: app, over: next), "focus did not reach \(next.label)")
        }
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(waitForFocus(in: app, over: more), "focus left the row past More")
        XCTAssertEqual(favorite.label, "Add Favorite")
        XCTAssertEqual(more.label, "More")
    }

    /// The cover was cropped to a 3:4 slot whatever its shape, which cut a
    /// landscape box down to the middle of its title.
    func testCoverIsDrawnWholeAtItsOwnShape() {
        var app = launch("n64:wide", name: "detail-cover-wide")
        var cover = app.images["rom-detail-cover"]
        XCTAssertTrue(cover.waitForExistence(timeout: 10))
        XCTAssertEqual(cover.frame.width / cover.frame.height, 1000.0 / 730.0, accuracy: 0.02)
        XCTAssertLessThanOrEqual(cover.frame.width, 421)
        XCTAssertLessThanOrEqual(cover.frame.height, 361)
        let title = app.staticTexts["rom-detail-title"]
        XCTAssertGreaterThan(title.frame.minX, cover.frame.maxX, "the cover runs under the title")
        app.terminate()

        // A portrait cover still fills the slot's height, as it always did.
        app = launch("gb:tall", name: "detail-cover-tall")
        cover = app.images["rom-detail-cover"]
        XCTAssertTrue(cover.waitForExistence(timeout: 10))
        XCTAssertEqual(cover.frame.width, 270, accuracy: 1)
        XCTAssertEqual(cover.frame.height, 360, accuracy: 1)
    }

    /// "Plays with Mupen64Plus-Next" was set larger than the game's title
    /// and wrapped to two lines.
    func testTitleOutranksTheCoreLine() {
        let app = launch("n64:wide:long", name: "detail-long-title")
        let title = app.staticTexts["rom-detail-title"]
        let core = app.staticTexts["rom-detail-core"]
        XCTAssertTrue(core.exists)
        XCTAssertEqual(core.label, "Plays with Mupen64Plus-Next")
        XCTAssertLessThan(core.frame.height, 50, "the core line wrapped")
        XCTAssertGreaterThan(title.frame.height, core.frame.height * 2, "a long title takes more than one line")
        // Both stay inside the panel, between the cover and the still.
        let cover = app.images["rom-detail-cover"]
        XCTAssertGreaterThan(title.frame.minX, cover.frame.maxX)
        XCTAssertGreaterThan(core.frame.minY, title.frame.maxY - 1)
    }

    /// The screen is budgeted to fit 1080 pt, because a taller page scrolls
    /// the showcase off the top the moment Play takes focus
    /// (`docs/tvos-ui-learnings.md` §10). Save slots are the tallest thing
    /// the left column usually holds.
    func testShowcaseStaysPutWithSaveSlots() {
        let app = launch("n64:wide", name: "detail-states", states: 3)
        let title = app.staticTexts["rom-detail-title"]
        let play = app.buttons["rom-detail-play"]
        XCTAssertTrue(app.staticTexts["Resume from"].waitForExistence(timeout: 10))
        XCTAssertTrue(play.hasFocus)
        XCTAssertGreaterThan(title.frame.minY, 150, "the showcase scrolled up")
        let slot = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Save slot'")).firstMatch
        XCTAssertTrue(slot.exists)
        XCTAssertLessThanOrEqual(slot.frame.maxY, 1080, "the save slots run off the bottom")
    }

    /// A download's progress and a failure's message get the row to
    /// themselves; the actions return beside Play and stay through the brief
    /// Preparing step, so focus always has somewhere to go.
    func testOnlyPlayAndPreparingShareTheRowWithTheActions() {
        var app = launch("n64:wide", name: "detail-downloading", phase: "downloading")
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["rom-detail-favorite"].exists)
        app.terminate()

        app = launch("n64:wide", name: "detail-failed", phase: "failed")
        XCTAssertTrue(app.buttons["Try Again"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["rom-detail-favorite"].exists)
        app.terminate()

        app = launch("n64:wide", name: "detail-preparing", phase: "preparing")
        XCTAssertTrue(app.buttons["rom-detail-favorite"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["rom-detail-play"].exists)
    }

    private func launch(_ spec: String, name: String, phase: String? = nil, states: Int? = nil) -> XCUIApplication {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DETAIL_FIXTURE"] = spec
        if let phase { app.launchEnvironment["CHANNEL3_UI_TEST_DETAIL_PHASE"] = phase }
        if let states { app.launchEnvironment["CHANNEL3_UI_TEST_DETAIL_STATES"] = String(states) }
        app.launch()
        XCTAssertTrue(app.staticTexts["rom-detail-title"].waitForExistence(timeout: 20))
        // The art is drawn in-process, but each load is still a task, and a
        // slot eases to its image's shape once it lands.
        Thread.sleep(forTimeInterval: 1.5)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        return app
    }

    /// True once the focused element sits over `target`.
    private func waitForFocus(in app: XCUIApplication, over target: XCUIElement, timeout: TimeInterval = 3) -> Bool {
        let focused = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true"))
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            let frames = focused.allElementsBoundByIndex.map(\.frame)
            let centre = CGPoint(x: target.frame.midX, y: target.frame.midY)
            if frames.contains(where: { $0.width < 400 && $0.contains(centre) }) { return true }
            Thread.sleep(forTimeInterval: 0.1)
        } while Date() < deadline
        return false
    }
}
