import EmulatorKit
import Foundation
import Testing

@MainActor
@Test func libretroSessionRequiresAnAppBundledCore() {
    #expect(throws: LibretroSessionError.missingBundledCore(.gambatte)) {
        _ = try LibretroSession(
            core: .gambatte,
            romURL: URL(filePath: "/tmp/test.gb"),
            systemDirectoryURL: URL(filePath: "/tmp"),
            bundle: Bundle(for: BundleMarker.self)
        )
    }
}

private final class BundleMarker {}
