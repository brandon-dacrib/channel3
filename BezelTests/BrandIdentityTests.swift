import Foundation
@testable import Bezel
import XCTest

/// Locks the product identity established by the September 14, 2026 rename from
/// romm5 to Bezel. These are not cosmetic strings: the bundle identifier is
/// permanently fixed once an App Store Connect record ships, and the display
/// name and local-network purpose string are what a user and App Review read.
/// A silent revert to romm-derived branding is exactly the regression this
/// catches — see `docs/legal/trademark.md`.
final class BrandIdentityTests: XCTestCase {
    /// Resolved from a type in the app target so this reads the app bundle
    /// rather than the test bundle.
    private var appBundle: Bundle { Bundle(for: KeychainCredentialStore.self) }

    func testBundleIdentifierIsTheBezelReverseDNS() throws {
        let identifier = try XCTUnwrap(appBundle.bundleIdentifier)
        XCTAssertEqual(
            identifier, "tv.bezel.atv",
            "The bundle identifier is permanent once the App Store record ships."
        )
    }

    func testDisplayNameIsBezel() {
        XCTAssertEqual(
            appBundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
            "Bezel"
        )
    }

    func testNoUserFacingIdentityStillCarriesTheOldName() {
        let keys = ["CFBundleDisplayName", "CFBundleName", "NSLocalNetworkUsageDescription"]
        for key in keys {
            let value = appBundle.object(forInfoDictionaryKey: key) as? String ?? ""
            XCTAssertFalse(
                value.lowercased().contains("romm5"),
                "Old product name leaked back into \(key): \(value)"
            )
        }
    }
}
