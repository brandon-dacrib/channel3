import XCTest

/// The in-game menu (issue #5) in the simulator: gameplay starts on a
/// content-free probe cartridge (no server, no ROM), the remote's Menu
/// press opens the menu, and every page — slots, core options, controller,
/// video — opens and backs out to the menu, which then resumes the game.
///
/// The controller chord that also opens the menu cannot be pressed here:
/// the simulator has no game controller. Its detection is covered by the
/// package tests (`openOverlayChordFiresOnce…`); the chord and the remote
/// share `handleMenuPress`, which this test drives.
@MainActor
final class GameplayOverlayUITests: XCTestCase {
    func testMenuOpensAndEveryPageBacksOutToTheMenu() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_PROFILES"] = "1"
        // Stella loads any 4 KB file as a plain 4K cartridge; zeros execute
        // as BRK and the console sits there, which is all the menu needs.
        app.launchEnvironment["CHANNEL3_UI_TEST_GAMEPLAY_PROBE"] = "stella2014:a26:4096"
        app.launch()

        let surface = app.otherElements["gameplay-surface"]
        XCTAssertTrue(surface.waitForExistence(timeout: 20))
        // The core must be running before Menu means "pause" rather than
        // "back to the library". (The no-controller notice is not a usable
        // signal here: the simulator's remote counts as a connected controller.)
        let running = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'running'"), object: surface)
        XCTAssertEqual(XCTWaiter().wait(for: [running], timeout: 20), .completed, "the probe core never started")

        XCUIRemote.shared.press(.menu)
        let overlay = app.otherElements["gameplay-pause-overlay"]
        XCTAssertTrue(overlay.waitForExistence(timeout: 10), "no menu after Menu: \(app.debugDescription)")
        XCTAssertEqual(app.staticTexts["gameplay-slot-current"].label, "New slot")
        let resumeButton = app.buttons["gameplay-pause-resume"]
        XCTAssertTrue(waitUntil(timeout: 5) { resumeButton.hasFocus }, "Resume did not take focus when the menu opened")
        XCTAssertTrue(app.buttons["gameplay-pause-save-point"].exists)
        XCTAssertTrue(app.buttons["gameplay-pause-load-save-point"].exists)
        attachScreenshot("gameplay-menu")

        // Slots: the full list, New slot first, and Back.
        open("gameplay-pause-slots", expecting: app.otherElements["gameplay-slot-picker"], in: app)
        back("gameplay-slot-picker-back", in: app)

        // Core options: Stella declares options, so the list is non-empty,
        // and pressing one steps its value.
        open("gameplay-pause-core-options", expecting: app.otherElements["gameplay-core-options"], in: app)
        let optionRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'gameplay-core-option-'"))
        XCTAssertGreaterThan(optionRows.count, 0, "Stella declared no core options")
        let firstOption = optionRows.element(boundBy: 0)
        let before = firstOption.value as? String
        if firstOption.isEnabled {
            focus(firstOption, in: app)
            XCUIRemote.shared.press(.select)
            XCTAssertNotEqual(firstOption.value as? String, before, "pressing an option did not step its value")
            XCUIRemote.shared.press(.select)
        }
        attachScreenshot("gameplay-core-options")
        back("gameplay-core-options-back", in: app)

        // Controller: the per-game profile editor, hosted in the menu.
        open("gameplay-pause-controller", expecting: app.otherElements["gameplay-controller"], in: app)
        XCTAssertTrue(app.buttons["profile-create-override"].waitForExistence(timeout: 10))
        back("gameplay-controller-back", in: app)

        // Video: the platform override chips; a choice applies and Default restores it.
        open("gameplay-pause-video", expecting: app.otherElements["gameplay-video"], in: app)
        let fourByThree = app.buttons["gameplay-video-aspect-fourByThree"]
        focus(fourByThree, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(fourByThree.isSelected)
        let defaultChip = app.buttons["gameplay-video-aspect-default"]
        focus(defaultChip, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(defaultChip.isSelected)
        attachScreenshot("gameplay-video")
        back("gameplay-video-back", in: app)

        // Resume from the menu, then open it again and exit to the library.
        let resume = app.buttons["gameplay-pause-resume"]
        focus(resume, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(waitForDisappearance(of: overlay, timeout: 10))

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(overlay.waitForExistence(timeout: 10))
        let exit = app.buttons["gameplay-pause-exit"]
        focus(exit, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(waitForDisappearance(of: surface, timeout: 10))
    }

    private func open(_ identifier: String, expecting page: XCUIElement, in app: XCUIApplication) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "\(identifier) missing")
        focus(button, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(page.waitForExistence(timeout: 10), "\(identifier) did not open its page")
    }

    private func back(_ identifier: String, in app: XCUIApplication) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "\(identifier) missing")
        focus(button, in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.otherElements["gameplay-pause-overlay"].waitForExistence(timeout: 10), "\(identifier) did not return to the menu")
    }

    /// Walks the focus engine to `element`. Every page's Back button sits at
    /// a corner (top-left on Controller, bottom on the others), so the corners
    /// are tried first; then a row-by-row snake from the top-left, long
    /// enough to pass Stella's sixteen core options, because the menu mixes a
    /// column of buttons with the slot row and one direction reaches nothing.
    private func focus(_ element: XCUIElement, in app: XCUIApplication, rows: Int = 20, columns: Int = 6) {
        func focused() -> Bool { element.exists && element.hasFocus }
        func press(_ button: XCUIRemote.Button, _ times: Int) -> Bool {
            for _ in 0..<times {
                if focused() { return true }
                XCUIRemote.shared.press(button)
            }
            return focused()
        }
        if press(.up, rows) || press(.left, columns) || press(.down, rows) || press(.left, columns) { return }
        if press(.up, rows) || press(.left, columns) { return }
        for _ in 0..<rows {
            if press(.right, columns) || press(.left, columns) { return }
            XCUIRemote.shared.press(.down)
        }
        XCTAssertTrue(focused(), "could not focus \(element)\n\(app.debugDescription)")
    }

    private func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    private func waitForDisappearance(of element: XCUIElement, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
