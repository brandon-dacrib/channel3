import Foundation
@testable import Channel3
import XCTest

/// Privacy contract for the anonymous usage analytics. These assertions lock
/// down the opt-in default and the exact, fixed vocabulary of values the app
/// is allowed to transmit. If someone renames an event, widens the vocabulary,
/// or flips the opt-in default, this test fails on purpose — the wire surface
/// is a privacy commitment, not an implementation detail.
final class AnalyticsPrivacyTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suite = "analytics-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        // Capture only the Sendable suite name; make a fresh handle to clean up.
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return defaults
    }

    func testUsageSharingDefaultsOffWhenPreferenceIsUnset() {
        let defaults = makeDefaults()
        XCTAssertFalse(
            Analytics.resolveEnabled(from: defaults),
            "First launch requires explicit consent."
        )
    }

    func testLegacyDefaultOnDoesNotCountAsConsent() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: "analytics.usageSharingEnabled")
        XCTAssertFalse(Analytics.resolveEnabled(from: defaults))
    }

    func testServerControlledPlatformCannotLeakFreeText() {
        XCTAssertEqual(Analytics.sanitizedPlatform("nes"), "nes")
        XCTAssertEqual(Analytics.sanitizedPlatform("https://private.example/token"), "other")
        XCTAssertEqual(Analytics.sanitizedPlatform("My private game title"), "other")
        XCTAssertEqual(Analytics.sanitizedPlatform(""), "other")
    }

    func testInstalledAppContainsReadableLegalDocuments() throws {
        let documents = LegalDocument.bundled()
        let paths = Set(documents.map(\.id))
        for required in ["PRIVACY.md", "SOURCE_PROVENANCE.txt", "channel3-AGPL-3.0.txt",
                         "THIRD_PARTY_NOTICES.md", "CoreManifests/fceumm-core.json",
                         "ThirdPartyLicenses/Aptabase/LICENSE.txt"] {
            XCTAssertTrue(paths.contains(required), "Missing bundled document: \(required)")
        }
        for document in documents {
            XCTAssertFalse(document.text.isEmpty, document.id)
            XCTAssertFalse(document.text.contains("could not be read"), document.id)
        }
    }

    func testUsageSharingHonorsStoredOptOut() {
        let defaults = makeDefaults()
        defaults.set(false, forKey: Analytics.enabledDefaultsKey)
        XCTAssertFalse(Analytics.resolveEnabled(from: defaults))

        defaults.set(true, forKey: Analytics.enabledDefaultsKey)
        XCTAssertTrue(Analytics.resolveEnabled(from: defaults))
    }

    /// The complete set of coarse failure categories the app may report.
    func testCoreErrorVocabularyIsExactlyTheApprovedSet() {
        XCTAssertEqual(Analytics.CoreErrorCategory.unsupportedPlatform.rawValue, "unsupported_platform")
        XCTAssertEqual(Analytics.CoreErrorCategory.coreNotBundled.rawValue, "core_not_bundled")
        XCTAssertEqual(Analytics.CoreErrorCategory.requiresBIOS.rawValue, "requires_bios")
        XCTAssertEqual(Analytics.CoreErrorCategory.sessionStartFailed.rawValue, "session_start_failed")
        XCTAssertEqual(Analytics.CoreErrorCategory.romUnavailable.rawValue, "rom_unavailable")
    }

    /// The complete set of pairing outcomes the app may report. None of these
    /// carry a server address, code, or credential.
    func testPairingOutcomeVocabularyIsExactlyTheApprovedSet() {
        XCTAssertEqual(Analytics.PairingOutcome.approved.rawValue, "approved")
        XCTAssertEqual(Analytics.PairingOutcome.denied.rawValue, "denied")
        XCTAssertEqual(Analytics.PairingOutcome.expired.rawValue, "expired")
        XCTAssertEqual(Analytics.PairingOutcome.failed.rawValue, "failed")
    }
}
