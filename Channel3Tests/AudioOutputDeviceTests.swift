import AVFAudio
import EmulatorKit
import Foundation
import os
import UIKit
import XCTest

/// Drives the real audio output on whatever device and audio route the tests
/// run on. Content-free: everything queued is silence, so nothing is heard
/// and no ROM is involved.
///
/// This is the regression test for the December 21, 2026 report against build
/// 57 ("audio janked", an NES title on the Apple TV). The unit tests prove
/// the queue's logic against a simulated clock; this proves it against the
/// hardware's — the I/O buffer the route actually grants, the render thread,
/// and the route's latency, none of which the simulator or a fake output has.
final class AudioOutputDeviceTests: XCTestCase {
    /// FCEUmm's NTSC timing, the core in the report: 48 kHz at 60.0998 Hz, so
    /// a 60 Hz ticker has to run an extra frame every ten seconds.
    private static let sampleRate = 48_000.0
    private static let framesPerSecond = 1_008_307_711.0 / 16_777_215.0

    /// Reads a run-time setting the way `ServerRomGameplayTests` reads its
    /// credentials: the environment and launch arguments on the simulator,
    /// the test bundle's Info.plist — written by
    /// `Scripts/test-tvos-device-cores.sh` — on a real device.
    private func setting(_ key: String) -> String? {
        let candidates: [String?] = [
            ProcessInfo.processInfo.environment[key],
            UserDefaults.standard.string(forKey: key),
            Bundle(for: Self.self).object(forInfoDictionaryKey: key) as? String
        ]
        return candidates.compactMap { $0?.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
    }

    /// Feeds the output at the core's rate from a 60 Hz main-actor ticker —
    /// `FramePacer` and `AudioQueueGovernor` exactly as `LibretroSession` and
    /// the gameplay view use them — and asserts that the queue does what the
    /// user needs it to: it never runs dry without the ticker itself having
    /// stalled, it never has to discard audio, and it stays between its
    /// margin and its ceiling.
    @MainActor
    func testAudioQueueHoldsItsDepthOnThisAudioRoute() async throws {
        let sampleRate = Self.sampleRate
        let fps = Self.framesPerSecond
        let governor = AudioQueueGovernor()
        let ceiling = governor.ceilingFrames(sampleRate: sampleRate, framesPerSecond: fps)
        let threshold = governor.startFrames(sampleRate: sampleRate, framesPerSecond: fps)
        let player = try LibretroAudioPlayer(sampleRate: sampleRate, startThresholdFrames: threshold)
        print("[AudioOutputDeviceTests] route: \(Self.routeDescription())")

        #if targetEnvironment(simulator)
        let defaultDuration: TimeInterval = 5
        #else
        let defaultDuration: TimeInterval = 20
        #endif
        let duration = setting("TVOS_AUDIO_ROUTE_SECONDS").flatMap(TimeInterval.init) ?? defaultDuration
        // A sleeping Apple TV launches the test host without ever making it
        // active, and its audio hardware then pulls in bursts — about a third
        // of real time — while the engine still says it is running. A run
        // that was not in the foreground throughout measures the device's
        // sleep, not the queue. Keep the device from idling into that
        // mid-run, and notice when it happens anyway.
        let application = UIApplication.shared
        let idleTimerWasDisabled = application.isIdleTimerDisabled
        application.isIdleTimerDisabled = true
        defer { application.isIdleTimerDisabled = idleTimerWasDisabled }
        var leftForegroundAt: TimeInterval?
        var engineStoppedAt: TimeInterval?
        // A gap between ticks longer than this can drain the queue's margin
        // (three video frames) however well the queue behaves.
        let stallThreshold = 0.040
        var pacer = FramePacer()
        var owedAudio = 0.0
        var produced = 0
        var dropped = 0
        var stalls = 0
        var longestInterval = 0.0
        var depthsWhilePlaying: [Int] = []
        let silence = [Int16](repeating: 0, count: 4_096)
        let start = ProcessInfo.processInfo.systemUptime
        var last = start
        var tick = 0
        while true {
            let now = ProcessInfo.processInfo.systemUptime
            if now - start >= duration { break }
            if tick > 0 {
                longestInterval = max(longestInterval, now - last)
                if now - last > stallThreshold { stalls += 1 }
            }
            last = now
            if leftForegroundAt == nil, application.applicationState != .active { leftForegroundAt = now - start }
            if engineStoppedAt == nil, !player.isRunning { engineStoppedAt = now - start }
            if player.isPlaying { depthsWhilePlaying.append(player.queuedFrames) }
            for _ in 0..<pacer.framesToRun(at: now, framesPerSecond: fps) {
                owedAudio += sampleRate / fps
                let chunk = Int(owedAudio)
                owedAudio -= Double(chunk)
                let plan = governor.plan(
                    queuedFrames: player.queuedFrames, incomingFrames: chunk, sampleRate: sampleRate, framesPerSecond: fps
                )
                produced += chunk
                dropped += plan.dropFrames
                let accepted = player.schedule(
                    interleavedStereoSamples: Array(silence[0..<(plan.keepFrames * 2)]), frames: plan.keepFrames
                )
                dropped += plan.keepFrames - accepted
            }
            // The gameplay view's clock: a late tick is caught up by the
            // pacer, not by this loop.
            tick += 1
            let wait = start + Double(tick) / 60 - ProcessInfo.processInfo.systemUptime
            if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
        }

        let sorted = depthsWhilePlaying.sorted()
        func milliseconds(_ frames: Int) -> String { String(format: "%.1f", Double(frames) / sampleRate * 1_000) }
        let rendered = Int(player.renderedFrames)
        print("[AudioOutputDeviceTests] \(Int(duration)) s at \(String(format: "%.4f", fps)) Hz: produced=\(produced) "
            + "rendered=\(rendered) dropped=\(dropped) underruns=\(player.underrunCount) starved=\(player.starvedFrames) "
            + "depth ms before tick min=\(milliseconds(sorted.first ?? 0)) median=\(milliseconds(sorted.isEmpty ? 0 : sorted[sorted.count / 2])) "
            + "max=\(milliseconds(sorted.last ?? 0)) threshold=\(milliseconds(threshold)) ceiling=\(milliseconds(ceiling)) "
            + "stalls=\(stalls) longestTick=\(String(format: "%.1f", longestInterval * 1_000)) ms "
            + "leftForegroundAt=\(leftForegroundAt.map { String(format: "%.1f s", $0) } ?? "never") "
            + "engineStoppedAt=\(engineStoppedAt.map { String(format: "%.1f s", $0) } ?? "never")")

        if let leftForegroundAt {
            XCTFail("""
                Void run: the test app was not in the foreground \(String(format: "%.1f", leftForegroundAt)) s in, so \
                the audio hardware was not pulling in real time and nothing above describes the queue. The Apple TV \
                is asleep or another app came forward. Wake it with the remote and run again \
                (TVOS_AUDIO_ROUTE_SECONDS shortens the run).
                """)
            return
        }
        XCTAssertNil(engineStoppedAt, "the audio engine stopped while the app was in the foreground")
        XCTAssertGreaterThan(rendered, 0, "the hardware never pulled any audio: the output is not running")
        XCTAssertFalse(sorted.isEmpty, "playback never started")
        XCTAssertLessThanOrEqual(sorted.last ?? 0, ceiling, "the queue grew past the governor's ceiling")
        #if !targetEnvironment(simulator)
        // The hardware has to have played, in real time, what was produced:
        // everything but what is still queued and the little skipped as
        // playback started.
        XCTAssertGreaterThan(
            Double(rendered), Double(produced) * 0.97,
            "the output consumed \(rendered) of \(produced) frames; it is not draining in real time"
        )
        XCTAssertEqual(dropped, 0, "the governor discarded audio from a queue fed at exactly real time")
        XCTAssertLessThanOrEqual(
            Int(player.underrunCount), stalls,
            "the queue ran dry \(player.underrunCount) times but the ticker only stalled \(stalls) times"
        )
        if stalls == 0 {
            XCTAssertEqual(player.starvedFrames, 0)
            // One video frame is 799 audio frames; the margin is three.
            XCTAssertGreaterThan(sorted.first ?? 0, 799, "the queue came within a video frame of running dry")
        }
        #endif

        // Pausing discards what is queued, and resuming starts from empty.
        player.suspend()
        XCTAssertEqual(player.queuedFrames, 0)
        player.resume()
        XCTAssertEqual(player.queuedFrames, 0)
        XCTAssertFalse(player.isPlaying)
    }

    private static func routeDescription() -> String {
        #if os(tvOS) || os(iOS)
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs
            .map { "\($0.portType.rawValue) \"\($0.portName)\" \($0.channels?.count ?? 0)ch" }
            .joined(separator: ", ")
        return "\(outputs); outputLatency=\(String(format: "%.1f", session.outputLatency * 1_000)) ms "
            + "ioBuffer=\(String(format: "%.1f", session.ioBufferDuration * 1_000)) ms hardwareRate=\(session.sampleRate)"
        #else
        return "default output"
        #endif
    }

    // MARK: - The build 53–57 accounting, for comparison

    private struct Counters { var scheduled: UInt64 = 0; var done: UInt64 = 0 }

    /// A probe, not a gate: it replays how builds 53–57 measured the queue —
    /// an `AVAudioPlayerNode`, one buffer per step, depth counted from
    /// completion callbacks, a five-frame ceiling — once with the
    /// `.dataPlayedBack` callbacks those builds used and once with
    /// `.dataRendered`, and prints what the governor saw and discarded under
    /// each. `docs/audio-learnings.md` §9 derives the December 2026 fault
    /// from the first kind counting the route's latency as backlog; on a
    /// route with real latency this shows it directly (a depth pinned near
    /// the ceiling and a `dropped` share far above the second run's).
    ///
    /// Skipped unless `TVOS_AUDIO_LEGACY_PROBE` is set. Like the test above,
    /// it means nothing on a sleeping Apple TV.
    @MainActor
    func testBuild57DepthAccountingOnThisRoute() async throws {
        guard setting("TVOS_AUDIO_LEGACY_PROBE") != nil else {
            throw XCTSkip("Set TVOS_AUDIO_LEGACY_PROBE=1 to replay the build 53–57 queue accounting on this route.")
        }
        print("[AudioOutputDeviceTests] legacy route: \(Self.routeDescription())")
        let seconds = setting("TVOS_AUDIO_ROUTE_SECONDS").flatMap(TimeInterval.init) ?? 8
        for (name, kind) in [("playedBack", AVAudioPlayerNodeCompletionCallbackType.dataPlayedBack),
                             ("rendered", .dataRendered)] {
            try await replayBuild57(name: name, kind: kind, seconds: seconds)
        }
    }

    @MainActor
    private func replayBuild57(name: String, kind: AVAudioPlayerNodeCompletionCallbackType, seconds: TimeInterval) async throws {
        let sampleRate = Self.sampleRate
        let fps = Self.framesPerSecond
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2))
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
        player.play()
        defer {
            player.stop()
            engine.stop()
        }
        let counters = OSAllocatedUnfairLock(initialState: Counters())
        func schedule(_ frames: Int) {
            guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else { return }
            buffer.frameLength = AVAudioFrameCount(frames)
            counters.withLock { $0.scheduled += UInt64(frames) }
            player.scheduleBuffer(buffer, completionCallbackType: kind) { _ in
                counters.withLock { $0.done += UInt64(frames) }
            }
        }
        func depth() -> Int { counters.withLock { Int($0.scheduled > $0.done ? $0.scheduled - $0.done : 0) } }

