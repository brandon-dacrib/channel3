import Foundation
import Channel3API
import XCTest

/// Exercises the streaming transport against a stubbed `URLProtocol`, so the
/// file-writing contract `RomMServerClient` resumes on — append on 206, replace
/// otherwise, keep the bytes of a failed transfer, never write an error body —
/// is proven on the real `URLSession` delegate path rather than on a test
/// double of it.
final class URLSessionTransportTests: XCTestCase {
    private var destination: URL!

    override func setUp() {
        super.setUp()
        destination = FileManager.default.temporaryDirectory
            .appending(path: "transport-\(UUID().uuidString)", directoryHint: .notDirectory)
    }

    override func tearDown() {
        StubURLProtocol.script.set(nil)
        try? FileManager.default.removeItem(at: destination)
        super.tearDown()
    }

    private func makeTransport() -> URLSessionHTTPTransport {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSessionHTTPTransport(session: URLSession(configuration: configuration))
    }

    private var request: URLRequest {
        URLRequest(url: URL(string: "https://romm.example.com/api/roms/1/files/content/Example.sfc")!)
    }

    func testStreamsTheBodyToDiskAndReportsBytesAgainstTheTotal() async throws {
        StubURLProtocol.script.set(.respond(status: 200, headers: ["Content-Length": "8"], chunks: ["rom-", "data"]))
        let reported = ByteProgressRecorder()

        let (response, errorBody) = try await makeTransport().download(request, to: destination) { bytes, total in
            reported.record(bytes, total)
        }

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertNil(errorBody)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "rom-data")
        let values = reported.values
        XCTAssertEqual(values.last?.bytes, 8)
        XCTAssertTrue(values.allSatisfy { $0.total == 8 }, "\(values)")
        XCTAssertEqual(values.map(\.bytes), values.map(\.bytes).sorted(), "byte counts only ever grow")
    }

    func testAppendsAPartialContentResponseToTheExistingFile() async throws {
        try Data("rom-".utf8).write(to: destination)
        StubURLProtocol.script.set(.respond(
            status: 206,
            headers: ["Content-Range": "bytes 4-7/8", "Content-Length": "4"],
            chunks: ["da", "ta"]
        ))
        let reported = ByteProgressRecorder()

        let (response, errorBody) = try await makeTransport().download(request, to: destination) { bytes, total in
            reported.record(bytes, total)
        }

        XCTAssertEqual(response.statusCode, 206)
        XCTAssertNil(errorBody)
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "rom-data")
        // Progress is the whole file's position, not this response's.
        XCTAssertEqual(reported.values.last?.bytes, 8)
        XCTAssertEqual(reported.values.last?.total, 8)
    }

    func testAFullResponseReplacesWhateverTheFileHeld() async throws {
        try Data("stale partial".utf8).write(to: destination)
        StubURLProtocol.script.set(.respond(status: 200, headers: ["Content-Length": "5"], chunks: ["fresh"]))

        _ = try await makeTransport().download(request, to: destination) { _, _ in }

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "fresh")
    }

    func testKeepsTheBytesWrittenBeforeTheConnectionDropped() async throws {
        // CFNetwork holds a stubbed protocol's small chunks back until the load
        // finishes, and drops them if it fails instead; a chunk this size is
        // handed to the delegate at once, as a real socket's data would be.
        let delivered = String(repeating: "r", count: 200_000)
        StubURLProtocol.script.set(.fail(afterChunks: [delivered], error: URLError(.networkConnectionLost)))

        do {
            _ = try await makeTransport().download(request, to: destination) { _, _ in }
            XCTFail("Expected the dropped connection to throw")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .networkConnectionLost)
        }

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), delivered, "the partial file is what a Range request resumes from")
    }

    func testReturnsAnErrorBodyInMemoryAndLeavesTheFileAlone() async throws {
        try Data("keep".utf8).write(to: destination)
        StubURLProtocol.script.set(.respond(status: 404, headers: ["Content-Type": "application/json"], chunks: [#"{"detail":"ROM not found"}"#]))

        let (response, errorBody) = try await makeTransport().download(request, to: destination) { _, _ in
            XCTFail("an error body is not progress")
        }

        XCTAssertEqual(response.statusCode, 404)
        XCTAssertEqual(errorBody, Data(#"{"detail":"ROM not found"}"#.utf8))
        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "keep")
    }

    func testRejectsAPartialResponseThatDoesNotContinueTheFile() async throws {
        try Data("rom-".utf8).write(to: destination)
        StubURLProtocol.script.set(.respond(
            status: 206,
            headers: ["Content-Range": "bytes 2-7/8", "Content-Length": "6"],
            chunks: ["m-data"]
        ))

        do {
            _ = try await makeTransport().download(request, to: destination) { _, _ in }
            XCTFail("A 206 from the wrong offset cannot be spliced into a correct file")
        } catch let error as RomMServerError {
            XCTAssertEqual(error, .invalidResponse)
        }

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "rom-")
    }

    func testCancellationStopsTheTransferAndThrowsCancellation() async throws {
        StubURLProtocol.script.set(.stall)
        let transport = makeTransport()
        let destination = destination!
        let request = request

        let task = Task {
            _ = try await transport.download(request, to: destination) { _, _ in }
        }
        try await Task.sleep(for: .milliseconds(100))
        task.cancel()

        do {
            try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {
            // expected
        }
    }
}

/// Records `(bytes, total)` progress pairs from whatever queue they arrive on.
private final class ByteProgressRecorder: @unchecked Sendable {
    struct Report: Equatable { let bytes: Int64; let total: Int64? }
    private let lock = NSLock()
    private var storage: [Report] = []

    func record(_ bytes: Int64, _ total: Int64?) {
        lock.withLock { storage.append(Report(bytes: bytes, total: total)) }
    }

    var values: [Report] { lock.withLock { storage } }
}

/// Plays one scripted HTTP exchange for every request in the session.
final class StubURLProtocol: URLProtocol {
    enum Script: Sendable {
        case respond(status: Int, headers: [String: String], chunks: [String])
        case fail(afterChunks: [String], error: URLError)
        /// Sends headers and then nothing, until the task is cancelled.
        case stall
    }

    final class ScriptBox: @unchecked Sendable {
        private let lock = NSLock()
        private var script: Script?
        func set(_ script: Script?) { lock.withLock { self.script = script } }
        func get() -> Script? { lock.withLock { script } }
    }

    static let script = ScriptBox()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client, let url = request.url, let script = Self.script.get() else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        switch script {
        case let .respond(status, headers, chunks):
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            for chunk in chunks { client.urlProtocol(self, didLoad: Data(chunk.utf8)) }
            client.urlProtocolDidFinishLoading(self)
        case let .fail(chunks, error):
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            for chunk in chunks { client.urlProtocol(self, didLoad: Data(chunk.utf8)) }
            // A real connection drops some time after its last packet. Failing
            // in the same turn as the data would let URLSession discard the
            // undelivered chunk, which is not what the transport is being
            // tested against.
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(100)) {
                client.urlProtocol(self, didFailWithError: error)
            }
        case .stall:
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
    }

    override func stopLoading() {}
}
