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
        var startThresholdFrames = 0
        var underrunCount: UInt64 = 0
        var starvedFrames: UInt64 = 0
        var scheduled: [Int] = []
        var suspendCount = 0
        var resumeCount = 0
        init(sampleRate: Double) { self.sampleRate = sampleRate }
        func schedule(interleavedStereoSamples samples: [Int16], frames: Int) -> Int {
            precondition(samples.count == frames * 2, "chunk and frame count disagree")
            scheduled.append(frames)
            queuedFrames += frames
            return frames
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
        #expect(ceiling == 5_760, "6 frames × 48000 / 50")
        #expect(output.queuedFrames == ceiling)
        #expect(session.audioQueueDepthFrames == ceiling)
        #expect(session.audioFramesScheduled == UInt64(ceiling))
        #expect(session.audioFramesDropped == UInt64(600 * 960 - ceiling))
        // Six whole chunks fit; everything after them was refused.
        #expect(output.scheduled == Array(repeating: 960, count: 6))
    }

    /// The output starts, and restarts after running dry, once four video
    /// frames of audio are waiting — at the core's timing, not at 60 Hz.
    @Test func theOutputsStartThresholdFollowsTheCoresTiming() throws {
        let (session, output) = try makeSession()
        #expect(output.startThresholdFrames == 3_840, "4 frames × 48000 / 50")
        #expect(session.audioStartThresholdFrames == 3_840)
        #expect(session.audioStartThresholdFrames < session.audioQueueCeilingFrames)
        session.step()
        #expect(output.startThresholdFrames == 3_840)
    }

    /// What the output counts as a gap is the session's to report: it is the
    /// number the on-device tests hold at zero.
    @Test func theOutputsUnderrunsSurfaceOnTheSession() throws {
        let (session, output) = try makeSession()
        #expect(session.audioUnderrunCount == 0)
        #expect(session.audioStarvedFrames == 0)
        output.underrunCount = 2
        output.starvedFrames = 1_234
        #expect(session.audioUnderrunCount == 2)
        #expect(session.audioStarvedFrames == 1_234)
    }

    /// The line the app logs when play stops has to carry every number that
    /// tells a healthy queue from a starved or over-trimmed one.
    @Test func theHealthSummaryCarriesEveryCounter() throws {
        let (session, output) = try makeSession()
        for _ in 0..<8 { session.step() }
        output.underrunCount = 2
        output.starvedFrames = 4_800
        #expect(session.audioHealthSummary
            == "rate=48000 fps=50.0000 accepted=5760 dropped=1920 (25.00%) underruns=2 starved=100 ms "
            + "depth=120.0 ms threshold=80.0 ms ceiling=120.0 ms")
    }

    /// An output that takes less than it was offered has dropped the rest,
    /// and the session must say so rather than count it as scheduled.
    @Test func framesTheOutputRefusesAreCountedAsDropped() throws {
        final class NarrowOutput: LibretroAudioOutput {
            let sampleRate: Double
            var queuedFrames = 0
            var startThresholdFrames = 0
            let underrunCount: UInt64 = 0
            let starvedFrames: UInt64 = 0
            init(sampleRate: Double) { self.sampleRate = sampleRate }
            func schedule(interleavedStereoSamples samples: [Int16], frames: Int) -> Int {
                let accepted = min(frames, 500)
                queuedFrames += accepted
                return accepted
            }
            func suspend() { queuedFrames = 0 }
            func resume() {}
        }
        let romURL = try Self.makeROM()
        defer { try? FileManager.default.removeItem(at: romURL) }
        let session = try LibretroSession(
            bundledCoreURL: Self.fixtureCoreURL(),
            romURL: romURL,
            systemDirectoryURL: FileManager.default.temporaryDirectory,
            makeAudioOutput: { NarrowOutput(sampleRate: $0) }
        )
        session.step()
        #expect(session.audioFramesScheduled == 500)
        #expect(session.audioFramesDropped == 460)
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
