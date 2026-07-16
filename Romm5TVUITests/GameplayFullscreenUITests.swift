import XCTest

@MainActor
final class GameplayFullscreenUITests: XCTestCase {
    func testLiveDHCPSearchDomainDiscoveryWhenEnabled() throws {
        guard ProcessInfo.processInfo.environment["ROMM5_RUN_LIVE_SERVER_TEST"] == "1" else {
            throw XCTSkip("Enable this test explicitly to exercise DHCP search-domain discovery.")
        }

        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ROMM5_UI_TEST_RESET_SERVER"] = "1"
        app.launch()

        let serverButton = app.buttons["connect-romm-server"]
        XCTAssertTrue(serverButton.waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.staticTexts["Connected to RomM 5.0.0"].waitForExistence(timeout: 15))
        XCTAssertEqual(
            app.textFields["romm-server-address"].value as? String,
            "https://romm.dacrib.net"
        )
    }

    func testAutomaticDiscoveryConnectsToRommLocal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ROMM5_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["ROMM5_UI_TEST_DISCOVERY_SUCCESS"] = "1"
        app.launch()

        let serverButton = app.buttons["connect-romm-server"]
        XCTAssertTrue(serverButton.waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.select)

        let success = app.staticTexts["Connected to RomM 5.0.0"]
        XCTAssertTrue(success.waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.textFields["romm-server-address"].value as? String,
            "http://romm.local:8080"
        )

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "romm-automatic-discovery-success"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testServerConnectionScreenValidatesAnEmptyAddress() {
        continueAfterFailure = false
        let app = makeApp()
        app.launch()

        let serverButton = app.buttons["connect-romm-server"]
        XCTAssertTrue(serverButton.waitForExistence(timeout: 5))
        XCTAssertTrue(serverButton.hasFocus)
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.textFields["romm-server-address"].waitForExistence(timeout: 5))
        let testButton = app.buttons["test-romm-connection"]
        let discoveryButton = app.buttons["discover-romm-server"]
        XCTAssertTrue(testButton.exists)
        XCTAssertTrue(discoveryButton.exists)
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(testButton.hasFocus)
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(discoveryButton.hasFocus)
        XCUIRemote.shared.press(.left)
        XCTAssertTrue(testButton.hasFocus)
        XCUIRemote.shared.press(.select)

        let error = app.staticTexts["Enter your RomM server address."]
        XCTAssertTrue(error.waitForExistence(timeout: 5))

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "romm-server-validation-error"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(serverButton.waitForExistence(timeout: 5))
    }

    func testBundledCartridgeUsesFullScreenAndMenuReturnsToLibrary() {
        verifyGameplayRoute(buttonIdentifier: "test-cartridge", movesDown: 0)
    }

    func testSameBoyRouteUsesFullScreenAndMenuReturnsToLibrary() {
        verifyGameplayRoute(buttonIdentifier: "sameboy-game", movesDown: 1)
    }

    func testSnes9xRouteUsesFullScreenAndMenuReturnsToLibrary() {
        verifyGameplayRoute(buttonIdentifier: "snes9x-game", movesDown: 2)
    }

    private func verifyGameplayRoute(buttonIdentifier: String, movesDown: Int) {
        continueAfterFailure = false
        let app = makeApp()
        app.launch()

        let launchButton = app.buttons[buttonIdentifier]
        XCTAssertTrue(launchButton.waitForExistence(timeout: 5))
        for _ in 0...movesDown {
            XCUIRemote.shared.press(.down)
        }
        XCTAssertTrue(launchButton.hasFocus)
        XCUIRemote.shared.press(.select)

        let gameplaySurface = app.otherElements["gameplay-surface"]
        XCTAssertTrue(gameplaySurface.waitForExistence(timeout: 5))
        XCTAssertEqual(gameplaySurface.frame, app.windows.firstMatch.frame)

        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(buttonIdentifier)-full-screen"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(launchButton.waitForExistence(timeout: 5))
    }

    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["ROMM5_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["ROMM5_UI_TEST_DISABLE_DISCOVERY"] = "1"
        return app
    }
}
