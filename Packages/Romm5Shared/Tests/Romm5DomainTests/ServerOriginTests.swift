import Romm5Domain
import XCTest

final class ServerOriginTests: XCTestCase {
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
