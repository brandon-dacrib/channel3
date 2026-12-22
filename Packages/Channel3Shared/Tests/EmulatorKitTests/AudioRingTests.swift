@testable import EmulatorKit
import Foundation
import Testing

/// The queue between the core and the audio hardware (build 58). Everything
/// here drives the ring the way the audio thread does — by calling `render`
/// — so the gating and the accounting are proved without any audio device.
struct AudioRingTests {
    /// Frame `n` carries `value(n)` on the left and its negation on the
    /// right, never zero, so real audio cannot be mistaken for silence and
    /// any reordering or loss shows up as a break in the sequence.
    private static func value(_ index: Int) -> Int16 { Int16(index % 30_000 + 1) }

    private static func chunk(from start: Int, frames: Int) -> [Int16] {
        var samples = [Int16](repeating: 0, count: frames * 2)
        for frame in 0..<frames {
            samples[frame * 2] = value(start + frame)
            samples[frame * 2 + 1] = -value(start + frame)
        }
        return samples
    }

    private struct Rendered {
        var real: Int
        var left: [Float]
        var right: [Float]
    }

    private static func render(_ ring: AudioRing, frames: Int) -> Rendered {
        var left = [Float](repeating: 9, count: frames)
        var right = [Float](repeating: 9, count: frames)
        let real = ring.render(left: &left, right: &right, frames: frames)
        return Rendered(real: real, left: left, right: right)
    }

    /// The first `real` frames are frames `start...` of the sequence and
    /// everything after them is silence.
    private static func expectSequence(_ rendered: Rendered, from start: Int) {
        for frame in 0..<rendered.real {
            let expected = Float(value(start + frame)) / 32_768
            #expect(rendered.left[frame] == expected, "left frame \(frame)")
            #expect(rendered.right[frame] == -expected, "right frame \(frame)")
            if rendered.left[frame] != expected { return }
        }
        #expect(rendered.left[rendered.real...].allSatisfy { $0 == 0 })
        #expect(rendered.right[rendered.real...].allSatisfy { $0 == 0 })
    }

    @Test func capacityRoundsUpAndTheThresholdIsClampedToIt() throws {
        let ring = try #require(AudioRing(capacityFrames: 1_000, startThresholdFrames: 5_000))
        #expect(ring.capacityFrames == 1_024)
        #expect(ring.startThresholdFrames == 1_024)
        ring.startThresholdFrames = 0
        #expect(ring.startThresholdFrames == 1, "a zero threshold would be an always-open gate")
        #expect(AudioRing(capacityFrames: 0, startThresholdFrames: 1) == nil)
    }

    @Test func nothingPlaysUntilTheStartThresholdIsQueued() throws {
        let ring = try #require(AudioRing(capacityFrames: 4_096, startThresholdFrames: 300))
        #expect(ring.write(interleavedStereo: Self.chunk(from: 0, frames: 200), frames: 200) == 200)
        let waiting = Self.render(ring, frames: 100)
        #expect(waiting.real == 0)
        Self.expectSequence(waiting, from: 0)
        #expect(ring.queuedFrames == 200, "audio that has not played is still queued")
        #expect(!ring.stats.isPlaying)

        ring.write(interleavedStereo: Self.chunk(from: 200, frames: 100), frames: 100)
        let playing = Self.render(ring, frames: 100)
        #expect(playing.real == 100)
        Self.expectSequence(playing, from: 0)
        #expect(ring.queuedFrames == 200)
        #expect(ring.stats.isPlaying)
        // Waiting for the first audio is not an underrun.
        #expect(ring.stats.underruns == 0)
        #expect(ring.stats.starvedFrames == 0)
    }

    /// Whatever is queued when playback starts is the depth the queue then
    /// holds, so a start never keeps more than the threshold: the oldest
    /// surplus is skipped and the delay is the same after every start.
    @Test func playbackStartsFromExactlyTheThreshold() throws {
        let ring = try #require(AudioRing(capacityFrames: 4_096, startThresholdFrames: 300))
        ring.write(interleavedStereo: Self.chunk(from: 0, frames: 500), frames: 500)
        #expect(ring.queuedFrames == 500)
        let rendered = Self.render(ring, frames: 100)
        #expect(rendered.real == 100)
        Self.expectSequence(rendered, from: 200)
        #expect(ring.stats.skippedFrames == 200)
        #expect(ring.queuedFrames == 200)
        let stats = ring.stats
        #expect(stats.writtenFrames == stats.renderedFrames + stats.skippedFrames + stats.flushedFrames + UInt64(ring.queuedFrames))
    }