        schedule(Int(sampleRate / 30))                           // the 33 ms of priming silence
        let governor = AudioQueueGovernor(ceilingVideoFrames: 5) // the ceiling those builds used
        var pacer = FramePacer()
        var owedAudio = 0.0
        var depths: [Int] = []
        var produced = 0
        var dropped = 0
        var wasInForeground = true
        let start = ProcessInfo.processInfo.systemUptime
        var tick = 0
        while true {
            let now = ProcessInfo.processInfo.systemUptime
            if now - start >= seconds { break }
            if UIApplication.shared.applicationState != .active { wasInForeground = false }
            for _ in 0..<pacer.framesToRun(at: now, framesPerSecond: fps) {
                owedAudio += sampleRate / fps
                let chunk = Int(owedAudio)
                owedAudio -= Double(chunk)
                let queued = depth()
                depths.append(queued)
                let plan = governor.plan(queuedFrames: queued, incomingFrames: chunk, sampleRate: sampleRate, framesPerSecond: fps)
                produced += chunk
                dropped += plan.dropFrames
                schedule(plan.keepFrames)
            }
            tick += 1
            let wait = start + Double(tick) / 60 - ProcessInfo.processInfo.systemUptime
            if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
        }
        let sorted = depths.sorted()
        func milliseconds(_ frames: Int) -> String { String(format: "%.1f", Double(frames) / sampleRate * 1_000) }
        print("[AudioOutputDeviceTests] legacy \(name): depth ms before schedule min=\(milliseconds(sorted.first ?? 0)) "
            + "median=\(milliseconds(sorted.isEmpty ? 0 : sorted[sorted.count / 2])) max=\(milliseconds(sorted.last ?? 0)) "
            + "ceiling=\(milliseconds(governor.ceilingFrames(sampleRate: sampleRate, framesPerSecond: fps))) "
            + "produced=\(produced) dropped=\(dropped) "
            + "(\(String(format: "%.2f", Double(dropped) / Double(max(produced, 1)) * 100)) %) "
            + "foreground=\(wasInForeground)")
        XCTAssertTrue(wasInForeground, "Void run: the test app was not in the foreground throughout. Wake the Apple TV and run again.")
    }
}
