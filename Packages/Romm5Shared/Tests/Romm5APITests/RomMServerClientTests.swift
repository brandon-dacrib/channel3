import Foundation
import Romm5API
import Romm5Domain
import XCTest

final class RomMServerClientTests: XCTestCase {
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
