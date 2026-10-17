import Darwin
@testable import EmulatorKit
import Foundation
import TestLibretroCore
import Testing

/// Drives the real host and session against the fixture core, with a fake
/// audio output in place of the player, to prove the session reads the core's
/// timing and holds the queue under the governor's ceiling.
@MainActor
struct SessionAudioTimingTests {
    /// Stands in for `LibretroAudioPlayer`: records what it was handed and
    /// lets the test set how much the "hardware" has left unplayed.
    final class FakeAudioOutput: LibretroAudioOutput {
        let sampleRate: Double
        var queuedFrames = 0
        var scheduled: [Int] = []
        var suspendCount = 0
        var resumeCount = 0
        init(sampleRate: Double) { self.sampleRate = sampleRate }
        func schedule(interleavedStereoSamples samples: [Int16], frames: Int) {
            precondition(samples.count == frames * 2, "chunk and frame count disagree")
            scheduled.append(frames)
            queuedFrames += frames
        }
        func suspend() { suspendCount += 1; queuedFrames = 0 }
        func resume() { resumeCount += 1 }
    }

    private static func fixtureCoreURL() throws -> URL {
        let marker = unsafeBitCast(
            channel3_test_core_marker as (@convention(c) () -> Void),
            to: UnsafeRawPointer.self
        )
        var info = Dl_info()
        try #require(dladdr(marker, &info) != 0)
        return URL(filePath: String(cString: info.dli_fname))
    }

    private static func makeROM() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "channel3-audio-\(UUID().uuidString).bin")
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: url)
        return url
    }

    private func makeSession() throws -> (LibretroSession, FakeAudioOutput) {
        let romURL = try Self.makeROM()
        defer { try? FileManager.default.removeItem(at: romURL) }
        var output: FakeAudioOutput?
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: romURL,
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            makeAudioOutput: { rate in
                let made = FakeAudioOutput(sampleRate: rate)
                output = made
                return made
            }
        )
        return (session, try #require(output))
    }

    @Test func theSessionReportsTheCoresDeclaredTiming() throws {
        let (session, output) = try makeSession()
        // The fixture declares 50 Hz precisely so this cannot pass on a
        // hard-coded 60.
        #expect(session.framesPerSecond == 50)
        #expect(session.audioSampleRate == 48_000)
        #expect(output.sampleRate == 48_000)
        session.step()
        #expect(session.framesPerSecond == 50)
    }

    @Test func eachStepSchedulesTheCoresAudioWhileTheQueueIsShallow() throws {
        let (session, output) = try makeSession()
        session.step()
        session.step()
        #expect(output.scheduled == [960, 960])
        #expect(session.audioFramesScheduled == 1_920)
        #expect(session.audioFramesDropped == 0)
        #expect(session.audioQueueDepthFrames == 1_920)
        #expect(abs(session.audioQueueDepthSeconds - 0.04) < 0.0001)
    }

    /// Stepping far faster than real time — exactly what an ungoverned
    /// frontend did to PlayStation — must not let the queue grow past the
    /// ceiling; the surplus is counted as dropped instead.
    @Test func runningAheadOfRealTimeIsTrimmedAtTheCeiling() throws {
        let (session, output) = try makeSession()
        // Nothing is ever "played": the fake's queue only drains on suspend.
        for _ in 0..<600 { session.step() }
        let ceiling = session.audioQueueCeilingFrames
        #expect(ceiling == 4_800, "5 frames × 48000 / 50")
        #expect(output.queuedFrames == ceiling)
        #expect(session.audioQueueDepthFrames == ceiling)
        #expect(session.audioFramesScheduled == UInt64(ceiling))
        #expect(session.audioFramesDropped == UInt64(600 * 960 - ceiling))
        // The chunk that crossed the ceiling was trimmed, not dropped whole.
        #expect(output.scheduled.last == 4_800 - 4 * 960)
    }

    @Test func suspendingFlushesAndResumingRestartsTheOutput() throws {
        let (session, output) = try makeSession()
        for _ in 0..<3 { session.step() }
        session.suspendAudio()
        #expect(output.suspendCount == 1)
        #expect(session.audioQueueDepthFrames == 0)
        session.resumeAudio()
        #expect(output.resumeCount == 1)
        session.step()
        #expect(output.scheduled.count == 4)
    }
}
