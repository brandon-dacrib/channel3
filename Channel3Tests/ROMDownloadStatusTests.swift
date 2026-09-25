import Foundation
@testable import Channel3
import Channel3API
import XCTest

/// Locks down what the detail screen's download bar says while a transfer is
/// slow, quiet, or resuming. App Review photographed a bar that sat still
/// through a relay dropout; these tests fail if the label ever again claims
/// "Downloading" while no byte has arrived for five seconds, or hides that a
/// resumed attempt is under way.
final class ROMDownloadStatusTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000)

    func testAQuietConnectionIsNamedAfterFiveSeconds() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 1_000, totalBytes: 10_000), at: start + 1)

        XCTAssertFalse(status.refreshStall(at: start + 5.9))
        XCTAssertEqual(status.title, "Downloading")
        XCTAssertTrue(status.refreshStall(at: start + 6), "five seconds after the last byte")
        XCTAssertEqual(status.title, "Waiting for the server…")
        XCTAssertFalse(status.refreshStall(at: start + 7), "no change means no redraw")
    }

    func testNewBytesClearTheStall() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 1_000, totalBytes: 10_000), at: start + 1)
        status.refreshStall(at: start + 30)
        XCTAssertTrue(status.isStalled)

        status.observe(RomMDownloadProgress(bytesReceived: 1_500, totalBytes: 10_000), at: start + 31)

        XCTAssertFalse(status.isStalled)
        XCTAssertEqual(status.title, "Downloading")
        XCTAssertFalse(status.refreshStall(at: start + 32))
    }

    func testARetryIsNamedWhileQuietAndWhileFlowing() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 1_000, totalBytes: 10_000), at: start + 1)
        status.refreshStall(at: start + 30)

        // The client announces attempt 2 before its first byte: same count, new attempt.
        status.observe(RomMDownloadProgress(bytesReceived: 1_000, totalBytes: 10_000, attempt: 2), at: start + 40)
        XCTAssertTrue(status.isStalled, "an announcement is not a byte")
        XCTAssertEqual(status.title, "Connection dropped — retrying (attempt 2)…")

        status.observe(RomMDownloadProgress(bytesReceived: 2_000, totalBytes: 10_000, attempt: 2), at: start + 41)
        XCTAssertEqual(status.title, "Downloading (resumed)")
    }

    func testDetailShowsBytesOfTotalAndPercent() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 3_200_000, totalBytes: 8_400_000), at: start)

        XCTAssertEqual(status.detail, "3.2 MB of 8.4 MB · 38%")
        XCTAssertEqual(status.fraction ?? 0, 3_200_000 / 8_400_000, accuracy: 0.0001)
    }

    func testDetailShowsOnlyBytesWhileTheTotalIsUnknown() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 3_200_000, totalBytes: nil), at: start)

        XCTAssertEqual(status.detail, "3.2 MB")
        XCTAssertNil(status.fraction, "an unknown total draws an indeterminate bar")
    }

    func testOnlyChangesTheUserCouldSeeCountAsChanges() {
        var status = ROMDownloadStatus(at: start)
        status.observe(RomMDownloadProgress(bytesReceived: 1_000, totalBytes: 1_000_000), at: start)
        var next = status
        next.observe(RomMDownloadProgress(bytesReceived: 1_001, totalBytes: 1_000_000), at: start + 0.01)
        XCTAssertFalse(next.differsVisibly(from: status), "one more byte reads the same")

        next.observe(RomMDownloadProgress(bytesReceived: 20_000, totalBytes: 1_000_000), at: start + 0.02)
        XCTAssertTrue(next.differsVisibly(from: status))
    }
}
