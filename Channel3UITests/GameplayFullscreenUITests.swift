import XCTest

@MainActor
final class GameplayFullscreenUITests: XCTestCase {
    func testLegalInformationIsAccessibleBeforePairing() {
        continueAfterFailure = false
        let app = makeApp()
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()
        let legal = app.buttons["connection-privacy-legal"]
        XCTAssertTrue(legal.waitForExistence(timeout: 10))
        focus(legal, moving: .down, limit: 24)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.switches["share-anonymous-usage"].waitForExistence(timeout: 10))
        let privacy = app.buttons["legal-document-PRIVACY.md"]
        XCTAssertTrue(privacy.waitForExistence(timeout: 5))
        // List focus belongs to the enclosing row, not the nested Button
        // accessibility element. From the initial sharing toggle, move once.
        XCUIRemote.shared.press(.down)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Channel 3 privacy information")).firstMatch.waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "privacy-before-pairing"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testLiveDHCPSearchDomainDiscoveryWhenEnabled() throws {
        // A live test of the network this Mac is on: the server it should
        // find is the tester's own, so it is named by the environment rather
        // than written here (`https://romm.<your DHCP search domain>`).
        let environment = ProcessInfo.processInfo.environment
        guard environment["CHANNEL3_RUN_LIVE_SERVER_TEST"] == "1",
              let expectedOrigin = environment["CHANNEL3_LIVE_SERVER_ORIGIN"], !expectedOrigin.isEmpty else {
            throw XCTSkip(
                "Set CHANNEL3_RUN_LIVE_SERVER_TEST=1 and CHANNEL3_LIVE_SERVER_ORIGIN to exercise DHCP search-domain discovery."
            )
        }

        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()

        // The live server's version is whatever it runs today.
        let connected = app.staticTexts.containing(
            NSPredicate(format: "label BEGINSWITH %@", "Connected to RomM ")
        ).firstMatch
        XCTAssertTrue(connected.waitForExistence(timeout: 15))
        XCTAssertEqual(
            app.textFields["channel3-server-address"].value as? String,
            expectedOrigin
        )
    }

    func testAutomaticDiscoveryConnectsToRommLocal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISCOVERY_SUCCESS"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()

        let success = app.staticTexts["Connected to RomM 5.0.0"]
        XCTAssertTrue(success.waitForExistence(timeout: 5))
        XCTAssertEqual(
            app.textFields["channel3-server-address"].value as? String,
            "http://romm.local:8080"
        )

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "channel3-automatic-discovery-success"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// A server entered the way people actually write it — no scheme, a
    /// container port — must connect over plain HTTP instead of failing with a
    /// TLS error, and the resolved scheme must be written back to the field.
    func testAddressTypedWithoutASchemeConnectsOverPlainHTTP() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_PLAINTEXT_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_SERVER_ADDRESS"] = "192.168.1.50:8090"
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()

        let testButton = app.buttons["test-romm-connection"]
        XCTAssertTrue(testButton.waitForExistence(timeout: 10))
        focus(testButton, moving: .down, limit: 12)
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.staticTexts["Connected to RomM 5.0.0"].waitForExistence(timeout: 10))
        XCTAssertEqual(
            app.textFields["channel3-server-address"].value as? String,
            "http://192.168.1.50:8090"
        )

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "channel3-plaintext-address-connected"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testServerConnectionScreenValidatesAnEmptyAddress() {
        continueAfterFailure = false
        let app = makeApp()
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()

        XCTAssertTrue(app.textFields["channel3-server-address"].waitForExistence(timeout: 5))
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
        attachment.name = "channel3-server-validation-error"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCUIRemote.shared.press(.menu)
        let serverButton = app.buttons["connect-romm-server"]
        XCTAssertTrue(serverButton.waitForExistence(timeout: 5))
    }

    func testDevicePairingPresentsQRCodeAndShortCode() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISCOVERY_SUCCESS"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_PAIRING_PENDING"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_SHOW_CONNECTION"] = "1"
        app.launch()

        XCTAssertTrue(app.staticTexts["Connected to RomM 5.0.0"].waitForExistence(timeout: 5))

        let pairButton = app.buttons["start-romm-pairing"]
        XCTAssertTrue(pairButton.waitForExistence(timeout: 5))
        focus(pairButton, moving: .down)
        XCUIRemote.shared.press(.select)

        XCTAssertTrue(app.staticTexts["channel3-pairing-code"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["channel3-pairing-code"].label, "ABCD1234")
        // RomM's /pair/device page has no code field: the on-screen address must
        // carry the code itself, or a typed URL ends in "No pairing code provided."
        let pairingURL = app.staticTexts["channel3-pairing-url"]
        XCTAssertTrue(pairingURL.waitForExistence(timeout: 5))
        XCTAssertTrue(pairingURL.label.hasSuffix("/pair/device?user_code=ABCD1234"), pairingURL.label)

        // The code replaces the form on its own screen, and Cancel takes
        // focus. Before 1.1, Start Pairing vanishing under the remote sent
        // focus — and the scroll position — back to the top of the form, so
        // the QR code was off screen the moment it appeared.
        let cancel = app.buttons["cancel-romm-pairing"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        XCTAssertTrue(
            NSPredicate(format: "hasFocus == true").evaluate(with: cancel)
                || waitUntil(timeout: 3) { cancel.hasFocus }
        )
        XCTAssertFalse(app.buttons["test-romm-connection"].exists)

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "channel3-device-pairing"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The 1.1 card focus style replaces tvOS's plain button plate with a
    /// custom `ButtonStyle`. A custom style on tvOS is the classic way to lose
    /// focusability, so this pins the two things that must survive: the Home
    /// hero — the first card a new user meets — still takes focus from the
    /// remote, and pressing Select still fires its action.
    func testCardStyledHeroTakesFocusAndActivates() {
        continueAfterFailure = false
        let app = makeApp()
        app.launch()

        let hero = app.buttons["home-pair-romm"]
        XCTAssertTrue(hero.waitForExistence(timeout: 10))
        focus(hero, moving: .right, limit: 6)

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "home-hero-focused"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.textFields["channel3-server-address"].waitForExistence(timeout: 10))
    }

    private func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["CHANNEL3_UI_TEST_RESET_SERVER"] = "1"
        app.launchEnvironment["CHANNEL3_UI_TEST_DISABLE_DISCOVERY"] = "1"
        return app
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
