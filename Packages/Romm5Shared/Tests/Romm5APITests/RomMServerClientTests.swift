import Foundation
import Romm5API
import Romm5Domain
import XCTest

final class RomMServerClientTests: XCTestCase {
    func testStartsRomM5DeviceAuthorization() async throws {
        let transport = StubTransport(statusCode: 201, body: """
        {
          "device_code":"secret-device-code",
          "user_code":"ABCD1234",
          "verification_path":"/pair/device",
          "verification_path_complete":"/pair/device?user_code=ABCD1234",
          "expires_in":600,
          "interval":5
        }
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://example.com/romm")

        let authorization = try await client.beginDeviceAuthorization(
            origin: origin,
            clientDeviceIdentifier: "install-id",
            name: "romm5 on Apple TV",
            client: "romm5",
            platform: "tvOS",
            clientVersion: "1.0",
            requestedScopes: ["roms.read", "platforms.read"]
        )

        XCTAssertEqual(authorization.userCode, "ABCD1234")
        XCTAssertEqual(authorization.interval, 5)
        XCTAssertEqual(
            authorization.verificationURLComplete.absoluteString,
            "https://example.com/romm/pair/device?user_code=ABCD1234"
        )
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://example.com/romm/api/auth/device/init")
        XCTAssertEqual(request?.httpMethod, "POST")
        let body = try XCTUnwrap(request?.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["client_device_identifier"] as? String, "install-id")
        XCTAssertEqual(json["requested_scopes"] as? [String], ["roms.read", "platforms.read"])
    }

    func testDecodesApprovedDeviceAuthorizationPoll() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {
          "access_token":"rmm_secret",
          "device_id":"device-uuid",
          "scopes":["roms.read"],
          "expires_at":null
        }
        """)
        let client = RomMServerClient(transport: transport)

        let result = try await client.pollDeviceAuthorization(
            origin: ServerOrigin("https://romm.example.com"),
            deviceCode: "secret-device-code"
        )

        XCTAssertEqual(
            result,
            .approved(
                RomMAuthenticatedSession(
                    accessToken: "rmm_secret",
                    deviceID: "device-uuid",
                    scopes: ["roms.read"],
                    expiresAt: nil
                )
            )
        )
    }

    func testMapsPendingAndSlowDownPollErrors() async throws {
        let pending = RomMServerClient(
            transport: StubTransport(statusCode: 400, body: #"{"detail":"authorization_pending"}"#)
        )
        let slowDown = RomMServerClient(
            transport: StubTransport(statusCode: 400, body: #"{"detail":"slow_down"}"#)
        )
        let origin = try ServerOrigin("https://romm.example.com")

        let pendingResult = try await pending.pollDeviceAuthorization(origin: origin, deviceCode: "code")
        let slowDownResult = try await slowDown.pollDeviceAuthorization(origin: origin, deviceCode: "code")

        XCTAssertEqual(pendingResult, .pending)
        XCTAssertEqual(slowDownResult, .slowDown)
    }

    func testFetchesAndDecodesLibraryGamesWithBearerToken() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {
          "items":[{
            "id":42,
            "name":"Super Example",
            "fs_name_no_tags":"Super Example.sfc",
            "platform_display_name":"Super Nintendo",
            "platform_slug":"snes",
            "summary":"A fixture.",
            "path_cover_large":"/assets/cover.png",
            "created_at":"2026-07-16T00:00:00Z",
            "files":[{"id":43,"file_name":"Super Example.sfc","is_top_level":true}],
            "rom_user":{"favorite":true,"last_played":"2026-07-15T00:00:00Z"}
          }],
          "total":1,
          "limit":40,
          "offset":0
        }
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://romm.example.com")

        let page = try await client.games(
            origin: origin,
            accessToken: "rmm_token",
            query: RomMGameQuery(searchTerm: "example")
        )

        XCTAssertEqual(page.items.first?.displayName, "Super Example")
        XCTAssertEqual(page.items.first?.favorite, true)
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertTrue(request?.url?.absoluteString.contains("search_term=example") == true)
        XCTAssertTrue(request?.url?.absoluteString.contains("with_files=true") == true)
    }

    func testUsesRomMPlatformDisplayNameAndLogo() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        [{
          "id":7,
          "slug":"snes",
          "fs_slug":"super-nintendo",
          "name":"Super Nintendo Entertainment System",
          "display_name":"Super Nintendo",
          "custom_name":"SNES",
          "rom_count":12,
          "url_logo":"/assets/platforms/snes/logo.png"
        }]
        """)
        let client = RomMServerClient(transport: transport)

        let platforms = try await client.platforms(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token"
        )

        XCTAssertEqual(platforms.first?.displayName, "Super Nintendo")
        XCTAssertEqual(platforms.first?.fsSlug, "super-nintendo")
        XCTAssertEqual(platforms.first?.logoPath, "/assets/platforms/snes/logo.png")
    }

    func testDownloadsAnAbsolutePlatformLogoFromTheAPIValue() async throws {
        let transport = StubTransport(statusCode: 200, body: "icon-data")
        let client = RomMServerClient(transport: transport)

        let data = try await client.artwork(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            path: "https://cdn.example.com/platforms/genesis.ico"
        )

        XCTAssertEqual(data, Data("icon-data".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://cdn.example.com/platforms/genesis.ico")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
    }

    func testDownloadsRomFileUsingAnEscapedSinglePathComponent() async throws {
        let transport = StubTransport(statusCode: 200, body: "rom-data")
        let client = RomMServerClient(transport: transport)
        let game = try JSONDecoder().decode(RomMGame.self, from: Data("""
        {
          "id":42,
          "fs_name_no_tags":"Super / Example.sfc",
            "platform_display_name":"Super Nintendo",
            "platform_slug":"snes",
            "created_at":"2026-07-16T00:00:00Z",
            "files":[
              {"id":41,"file_name":"Read Me.txt","is_top_level":false},
              {"id":84,"file_name":"Super / Example.sfc","is_top_level":true}
            ]
        }
        """.utf8))

        let data = try await client.romFile(
            origin: ServerOrigin("https://romm.example.com"),
            accessToken: "rmm_token",
            game: game
        )

        XCTAssertEqual(data, Data("rom-data".utf8))
        let request = await transport.lastRequest
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), "Bearer rmm_token")
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/roms/84/files/content/Super%20%2F%20Example.sfc")
    }

    func testValidatesRomM5Heartbeat() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"SYSTEM":{"VERSION":"5.0.0","SHOW_SETUP_WIZARD":false},"EXTRA":{"future":true}}
        """)
        let client = RomMServerClient(transport: transport)
        let origin = try ServerOrigin("https://romm.example.com")