    @Test func samplesComeOutInOrderAcrossTheWrapPoint() throws {
        let ring = try #require(AudioRing(capacityFrames: 256, startThresholdFrames: 100))
        var written = 0
        var read = 0
        // 100 is not a divisor of 256, so every pass wraps at a new offset.
        for _ in 0..<200 {
            #expect(ring.write(interleavedStereo: Self.chunk(from: written, frames: 100), frames: 100) == 100)
            written += 100
            let rendered = Self.render(ring, frames: 100)
            #expect(rendered.real == 100)
            Self.expectSequence(rendered, from: read)
            read += rendered.real
        }
        #expect(ring.stats.writtenFrames == 20_000)
        #expect(ring.stats.renderedFrames == 20_000)
        #expect(ring.stats.underruns == 0)
    }

    /// The failure this replaces: a queue that ran dry kept playing each late
    /// chunk the instant it landed, so every later hiccup was another gap.
    /// Running dry now closes the gate, and it reopens only when the queue is
    /// back to the threshold — one gap, then a full margin again.
    @Test func runningDryClosesTheGateUntilTheQueueRefills() throws {
        let ring = try #require(AudioRing(capacityFrames: 4_096, startThresholdFrames: 300))
        ring.write(interleavedStereo: Self.chunk(from: 0, frames: 300), frames: 300)
        #expect(Self.render(ring, frames: 200).real == 200)

        let dry = Self.render(ring, frames: 200)
        #expect(dry.real == 100, "what was left plays; the rest of the buffer is silence")
        Self.expectSequence(dry, from: 200)
        #expect(ring.stats.underruns == 1)
        #expect(ring.stats.starvedFrames == 100)
        #expect(!ring.stats.isPlaying)

        // A late chunk arrives. It is not played at once.
        ring.write(interleavedStereo: Self.chunk(from: 300, frames: 100), frames: 100)
        #expect(Self.render(ring, frames: 50).real == 0)
        #expect(ring.queuedFrames == 100)
        #expect(ring.stats.starvedFrames == 150, "the rebuffer is part of the gap")

        ring.write(interleavedStereo: Self.chunk(from: 400, frames: 200), frames: 200)
        let resumed = Self.render(ring, frames: 50)
        #expect(resumed.real == 50)
        Self.expectSequence(resumed, from: 300)
        #expect(ring.stats.isPlaying)
        #expect(ring.stats.underruns == 1, "one stall is one underrun")
        #expect(ring.stats.starvedFrames == 150)
    }

    @Test func aFlushEmptiesTheQueueAtOnceAndIsNotAnUnderrun() throws {
        let ring = try #require(AudioRing(capacityFrames: 4_096, startThresholdFrames: 300))
        ring.write(interleavedStereo: Self.chunk(from: 0, frames: 300), frames: 300)
        #expect(Self.render(ring, frames: 100).real == 100)
        ring.write(interleavedStereo: Self.chunk(from: 300, frames: 200), frames: 200)

        ring.flush()
        #expect(ring.queuedFrames == 0, "the governor must see an empty queue before the audio thread runs again")
        #expect(!ring.stats.isPlaying, "a flush stops playback before the audio thread has even seen it")
        #expect(Self.render(ring, frames: 100).real == 0)
        #expect(ring.stats.flushedFrames == 400)
        #expect(ring.stats.underruns == 0)
        #expect(ring.stats.starvedFrames == 0)
        #expect(!ring.stats.isPlaying)

        // What plays next is what was written after the flush, from a full
        // threshold again.
        ring.write(interleavedStereo: Self.chunk(from: 1_000, frames: 299), frames: 299)
        #expect(Self.render(ring, frames: 10).real == 0)
        ring.write(interleavedStereo: Self.chunk(from: 1_299, frames: 1), frames: 1)
        let fresh = Self.render(ring, frames: 10)
        #expect(fresh.real == 10)
        Self.expectSequence(fresh, from: 1_000)
        #expect(ring.stats.starvedFrames == 0, "waiting after a flush is not a gap")
    }

