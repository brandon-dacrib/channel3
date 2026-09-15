import Foundation
@testable import Channel3
import XCTest

/// Locks the product identity established by the September 14, 2026 renames
/// (romm5 -> Bezel -> Channel 3; the first two names were both abandoned over
/// trademark conflicts). These are not cosmetic strings: the bundle identifier
/// is permanently fixed once an App Store Connect record ships, and the display
/// name and local-network purpose string are what a user and App Review read.
/// A silent revert to a former name is exactly the regression this catches —
/// see `docs/legal/trademark.md`.
final class BrandIdentityTests: XCTestCase {
    /// Resolved from a type in the app target so this reads the app bundle
    /// rather than the test bundle.
    private var appBundle: Bundle { Bundle(for: KeychainCredentialStore.self) }

    func testBundleIdentifierIsTheChannel3ReverseDNS() throws {
        let identifier = try XCTUnwrap(appBundle.bundleIdentifier)
        XCTAssertEqual(
            identifier, "games.channel3.atv",
            "The bundle identifier is permanent once the App Store record ships."
        )
    }

    func testDisplayNameIsChannel3() {
        XCTAssertEqual(
            appBundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
            "Channel 3"
        )
    }

    func testNoUserFacingIdentityStillCarriesAFormerName() {
        let keys = ["CFBundleDisplayName", "CFBundleName", "NSLocalNetworkUsageDescription"]
        for key in keys {
            let value = (appBundle.object(forInfoDictionaryKey: key) as? String ?? "").lowercased()
            for formerName in ["romm5", "bezel"] {
                XCTAssertFalse(
                    value.contains(formerName),
                    "Former product name '\(formerName)' leaked back into \(key): \(value)"
                )
            }
        }
    }
}
