import Foundation
import Channel3API
import Channel3Domain
import XCTest

/// Covers how the app decides a paired RomM is new enough for an optional
/// feature, and the request shapes that decision unlocks.
///
/// RomM publishes no API version (rommapp/romm#4169), so the heartbeat's
/// release string is the whole signal. These tests pin the parsing rules and,
/// just as importantly, pin that an older or unreadable server is sent nothing
/// new.
final class RomMServerCapabilityTests: XCTestCase {
    /// Fixed, known-good test origin. A throw here would be a broken literal
    /// rather than a condition under test.
    private var origin: ServerOrigin { get throws { try ServerOrigin("https://romm.example.com") } }
    private let gameBody = #"""
    {"id":42,"name":"Zelda","fs_name_no_tags":"Zelda","platform_display_name":"Game Boy",
     "platform_slug":"gb","files":[{"id":7,"file_name":"Zelda.gb","is_top_level":true}]}
    """#

    // MARK: - Reading the version RomM reports

    func testParsesTheVersionFormsRomMAndItsImagesReport() {
        XCTAssertEqual(RomMServerVersion(parsing: "5.1.0"), RomMServerVersion(major: 5, minor: 1, patch: 0))
        XCTAssertEqual(RomMServerVersion(parsing: "v5.2.0"), RomMServerVersion(major: 5, minor: 2, patch: 0))
        XCTAssertEqual(RomMServerVersion(parsing: "5.2"), RomMServerVersion(major: 5, minor: 2, patch: 0))
        XCTAssertEqual(RomMServerVersion(parsing: "5"), RomMServerVersion(major: 5, minor: 0, patch: 0))
        XCTAssertEqual(RomMServerVersion(parsing: "5.2.0.dev0"), RomMServerVersion(major: 5, minor: 2, patch: 0))
        XCTAssertEqual(RomMServerVersion(parsing: "5.10.3")?.description, "5.10.3")
    }

    func testRejectsAVersionWithoutANumericMajor() {
        XCTAssertNil(RomMServerVersion(parsing: "latest"))
        XCTAssertNil(RomMServerVersion(parsing: ""))
        XCTAssertNil(RomMServerVersion(parsing: "unknown"))
    }

    /// Strict semver sorts a pre-release below its release. That is the wrong
    /// answer here: `5.2.0-rc.1` ships the 5.2 endpoints, and ranking it under
    /// 5.2.0 would withhold capabilities the server actually has.
    func testAPreReleaseRanksWithItsRelease() {
        XCTAssertEqual(RomMServerVersion(parsing: "5.2.0-rc.1"), RomMServerVersion(major: 5, minor: 2))
        XCTAssertEqual(RomMServerVersion(parsing: "5.2.0+build.9"), RomMServerVersion(major: 5, minor: 2))
    }

    func testOrdersVersionsByEveryComponentNotLexically() {
        XCTAssertLessThan(RomMServerVersion(major: 5, minor: 1, patch: 9), RomMServerVersion(major: 5, minor: 2))
        // "5.10" sorts before "5.2" as text, and after it as a version.
        XCTAssertLessThan(RomMServerVersion(major: 5, minor: 2), RomMServerVersion(major: 5, minor: 10))
        XCTAssertLessThan(RomMServerVersion(major: 5, minor: 2, patch: 0), RomMServerVersion(major: 5, minor: 2, patch: 1))
        XCTAssertLessThan(RomMServerVersion(major: 5, minor: 99), RomMServerVersion(major: 6))
    }

    // MARK: - Gating

    func testEveryCapabilityIsWithheldFromAServerBelowItsFirstRelease() throws {
        let heartbeat = RomMHeartbeat(origin: try origin, version: "5.1.0", setupRequired: false)
        for capability in RomMServerCapability.allCases {
            XCTAssertFalse(heartbeat.supports(capability), "\(capability) must not be offered to RomM 5.1")
        }
    }

    func testCapabilitiesAreOfferedFromTheirFirstReleaseOnward() throws {
        for version in ["5.2.0", "5.2.1", "5.3.0", "v5.2.0-rc.1"] {
            let heartbeat = RomMHeartbeat(origin: try origin, version: version, setupRequired: false)
            for capability in RomMServerCapability.allCases {
                XCTAssertTrue(heartbeat.supports(capability), "\(capability) should be offered to RomM \(version)")
            }
        }
    }

    /// An unreadable version must fail closed. The app has no safe way to probe
    /// instead: RomM 5.1 answers `GET /roms/random` with 422, not 404, because
    /// `random` falls through to `/roms/{rom_id}` and fails integer validation.
    func testAnUnreadableVersionSupportsNothing() throws {
        let heartbeat = RomMHeartbeat(origin: try origin, version: "latest", setupRequired: false)
        XCTAssertNil(heartbeat.serverVersion)
        for capability in RomMServerCapability.allCases {
            XCTAssertFalse(heartbeat.supports(capability))
        }
    }

    // MARK: - Requests the gate unlocks

    func testTheMatchCountIsRequestedByDefault() async throws {
        let transport = StubCapabilityTransport(body: #"{"items":[],"total":0,"limit":40,"offset":0}"#)
        let client = RomMServerClient(transport: transport)

        _ = try await client.games(origin: try origin, accessToken: "secret", query: RomMGameQuery())

        let query = await transport.lastQueryItems
        XCTAssertFalse(
            query.contains { $0.name == "with_total" },
            "A pre-5.2 server must not be sent a parameter it does not know."
        )
    }

    func testSkippingTheMatchCountAsksTheServerToOmitIt() async throws {
        let transport = StubCapabilityTransport(body: #"{"items":[],"limit":500,"offset":0}"#)
        let client = RomMServerClient(transport: transport)

        let page = try await client.games(
            origin: try origin,
            accessToken: "secret",
            query: RomMGameQuery(limit: 500, includeTotal: false)
        )

        let query = await transport.lastQueryItems
        XCTAssertEqual(query.first { $0.name == "with_total" }?.value, "false")
        XCTAssertNil(page.total, "A skipped count must read as unknown, not as zero.")
    }

    func testAPageDecodesWhenTheServerSendsANullTotal() throws {
        let body = Data(#"{"items":[],"total":null,"limit":40,"offset":0}"#.utf8)
        let page = try JSONDecoder().decode(RomMGamePage.self, from: body)
        XCTAssertNil(page.total)
        XCTAssertEqual(page.limit, 40)
    }

    func testARandomPickReturnsNothingForAnEmptyScope() async throws {
        // RomM answers an empty scope with HTTP 200 and a literal `null`, which
        // is a result rather than a failure.
        let transport = StubCapabilityTransport(body: "null")
        let client = RomMServerClient(transport: transport)

        let game = try await client.randomGame(origin: try origin, accessToken: "secret")

        XCTAssertNil(game)
        let url = await transport.lastRequest?.url?.absoluteString
        XCTAssertEqual(url, "https://romm.example.com/api/roms/random")
    }

    func testARandomPickCanBeScopedToPlatforms() async throws {
        let transport = StubCapabilityTransport(body: gameBody)
        let client = RomMServerClient(transport: transport)

        let game = try await client.randomGame(
            origin: try origin,
            accessToken: "secret",
            platformIDs: [3, 9],
            collectionID: 4
        )

        XCTAssertEqual(game?.id, 42)
        let query = await transport.lastQueryItems
        XCTAssertEqual(query.filter { $0.name == "platform_ids" }.compactMap(\.value), ["3", "9"])
        XCTAssertEqual(query.first { $0.name == "collection_id" }?.value, "4")
    }

    /// The random endpoint carries no `with_files` parameter, so a pick arrives
    /// without the file records the launch path needs and the id has to be
    /// re-read through the detailed record.
    func testTheDetailedRecordSuppliesTheFilesARandomPickLacks() async throws {
        let transport = StubCapabilityTransport(body: gameBody)
        let client = RomMServerClient(transport: transport)

        let game = try await client.game(origin: try origin, accessToken: "secret", id: 42)

        let url = await transport.lastRequest?.url?.absoluteString
        XCTAssertEqual(url, "https://romm.example.com/api/roms/42")
        XCTAssertEqual(game.launchFile?.fileName, "Zelda.gb")
    }
}

private actor StubCapabilityTransport: HTTPTransport {
    private let statusCode: Int
    private let body: Data
    private(set) var lastRequest: URLRequest?

    init(statusCode: Int = 200, body: String) {
        self.statusCode = statusCode
        self.body = Data(body.utf8)
    }

    var lastQueryItems: [URLQueryItem] {
        guard let url = lastRequest?.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return components.queryItems ?? []
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lastRequest = request
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        return (body, response)
    }
}