        let heartbeat = try await client.validate(origin: origin)

        XCTAssertEqual(heartbeat.version, "5.0.0")
        XCTAssertFalse(heartbeat.setupRequired)
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.absoluteString, "https://romm.example.com/api/heartbeat")
        XCTAssertEqual(request?.value(forHTTPHeaderField: "Authorization"), nil)
    }

    func testRejectsPreFiveServer() async throws {
        let transport = StubTransport(statusCode: 200, body: """
        {"SYSTEM":{"VERSION":"4.9.0","SHOW_SETUP_WIZARD":false}}
        """)
        let client = RomMServerClient(transport: transport)

        do {
            _ = try await client.validate(origin: ServerOrigin("https://romm.example.com"))
            XCTFail("Expected an unsupported-version error")
        } catch {
            XCTAssertEqual(error as? RomMServerError, .unsupportedVersion("4.9.0"))
        }
    }

    func testRejectsNonHeartbeatJSON() async throws {
        let client = RomMServerClient(transport: StubTransport(statusCode: 200, body: "{}"))

        do {
            _ = try await client.validate(origin: ServerOrigin("https://romm.example.com"))
            XCTFail("Expected a non-RomM error")
        } catch {
            XCTAssertEqual(error as? RomMServerError, .notRomM)
        }
    }

    func testDiscoveryFindsRommLocalOnTheDocumentedContainerPort() async throws {
        let expected = try ServerOrigin("http://romm.local:8080")
        let validator = StubValidator(validOrigin: expected)
        let candidates = RomMServerDiscovery.candidates(searchDomains: [])
        let discovery = RomMServerDiscovery(
            validator: validator,
            candidates: candidates
        )

        let heartbeat = await discovery.discover()

        XCTAssertEqual(heartbeat?.origin, expected)
        XCTAssertEqual(heartbeat?.version, "5.0.0")
        let attempted = await validator.attemptedOrigins
        XCTAssertEqual(Set(attempted), Set(candidates))
    }

    func testDiscoveryReturnsNilWhenCandidatesAreNotRomM() async {
        let discovery = RomMServerDiscovery(validator: StubValidator(validOrigin: nil))

        let heartbeat = await discovery.discover()

        XCTAssertNil(heartbeat)
    }

    func testDiscoveryExpandsRommUsingDHCPSearchDomains() throws {
        let candidates = RomMServerDiscovery.candidates(
            searchDomains: ["dacrib.net", "example.internal."]
        )

        XCTAssertEqual(candidates.first, try ServerOrigin("https://romm.dacrib.net"))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm.example.internal")))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm.local")))
        XCTAssertTrue(candidates.contains(try ServerOrigin("https://romm")))
    }
}

private actor StubValidator: RomMServerValidating {
    private let validOrigin: ServerOrigin?
    private(set) var attemptedOrigins: [ServerOrigin] = []

    init(validOrigin: ServerOrigin?) {
        self.validOrigin = validOrigin
    }

    func validate(origin: ServerOrigin) async throws -> RomMHeartbeat {
        attemptedOrigins.append(origin)
        guard origin == validOrigin else { throw RomMServerError.notRomM }
        return RomMHeartbeat(origin: origin, version: "5.0.0", setupRequired: false)
    }
}

private actor StubTransport: HTTPTransport {
    private let statusCode: Int
    private let body: Data
    private(set) var lastRequest: URLRequest?

    init(statusCode: Int, body: String) {
        self.statusCode = statusCode
        self.body = Data(body.utf8)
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
