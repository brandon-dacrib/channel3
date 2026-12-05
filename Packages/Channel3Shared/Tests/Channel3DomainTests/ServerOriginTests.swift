import Channel3Domain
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

    func testBareLocalAddressTriesPlainHTTPFirstThenHTTPS() throws {
        let candidates = try ServerOrigin.candidates(for: "192.168.7.243:8090")

        XCTAssertEqual(
            candidates.map(\.description),
            ["http://192.168.7.243:8090", "https://192.168.7.243:8090"]
        )
    }

    func testBareLocalHostAlsoProbesTheDefaultContainerPort() throws {
        let candidates = try ServerOrigin.candidates(for: "romm.local")

        XCTAssertEqual(
            candidates.map(\.description),
            ["http://romm.local", "https://romm.local", "http://romm.local:8080"]
        )
    }

    func testBarePublicNameTriesHTTPSFirstAndKeepsHTTPAsAFallback() throws {
        let candidates = try ServerOrigin.candidates(for: "romm.example.com")

        XCTAssertEqual(
            candidates.map(\.description),
            ["https://romm.example.com", "http://romm.example.com"]
        )
    }

    func testAnExplicitSchemeIsNeverDowngraded() throws {
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "https://romm.example.com").map(\.description),
            ["https://romm.example.com"]
        )
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "https://192.168.7.243:8090").map(\.description),
            ["https://192.168.7.243:8090"]
        )
    }

    /// App Transport Security blocks plain HTTP to a public name, so an
    /// explicit `http://` there keeps HTTPS as a fallback instead of making
    /// the user retype the address. Local hosts and explicit ports are left
    /// exactly as typed.
    func testExplicitHTTPToAPublicNameFallsBackToHTTPS() throws {
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "http://review.channel3.games").map(\.description),
            ["http://review.channel3.games", "https://review.channel3.games"]
        )
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "http://romm.example.com:8080").map(\.description),
            ["http://romm.example.com:8080"]
        )
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "http://192.168.7.243").map(\.description),
            ["http://192.168.7.243"]
        )
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "http://romm.local").map(\.description),
            ["http://romm.local"]
        )
    }

    /// November 2, 2026 App Review rejection follow-up: slips a TV keyboard or
    /// dictation produces must not turn a correct address into a failure.
    func testIgnoresATrailingDotAndWhitespaceAnywhereInTheAddress() throws {
        XCTAssertEqual(try ServerOrigin("review.channel3.games.").description, "https://review.channel3.games")
        XCTAssertEqual(try ServerOrigin("https://review.channel3.games./").description, "https://review.channel3.games")
        XCTAssertEqual(try ServerOrigin("romm.example.com.:8443").description, "https://romm.example.com:8443")
        XCTAssertEqual(try ServerOrigin("review. channel3 .games").description, "https://review.channel3.games")
        XCTAssertEqual(try ServerOrigin(" Review.Channel3.Games\n").description, "https://review.channel3.games")
        XCTAssertEqual(
            try ServerOrigin.candidates(for: "review. channel3.games.").map(\.description),
            ["https://review.channel3.games", "http://review.channel3.games"]
        )
        XCTAssertThrowsError(try ServerOrigin(".")) { error in
            XCTAssertEqual(error as? ServerOriginError, .missingHost)
        }
    }

    func testCandidatesReportWhyAnUnusableAddressCannotBeTried() {
        XCTAssertThrowsError(try ServerOrigin.candidates(for: "  ")) { error in
            XCTAssertEqual(error as? ServerOriginError, .empty)
        }
        XCTAssertThrowsError(try ServerOrigin.candidates(for: "user:password@romm.example.com")) { error in
            XCTAssertEqual(error as? ServerOriginError, .credentialsNotAllowed)
        }
    }

    func testClassifiesLocalNetworkHostsAndNamesTheAddressWithoutItsScheme() throws {
        XCTAssertTrue(try ServerOrigin("http://192.168.7.243:8090").isLocalNetworkHost)
        XCTAssertTrue(try ServerOrigin("https://romm.local").isLocalNetworkHost)
        XCTAssertTrue(try ServerOrigin("http://romm").isLocalNetworkHost)
        XCTAssertTrue(try ServerOrigin("http://localhost:8080").isLocalNetworkHost)
        XCTAssertFalse(try ServerOrigin("https://romm.example.com").isLocalNetworkHost)

        XCTAssertEqual(try ServerOrigin("http://192.168.7.243:8090").displayAddress, "192.168.7.243:8090")
        XCTAssertEqual(try ServerOrigin("https://example.com/romm").displayAddress, "example.com/romm")
    }

    func testRejectsCredentialsAndQueries() {
        XCTAssertThrowsError(try ServerOrigin("https://user:password@romm.example.com"))
        XCTAssertThrowsError(try ServerOrigin("https://romm.example.com?token=secret"))
    }
}
