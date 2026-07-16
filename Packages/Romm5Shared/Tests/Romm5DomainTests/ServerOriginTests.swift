import Romm5Domain
import XCTest

final class ServerOriginTests: XCTestCase {
    func testBuildsAPIAndWebURLsUnderAConfiguredPathPrefix() throws {
        let origin = try ServerOrigin("https://example.com/romm")

        XCTAssertEqual(
            origin.apiURL(path: "/auth/device/init").absoluteString,
            "https://example.com/romm/api/auth/device/init"
        )
        XCTAssertEqual(
            origin.webURL(path: "/pair/device?user_code=ABCD-1234").absoluteString,
            "https://example.com/romm/pair/device?user_code=ABCD-1234"
        )
    }

    func testBuildsWebURLWhenServerPathIncludesAnUnescapedQuery() throws {
        let origin = try ServerOrigin("https://example.com/romm")

        XCTAssertEqual(
            origin.webURL(path: "/assets/cover?name=Super Mario &size=large").absoluteString,
            "https://example.com/romm/assets/cover?name=Super%20Mario%20&size=large"
        )
    }

    func testAddsHTTPSAndNormalizesAPIPath() throws {
        let origin = try ServerOrigin(" RomM.Example.com/api/ ")

        XCTAssertEqual(origin.description, "https://romm.example.com")
        XCTAssertEqual(origin.heartbeatURL.absoluteString, "https://romm.example.com/api/heartbeat")
        XCTAssertTrue(origin.isSecure)
    }

    func testPreservesReverseProxyPathAndPort() throws {
        let origin = try ServerOrigin("http://romm.local:3000/games/")

        XCTAssertEqual(origin.description, "http://romm.local:3000/games")
        XCTAssertEqual(origin.heartbeatURL.absoluteString, "http://romm.local:3000/games/api/heartbeat")
        XCTAssertFalse(origin.isSecure)
    }

    func testRejectsCredentialsAndQueries() {
        XCTAssertThrowsError(try ServerOrigin("https://user:password@romm.example.com"))
        XCTAssertThrowsError(try ServerOrigin("https://romm.example.com?token=secret"))
    }
}
