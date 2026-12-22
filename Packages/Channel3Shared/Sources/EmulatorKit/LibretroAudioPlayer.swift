import AVFAudio
import Foundation
import LibretroHostC

/// Where a session's audio goes. `LibretroAudioPlayer` is the real one; a
/// test can stand in a fake to prove the session's queue governing without
/// audio hardware.
@MainActor
protocol LibretroAudioOutput: AnyObject {
    /// The sample rate this output was opened at.
    var sampleRate: Double { get }
    /// Frames handed over and not yet rendered — the delay this queue adds
    /// between the picture and its sound. It must not include the output
    /// device's own latency: that is not a backlog, and counting it makes a
    /// slow route look like a full queue.
    var queuedFrames: Int { get }
    /// How much must be waiting before playback starts, or restarts after
    /// the queue has run dry.
    var startThresholdFrames: Int { get set }
    /// Times playback ran dry mid-stream since the output opened.
    var underrunCount: UInt64 { get }
    /// Silence played because of those underruns.
    var starvedFrames: UInt64 { get }
    /// Queues the samples and returns how many frames were accepted.
    @discardableResult
    func schedule(interleavedStereoSamples samples: [Int16], frames: Int) -> Int
    /// Stop playback and discard everything queued.
    func suspend()
    /// Start playback again from an empty queue.
    func resume()
}

/// Plays a core's audio by letting the hardware pull it.
///
/// The core's samples go into an `AudioRing`; an `AVAudioSourceNode` renders
/// from it on the audio thread. Until build 58 this was an
/// `AVAudioPlayerNode` fed one scheduled buffer per step, with the queue
/// depth inferred from `.dataPlayedBack` completion callbacks. Those are
/// documented to fire only after the output *device* has played the buffer,
/// so the depth included the route's latency — 80 ms over the Apple TV's
/// HDMI, against an 83 ms ceiling. A governor told that mistakes the route
/// for a backlog and discards audio the player needs, and nothing could tell
/// that the queue had run dry (`docs/audio-learnings.md` §4 and §9).
@MainActor
public final class LibretroAudioPlayer: LibretroAudioOutput {
    private let engine = AVAudioEngine()
    private let source: AVAudioSourceNode
    private let ring: AudioRing
    public let sampleRate: Double
    private var isSuspended = false
    /// Only touched in `init` and `deinit`.
    private nonisolated(unsafe) var configurationObserver: NSObjectProtocol?

    /// Requested from the audio session; the hardware grants what it can.
    /// Smaller I/O buffers lower the fixed output latency beneath the queue.
    public static let preferredIOBufferDuration: TimeInterval = 0.005

    /// - Parameter startThresholdFrames: how much must be queued before
    ///   playback starts; nil uses `AudioQueueGovernor`'s default at 60 Hz
    ///   until the session supplies the core's own timing.
    public init(sampleRate: Double, startThresholdFrames: Int? = nil) throws {
        let resolvedSampleRate = sampleRate > 0 ? sampleRate : 48_000
        let threshold = startThresholdFrames
            ?? AudioQueueGovernor().startFrames(sampleRate: resolvedSampleRate, framesPerSecond: 60)
        // One second of room: many times the governor's ceiling at any
        // timing a core declares, so a write never fails for want of space.
        guard let format = AVAudioFormat(standardFormatWithSampleRate: resolvedSampleRate, channels: 2),
              let ring = AudioRing(capacityFrames: Int(resolvedSampleRate.rounded(.up)), startThresholdFrames: threshold) else {
            throw LibretroAudioPlayerError.unavailable
        }
        self.ring = ring
        self.sampleRate = resolvedSampleRate
        source = Self.makeSourceNode(ring: ring, format: format)

        #if os(iOS) || os(tvOS)
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playback)
        // Advisory: a refusal leaves the default buffer, which only costs latency.
        try? audioSession.setPreferredIOBufferDuration(Self.preferredIOBufferDuration)
        try audioSession.setActive(true)
        #endif

        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        try engine.start()

        // A route change (headphones, a receiver switching formats) stops the
        // engine and leaves the nodes connected; it only has to be started.
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartAfterConfigurationChange() }
        }
    }

    deinit {
        if let configurationObserver { NotificationCenter.default.removeObserver(configurationObserver) }
    }

    /// The render block runs on the audio thread, so it must not inherit the
    /// main actor from this class: a closure written inside an isolated
    /// method would, and Swift 6 traps when it is then called off-actor.
    private nonisolated static func makeSourceNode(ring: AudioRing, format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let left = buffers.count > 0 ? buffers[0].mData?.assumingMemoryBound(to: Float.self) : nil
            let right = buffers.count > 1 ? buffers[1].mData?.assumingMemoryBound(to: Float.self) : nil
            channel3_audio_ring_render(ring.pointer, left, right, Int(frameCount))
            return noErr
        }
    }

    public var queuedFrames: Int { ring.queuedFrames }

    public var startThresholdFrames: Int {
        get { ring.startThresholdFrames }
        set { ring.startThresholdFrames = newValue }
    }

    public var underrunCount: UInt64 { ring.stats.underruns }
    public var starvedFrames: UInt64 { ring.stats.starvedFrames }
    /// Frames of real audio the hardware has pulled since the output opened.
    public var renderedFrames: UInt64 { ring.stats.renderedFrames }
    /// Whether audio is flowing, as opposed to suspended or waiting for the
    /// queue to fill.
    public var isPlaying: Bool { !isSuspended && ring.stats.isPlaying }
    /// Whether the audio engine is running. It stops on `suspend` and when
    /// the route changes, and while it is stopped nothing drains the queue.
    /// The reverse does not hold: a sleeping Apple TV reports a running
    /// engine whose hardware pulls only in bursts.
    public var isRunning: Bool { engine.isRunning }

    @discardableResult
    public func schedule(interleavedStereoSamples samples: [Int16], frames: Int) -> Int {
        ring.write(interleavedStereo: samples, frames: frames)
    }

    public func suspend() {
        isSuspended = true
        engine.pause()
        ring.flush()
    }

    public func resume() {
        isSuspended = false
        // Nothing stale may play: playback restarts once fresh audio has
        // refilled the queue to its threshold.
        ring.flush()
        if !engine.isRunning {
            // Returning from the background: the engine was stopped by the
            // system, and a failure here leaves the session silent but running.
            try? engine.start()
        }
    }

    private func restartAfterConfigurationChange() {
        guard !isSuspended, !engine.isRunning else { return }
        ring.flush()
        try? engine.start()
    }
}

private enum LibretroAudioPlayerError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Audio output could not be configured." }
}
