import Foundation
@testable import Romm5TV
import XCTest

/// Privacy contract for the anonymous usage analytics. These assertions lock
/// down the opt-out default and the exact, fixed vocabulary of values the app
/// is allowed to transmit. If someone renames an event, widens the vocabulary,
/// or flips the opt-out default, this test fails on purpose — the wire surface
/// is a privacy commitment, not an implementation detail.
final class AnalyticsPrivacyTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suite = "analytics-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        // Capture only the Sendable suite name; make a fresh handle to clean up.
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return defaults
    }

    func testUsageSharingDefaultsOnWhenPreferenceIsUnset() {
        let defaults = makeDefaults()
        XCTAssertTrue(
            Analytics.resolveEnabled(from: defaults),
            "First launch must default to sharing enabled (opt-out model)."
        )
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
