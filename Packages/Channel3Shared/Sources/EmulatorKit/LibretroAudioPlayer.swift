import AVFAudio
import Foundation
import os

/// Where a session's audio goes. `LibretroAudioPlayer` is the real one; a
/// test can stand in a fake to prove the session's queue governing without
/// audio hardware.
@MainActor
protocol LibretroAudioOutput: AnyObject {
    /// The sample rate this output was opened at.
    var sampleRate: Double { get }
    /// Frames scheduled and not yet played back — the delay the user hears.
    var queuedFrames: Int { get }
    func schedule(interleavedStereoSamples samples: [Int16], frames: Int)
    /// Stop playback and discard everything queued.
    func suspend()
    /// Start playback again from an empty queue.
    func resume()
}

@MainActor
final class LibretroAudioPlayer: LibretroAudioOutput {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    let sampleRate: Double

    /// How much silence to schedule ahead of the first real samples whenever
    /// playback (re)starts. Without it the queue hovers at zero to one frame
    /// and every late timer tick is an audible gap; with it the nominal depth
    /// is about two 60 Hz frames, which `AudioQueueGovernor`'s ceiling leaves
    /// room above. 33 ms of constant lag is far below what lip-sync notices.
    static let primingDuration: TimeInterval = 1.0 / 30

    /// Requested from the audio session; the hardware grants what it can.
    /// Smaller I/O buffers lower the fixed output latency beneath the queue.
    static let preferredIOBufferDuration: TimeInterval = 0.005

    private struct Counters {
        var scheduled: UInt64 = 0
        var played: UInt64 = 0
        /// Bumped on every flush so completions from buffers scheduled before
        /// it cannot count against the new queue.
        var generation: UInt64 = 0
    }

    /// Playback completion callbacks arrive on an audio-owned queue; this is
    /// the only state they touch.
    private let counters = OSAllocatedUnfairLock(initialState: Counters())

    init(sampleRate: Double) throws {
        let resolvedSampleRate = sampleRate > 0 ? sampleRate : 48_000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: resolvedSampleRate, channels: 2) else {
            throw LibretroAudioPlayerError.unavailable
        }
        self.format = format
        self.sampleRate = resolvedSampleRate

        #if os(iOS) || os(tvOS)
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playback)
        // Advisory: a refusal leaves the default buffer, which only costs latency.
        try? audioSession.setPreferredIOBufferDuration(Self.preferredIOBufferDuration)
        try audioSession.setActive(true)
        #endif

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
        player.play()
        prime()
    }

    /// Scheduled minus played back, measured from the player's own completion
    /// callbacks rather than `playerTime`, which keeps advancing through an
    /// underrun and would then under-report the queue for the rest of the
    /// session.
    var queuedFrames: Int {
        counters.withLock { Int($0.scheduled > $0.played ? $0.scheduled - $0.played : 0) }
    }

    func schedule(interleavedStereoSamples samples: [Int16], frames: Int) {
        guard frames > 0,
              samples.count >= frames * 2,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channels = buffer.floatChannelData else { return }

        buffer.frameLength = AVAudioFrameCount(frames)
        for frame in 0..<frames {
            channels[0][frame] = Float(samples[frame * 2]) / 32_768
            channels[1][frame] = Float(samples[frame * 2 + 1]) / 32_768
        }
        scheduleCounted(buffer)
    }

    func suspend() {
        // `stop` discards every scheduled buffer; the generation bump makes
        // any straggling completion from them inert.
        player.stop()
        engine.pause()
        counters.withLock {
            $0.generation &+= 1
            $0.scheduled = 0
            $0.played = 0
        }
    }

    func resume() {
        if !engine.isRunning {
            // Returning from the background: the engine was stopped by the
            // system, and a failure here leaves the session silent but running.
            try? engine.start()
        }
        player.play()
        prime()
    }

    private func prime() {
        let frames = Int(sampleRate * Self.primingDuration)
        guard frames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else { return }
        buffer.frameLength = AVAudioFrameCount(frames)
        // A fresh buffer's channel data is zeroed: silence.
        scheduleCounted(buffer)
    }

    private func scheduleCounted(_ buffer: AVAudioPCMBuffer) {
        let frames = UInt64(buffer.frameLength)
        let generation = counters.withLock {
            $0.scheduled += frames
            return $0.generation
        }
        let counters = counters
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
            counters.withLock {
                if $0.generation == generation { $0.played += frames }
            }
        }
    }
}

private enum LibretroAudioPlayerError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Audio output could not be configured." }
}