    @Test func aFlushWhilePlaybackIsStarvedEndsTheGap() throws {
        let ring = try #require(AudioRing(capacityFrames: 4_096, startThresholdFrames: 300))
        ring.write(interleavedStereo: Self.chunk(from: 0, frames: 300), frames: 300)
        #expect(Self.render(ring, frames: 400).real == 300)
        #expect(ring.stats.starvedFrames == 100)
        // Pausing the game: the silence that follows is asked for.
        ring.write(interleavedStereo: Self.chunk(from: 300, frames: 10), frames: 10)
        ring.flush()
        _ = Self.render(ring, frames: 400)
        #expect(ring.stats.starvedFrames == 100)
        #expect(ring.stats.underruns == 1)
    }

    @Test func aWriteThatDoesNotFitIsRefusedRatherThanOverwritingUnplayedAudio() throws {
        let ring = try #require(AudioRing(capacityFrames: 256, startThresholdFrames: 256))
        #expect(ring.write(interleavedStereo: Self.chunk(from: 0, frames: 300), frames: 300) == 256)
        #expect(ring.write(interleavedStereo: Self.chunk(from: 256, frames: 10), frames: 10) == 0)
        #expect(ring.queuedFrames == 256)
        let rendered = Self.render(ring, frames: 256)
        #expect(rendered.real == 256)
        Self.expectSequence(rendered, from: 0)
    }

    /// The producer may not reuse a frame until the audio thread has let go
    /// of it, flushed or not — that is what keeps the two sides from ever
    /// touching the same sample. The player's one-second ring is far larger
    /// than the governor's ceiling so this never costs audio in practice.
    @Test func flushedSpaceIsReusableOnlyOnceTheConsumerHasReleasedIt() throws {
        let ring = try #require(AudioRing(capacityFrames: 256, startThresholdFrames: 10))
        ring.write(interleavedStereo: Self.chunk(from: 0, frames: 256), frames: 256)
        ring.flush()
        #expect(ring.queuedFrames == 0)
        #expect(ring.write(interleavedStereo: Self.chunk(from: 500, frames: 10), frames: 10) == 0)
        #expect(Self.render(ring, frames: 8).real == 0)
        #expect(ring.write(interleavedStereo: Self.chunk(from: 500, frames: 10), frames: 10) == 10)
        let rendered = Self.render(ring, frames: 8)
        #expect(rendered.real == 8)
        Self.expectSequence(rendered, from: 500)
    }

    /// The two sides on two real threads, the consumer deliberately faster
    /// so the queue runs dry and restarts over and over: every frame handed
    /// over as real audio must be the frame the ring's own accounting says
    /// comes next, and every frame written must be accounted for.
    @Test func theProducerAndTheAudioThreadNeverCorruptEachOther() async throws {
        let ring = try #require(AudioRing(capacityFrames: 1_024, startThresholdFrames: 64))
        let total = 400_000
        let producer = Task.detached {
            var written = 0
            while written < total {
                let frames = min(97, total - written)
                let accepted = ring.write(interleavedStereo: Self.chunk(from: written, frames: frames), frames: frames)
                written += accepted
                if accepted == 0 { await Task.yield() }
            }
        }
        let consumer = Task.detached { () -> Int? in
            var left = [Float](repeating: 0, count: 256)
            var right = [Float](repeating: 0, count: 256)
            var idle = 0
            while idle < 2_000_000 {
                let real = ring.render(left: &left, right: &right, frames: 256)
                let stats = ring.stats
                let consumed = Int(stats.renderedFrames + stats.skippedFrames + stats.flushedFrames)
                if real == 0 {
                    if consumed == total { return nil }
                    idle += 1
                    // The tail can sit under the start threshold for ever.
                    if total - consumed < 64, ring.queuedFrames == total - consumed { ring.startThresholdFrames = 1 }
                    await Task.yield()
                    continue
                }
                idle = 0
                // Only this thread moves the read position, so the frames
                // just rendered are the `real` frames ending at `consumed`.
                let first = consumed - real
                for frame in 0..<real {
                    let expected = Float(Self.value(first + frame)) / 32_768
                    if left[frame] != expected || right[frame] != -expected { return first + frame }
                }
            }
            return -1
        }
        await producer.value
        let firstBreak = await consumer.value
        #expect(firstBreak == nil, "the sequence broke at frame \(firstBreak ?? 0)")
        let stats = ring.stats
        #expect(stats.writtenFrames == UInt64(total))
        #expect(stats.renderedFrames + stats.skippedFrames == UInt64(total))
        #expect(stats.underruns > 0, "the consumer was meant to outrun the producer")
    }
}

