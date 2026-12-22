import LibretroHostC

/// The audio queue between the core and the hardware (`AudioRing.h`): the
/// core's samples are written on the main actor and rendered on the audio
/// thread, with no lock between them.
///
/// It is also the jitter buffer. Output is gated on `startThresholdFrames`:
/// nothing plays until that much is waiting, playback starts from exactly
/// that much, and a queue that runs dry closes the gate until it has
/// refilled. Its `queuedFrames` is exact, which is what
/// lets `AudioQueueGovernor` bound the delay without consulting the output
/// device at all.
///
/// `@unchecked Sendable`: the C ring is single-producer, single-consumer and
/// keeps its shared state in atomics. `write`/`flush` belong to one thread,
/// `render` to another; the readers may be called from either.
final class AudioRing: @unchecked Sendable {
    struct Stats: Equatable, Sendable {
        var writtenFrames: UInt64
        var renderedFrames: UInt64
        var flushedFrames: UInt64
        /// Frames skipped as playback started, so it starts from exactly
        /// the threshold.
        var skippedFrames: UInt64
        /// Times playback ran dry mid-stream.
        var underruns: UInt64
        /// Silence rendered because of those underruns, until playback restarted.
        var starvedFrames: UInt64
        var isPlaying: Bool
    }

    let pointer: OpaquePointer

    /// `capacityFrames` is rounded up to a power of two.
    init?(capacityFrames: Int, startThresholdFrames: Int) {
        guard capacityFrames > 0,
              let created = channel3_audio_ring_create(capacityFrames, max(1, startThresholdFrames)) else { return nil }
        pointer = created
    }

    deinit { channel3_audio_ring_destroy(pointer) }

    var capacityFrames: Int { channel3_audio_ring_capacity(pointer) }

    /// Frames written and not yet rendered or flushed.
    var queuedFrames: Int { channel3_audio_ring_queued_frames(pointer) }

    /// How much must be waiting before playback starts, or restarts after
    /// running dry.
    var startThresholdFrames: Int {
        get { channel3_audio_ring_start_threshold(pointer) }
        set { channel3_audio_ring_set_start_threshold(pointer, max(1, newValue)) }
    }

    var stats: Stats {
        let stats = channel3_audio_ring_stats(pointer)
        return Stats(
            writtenFrames: stats.written_frames,
            renderedFrames: stats.rendered_frames,
            flushedFrames: stats.flushed_frames,
            skippedFrames: stats.skipped_frames,
            underruns: stats.underruns,
            starvedFrames: stats.starved_frames,
            isPlaying: stats.playing
        )
    }

    /// Appends up to `frames` interleaved stereo frames; returns how many fit.
    @discardableResult
    func write(interleavedStereo samples: [Int16], frames: Int) -> Int {
        let count = min(frames, samples.count / 2)
        guard count > 0 else { return 0 }
        return samples.withUnsafeBufferPointer { channel3_audio_ring_write(pointer, $0.baseAddress, count) }
    }

    /// Discards everything queued and closes the gate.
    func flush() { channel3_audio_ring_flush(pointer) }

    /// What the audio thread does, for tests: fills both channels and returns
    /// the frames of real audio among them.
    @discardableResult
    func render(left: inout [Float], right: inout [Float], frames: Int) -> Int {
        let count = min(frames, left.count, right.count)
        return left.withUnsafeMutableBufferPointer { leftBuffer in
            right.withUnsafeMutableBufferPointer { rightBuffer in
                channel3_audio_ring_render(pointer, leftBuffer.baseAddress, rightBuffer.baseAddress, count)
            }
        }
    }
}
