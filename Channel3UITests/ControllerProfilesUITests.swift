import XCTest

/// Per-platform controller profiles (issue #4) through the real screens:
/// Controller Settings → Per platform → a platform → Customize, then back
/// to the list, which must now mark that platform as customized. Runs
/// unpaired, so the platform list is the bundled catalogue.
@MainActor
final class ControllerProfilesUITests: XCTestCase {
    func testCreatingAPlatformOverrideListsItAsCustomized() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_PROFILES"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONTROLLER_SETTINGS"] = "1"
        app.launch()

        let perPlatform = app.buttons["controller-profiles-per-platform"]
        XCTAssertTrue(perPlatform.waitForExistence(timeout: 15))
        focus(perPlatform, moving: .down, limit: 8)
        XCUIRemote.shared.press(.select)

        let nes = app.buttons["platform-profile-nes"]
        XCTAssertTrue(nes.waitForExistence(timeout: 10))
        XCTAssertEqual(nes.value as? String, "Default", "a fresh install has no platform override")
        focus(nes, moving: .down, limit: 4)
        XCUIRemote.shared.press(.select)

        let create = app.buttons["profile-create-override"]
        XCTAssertTrue(create.waitForExistence(timeout: 10))
        focus(create, moving: .down, limit: 4)
        XCUIRemote.shared.press(.select)

        let remove = app.buttons["profile-remove-override"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10), "the editor switches to the remove action once the override exists")
        XCTAssertTrue(app.otherElements["profile-face-layout"].exists || app.buttons["profile-face-layout"].exists
                      || app.staticTexts["Face buttons"].waitForExistence(timeout: 5),
                      "the option rows appear once there is an override to edit")

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "platform-profile-editor"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(nes.waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntil(timeout: 5) { nes.value as? String == "Customized" },
                      "the list reflects the override; value was \(String(describing: nes.value))")
    }

    private func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    private func focus(
        _ element: XCUIElement,
        moving direction: XCUIRemote.Button,
        limit: Int = 12
    ) {
        for _ in 0..<limit {
            if element.exists, element.hasFocus { return }
            XCUIRemote.shared.press(direction)
        }
        XCTAssertTrue(element.exists && element.hasFocus)
    }
}
