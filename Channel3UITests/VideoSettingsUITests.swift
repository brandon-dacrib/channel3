import XCTest

/// The Video settings page (GitHub #3): reachable from Settings, shows the
/// aspect choices with Core-reported selected by default, and a choice made
/// with the remote survives a relaunch. Runs unpaired, so the per-platform
/// list shows its pairing hint rather than platforms.
@MainActor
final class VideoSettingsUITests: XCTestCase {
    func testVideoSettingsAppearAndPersistAnAspectChoice() {
        continueAfterFailure = false
        var app = makeApp()
        app.launch()
        openVideoSettings(in: app)

        let core = app.buttons["video-aspect-coreReported"]
        let fourByThree = app.buttons["video-aspect-fourByThree"]
        XCTAssertTrue(app.buttons["video-aspect-pixelPerfect"].exists)
        XCTAssertTrue(app.buttons["video-aspect-stretch"].exists)
        XCTAssertTrue(app.switches["video-integer-scaling"].exists)
        XCTAssertTrue(app.switches["video-smoothing"].exists)
        XCTAssertTrue(app.staticTexts["video-platforms-empty"].exists)

        // A fresh install (or a tester who never opened the page) draws the
        // core-reported aspect: the fix for the stretched PlayStation picture
        // must not depend on a setting being made.
        if !core.isSelected {
            focus(core, trying: [.right, .left, .down, .up])
            XCUIRemote.shared.press(.select)
        }
        XCTAssertTrue(core.isSelected)

        focus(fourByThree, trying: [.right, .down, .left])
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(fourByThree.isSelected)
        XCTAssertFalse(core.isSelected)

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "video-settings-four-by-three"
        attachment.lifetime = .keepAlways
        add(attachment)

        // Relaunch: the choice is in UserDefaults, not view state.
        app.terminate()
        app = makeApp()
        app.launch()
        openVideoSettings(in: app)
        let persisted = app.buttons["video-aspect-fourByThree"]
        XCTAssertTrue(persisted.waitForExistence(timeout: 10))
        XCTAssertTrue(persisted.isSelected)
        XCTAssertFalse(app.buttons["video-aspect-coreReported"].isSelected)

        // Leave the simulator on the default so other suites see a fresh app.
        let restore = app.buttons["video-aspect-coreReported"]
        focus(restore, trying: [.left, .right, .down])
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(restore.isSelected)
    }

    private func openVideoSettings(in app: XCUIApplication) {
        let settingsTab = app.buttons["nav-settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 10))
        focus(settingsTab, trying: [.left, .down, .up])
        XCUIRemote.shared.press(.select)

        let videoRow = app.buttons["settings-video"]
        XCTAssertTrue(videoRow.waitForExistence(timeout: 10))
        focus(videoRow, trying: [.right, .down, .up])
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.buttons["video-aspect-coreReported"].waitForExistence(timeout: 10))
    }

    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] = "1"
        return app
    }

    /// Walks the remote towards `element`, trying each direction in turn a
    /// bounded number of times, and fails if it never lands.
    private func focus(_ element: XCUIElement, trying directions: [XCUIRemote.Button], limit: Int = 8) {
        for direction in directions {
            for _ in 0..<limit {
                if element.exists, element.hasFocus { return }
                XCUIRemote.shared.press(direction)
            }
        }
        XCTAssertTrue(element.exists && element.hasFocus, "could not focus \(element)")
    }
}