/// The ring, the governor and the pacer together, on a simulated clock: the
/// producer ticks the way the gameplay view does and the consumer pulls the
/// way the hardware does. These are the regression tests for the build 57
/// report ("audio janked" on an NES title).
struct AudioPipelineSimulationTests {
    private struct Outcome {
        var underruns: UInt64
        var starvedFrames: UInt64
        var dropped: Int
        var produced: Int
        /// Queue depth sampled just before each producer tick, once playing.
        var depthsBeforeTick: [Int]
        var underrunsAtEnd: UInt64 { underruns }
    }

    /// Runs `seconds` of simulated play. `tickTimes` gives the instant of
    /// each 60 Hz timer fire; the audio hardware pulls `ioFrames` at a time.
    private static func simulate(
        sampleRate: Double = 48_000,
        fps: Double = 1_008_307_711.0 / 16_777_215.0,
        audioPerFrame: Double? = nil,
        ioFrames: Int = 256,
        tickTimes: [Double]
    ) throws -> (Outcome, AudioRing) {
        let governor = AudioQueueGovernor()
        let ring = try #require(AudioRing(
            capacityFrames: Int(sampleRate),
            startThresholdFrames: governor.startFrames(sampleRate: sampleRate, framesPerSecond: fps)
        ))
        var pacer = FramePacer()
        var owedAudio = 0.0
        var outcome = Outcome(underruns: 0, starvedFrames: 0, dropped: 0, produced: 0, depthsBeforeTick: [])
        var left = [Float](repeating: 0, count: ioFrames)
        var right = [Float](repeating: 0, count: ioFrames)
        let ioPeriod = Double(ioFrames) / sampleRate
        var nextPull = ioPeriod
        let silence = [Int16](repeating: 0, count: 8_192)

        for now in tickTimes {
            while nextPull <= now {
                ring.render(left: &left, right: &right, frames: ioFrames)
                nextPull += ioPeriod
            }
            if ring.stats.isPlaying { outcome.depthsBeforeTick.append(ring.queuedFrames) }
            let frames = pacer.framesToRun(at: now, framesPerSecond: fps)
            for _ in 0..<frames {
                owedAudio += audioPerFrame ?? sampleRate / fps
                let chunk = Int(owedAudio)
                owedAudio -= Double(chunk)
                let plan = governor.plan(
                    queuedFrames: ring.queuedFrames, incomingFrames: chunk, sampleRate: sampleRate, framesPerSecond: fps
                )
                outcome.produced += chunk
                outcome.dropped += plan.dropFrames
                ring.write(interleavedStereo: silence, frames: plan.keepFrames)
            }
        }
        outcome.underruns = ring.stats.underruns
        outcome.starvedFrames = ring.stats.starvedFrames
        return (outcome, ring)
    }

    /// 60 Hz timer fires with bounded jitter that does not accumulate, the
    /// way a run-loop timer on a busy main thread behaves.
    private static func jitteredTicks(seconds: Double, jitter: Double, seed: UInt64, startingAt start: Double = 0) -> [Double] {
        var generator = SeededGenerator(seed: seed)
        return (0..<Int(seconds * 60)).map { tick in
            start + Double(tick) / 60 + Double.random(in: 0...jitter, using: &generator)
        }
    }

    @Test func steadyPlayNeverUnderrunsAndNeverDrops() throws {
        // Five minutes of NES at 60.0998 Hz with every tick up to 12 ms late.
        let (outcome, _) = try Self.simulate(tickTimes: Self.jitteredTicks(seconds: 300, jitter: 0.012, seed: 1))
        #expect(outcome.underruns == 0)
        #expect(outcome.starvedFrames == 0)
        #expect(outcome.dropped == 0)
        // Before each tick the queue holds about three video frames (799
        // audio frames each), give or take the jitter and the pacer's own
        // half-frame of rounding: never near empty, never near the ceiling.
        let depths = outcome.depthsBeforeTick
        #expect((depths.min() ?? 0) > 1_000, "min \(depths.min() ?? 0)")
        #expect((depths.max() ?? 0) < 3_600, "max \(depths.max() ?? 0)")
    }

    /// What build 57 could not do. The first frames of a session arrive
    /// unevenly — a step at launch, then nothing while the first picture is
    /// laid out — which used to leave the queue at zero for the rest of the
    /// session. The gate does not open until a full margin is waiting, so a
    /// slow start costs nothing afterwards.
    @Test func aSlowStartLeavesAFullMarginBehindIt() throws {
        var ticks = [0.0]
        ticks += Self.jitteredTicks(seconds: 60, jitter: 0.008, seed: 2, startingAt: 0.180)
        let (outcome, _) = try Self.simulate(tickTimes: ticks)
        #expect(outcome.underruns == 0)
        #expect(outcome.dropped == 0)
        #expect((outcome.depthsBeforeTick.min() ?? 0) > 1_000, "min \(outcome.depthsBeforeTick.min() ?? 0)")
    }

    /// A late tick the pacer can make up in one go (three frames, 50 ms)
    /// must not reach the bottom of the queue at all.
    @Test func aStallThePacerCanCatchUpIsNotAudible() throws {
        var ticks = Self.jitteredTicks(seconds: 10, jitter: 0.002, seed: 3)
        // Two timer fires lost at the five-second mark: 50 ms between ticks.
        ticks.removeSubrange(300..<302)
        let (outcome, _) = try Self.simulate(tickTimes: ticks)
        #expect(outcome.underruns == 0)
        #expect(outcome.dropped == 0)
    }

    /// A stall longer than the margin is one gap — one underrun, bounded
    /// silence — after which the queue is back at its full depth rather than
    /// hovering at empty.
    @Test func aLongStallIsOneUnderrunAndThenAFullQueueAgain() throws {
        var ticks = Self.jitteredTicks(seconds: 30, jitter: 0.004, seed: 4)
        // 200 ms with no timer fire at the ten-second mark.
        ticks.removeSubrange(600..<611)
        let (outcome, _) = try Self.simulate(tickTimes: ticks)
        #expect(outcome.underruns == 1)
        // The gap is the stall less the margin, plus the rebuffer: well
        // under a quarter of a second, and it does not recur.
        #expect(outcome.starvedFrames > 0)
        #expect(outcome.starvedFrames < 12_000, "starved \(outcome.starvedFrames)")
        let afterRecovery = outcome.depthsBeforeTick.suffix(60 * 15)
        #expect((afterRecovery.min() ?? 0) > 1_500, "min after recovery \(afterRecovery.min() ?? 0)")
    }

    /// PCSX-ReARMed's SPU makes 0.32 % more audio than its declared frame
    /// rate accounts for. The surplus has nowhere to go but the ceiling, and
    /// it is trimmed there — never an underrun, and a fraction of a percent.
    @Test func aCoreThatOverproducesIsTrimmedAtTheCeilingWithoutUnderruns() throws {
        let (outcome, ring) = try Self.simulate(
            sampleRate: 44_100, fps: 60, audioPerFrame: 44_100 / 59.81,
            tickTimes: Self.jitteredTicks(seconds: 300, jitter: 0.004, seed: 5)
        )
        #expect(outcome.underruns == 0)
        #expect(outcome.dropped > 0)
        #expect(Double(outcome.dropped) / Double(outcome.produced) < 0.005)
        #expect(ring.queuedFrames <= AudioQueueGovernor().ceilingFrames(sampleRate: 44_100, framesPerSecond: 60))
    }

    /// A 50 Hz PAL core on the 60 Hz timer: one tick in six runs no frame.
    @Test func aPalCoreOnTheSixtyHertzTimerPlaysWithoutGaps() throws {
        let (outcome, _) = try Self.simulate(fps: 50, tickTimes: Self.jitteredTicks(seconds: 120, jitter: 0.004, seed: 6))
        #expect(outcome.underruns == 0)
        #expect(outcome.dropped == 0)
    }
}

/// Deterministic so the simulations cannot flake.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
