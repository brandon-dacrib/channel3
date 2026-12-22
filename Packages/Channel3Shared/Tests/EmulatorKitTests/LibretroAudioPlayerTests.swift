@testable import EmulatorKit
import Foundation
import Testing

/// The real player against whatever audio device this machine has. It queues
/// only silence. The logic is proved in `AudioRingTests`; what this adds is
/// the part no fake can: the engine starts, and the render block — which runs
/// on the audio thread — actually pulls from the ring. A render block that
/// inherited the main actor would trap here rather than on a tester's
/// television.
@MainActor
struct LibretroAudioPlayerTests {
    @Test func theHardwarePullsWhatIsQueuedAndPauseEmptiesTheQueue() async throws {
        let sampleRate = 48_000.0
        let fps = 60.0
        let governor = AudioQueueGovernor()
        let player: LibretroAudioPlayer
        do {
            player = try LibretroAudioPlayer(sampleRate: sampleRate)
        } catch {
            // No audio device (a headless runner): nothing to prove here.
            return
        }
        #expect(player.sampleRate == sampleRate)
        #expect(player.startThresholdFrames == governor.startFrames(sampleRate: sampleRate, framesPerSecond: fps))
        #expect(!player.isPlaying, "nothing may play before the queue reaches its threshold")

        let chunk = [Int16](repeating: 0, count: 800 * 2)
        let start = ProcessInfo.processInfo.systemUptime
        var pacer = FramePacer()
        var tick = 0
        var peak = 0
        while ProcessInfo.processInfo.systemUptime - start < 1.5 {
            for _ in 0..<pacer.framesToRun(at: ProcessInfo.processInfo.systemUptime, framesPerSecond: fps) {
                let plan = governor.plan(
                    queuedFrames: player.queuedFrames, incomingFrames: 800, sampleRate: sampleRate, framesPerSecond: fps
                )
                player.schedule(interleavedStereoSamples: Array(chunk[0..<(plan.keepFrames * 2)]), frames: plan.keepFrames)
            }
            peak = max(peak, player.queuedFrames)
            tick += 1
            let wait = start + Double(tick) / 60 - ProcessInfo.processInfo.systemUptime
            if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
        }
        // Well over half of 1.5 s of audio, however slowly the device started.
        #expect(player.renderedFrames > 36_000, "rendered \(player.renderedFrames)")
        #expect(peak <= governor.ceilingFrames(sampleRate: sampleRate, framesPerSecond: fps))

        player.suspend()
        #expect(player.queuedFrames == 0)
        let renderedAtPause = player.renderedFrames
        player.schedule(interleavedStereoSamples: chunk, frames: 800)
        try await Task.sleep(for: .milliseconds(150))
        #expect(player.renderedFrames == renderedAtPause, "a suspended output must not play")

        player.resume()
        #expect(player.queuedFrames == 0, "resuming starts from an empty queue")
        #expect(!player.isPlaying)
    }
}
