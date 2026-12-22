@testable import EmulatorKit
import Foundation
import Testing

/// The queue-governing logic behind issue #2 ("audio lags video by seconds on
/// PlayStation"). Pure: no audio hardware, no core.
struct AudioQueueGovernorTests {
    private let governor = AudioQueueGovernor(ceilingVideoFrames: 5)

    @Test func ceilingIsFiveVideoFramesAtTheCoreTiming() {
        // 44.1 kHz PlayStation at 59.94 Hz: one frame is 735.7 audio frames.
        #expect(governor.ceilingFrames(sampleRate: 44_100, framesPerSecond: 59.94) == 3_679)
        // 48 kHz at 60 Hz: 800 per frame.
        #expect(governor.ceilingFrames(sampleRate: 48_000, framesPerSecond: 60) == 4_000)
        // 50 Hz PAL has longer frames, so the ceiling in audio frames rises.
        #expect(governor.ceilingFrames(sampleRate: 48_000, framesPerSecond: 50) == 4_800)
    }

    @Test func unknownTimingStillYieldsAFiniteCeiling() {
        #expect(governor.ceilingFrames(sampleRate: 0, framesPerSecond: 0) == 4_000)
        #expect(governor.ceilingFrames(sampleRate: 44_100, framesPerSecond: -1) == 3_675)
    }

    @Test func theDefaultsLeaveTwoFramesOfHeadroomAboveTheStartThreshold() {
        let defaults = AudioQueueGovernor()
        #expect(defaults.startVideoFrames == 4)
        #expect(defaults.ceilingVideoFrames == 6)
        // FCEUmm NTSC: 48 kHz at 60.0998 Hz is 798.7 audio frames per video frame.
        let fps = 1_008_307_711.0 / 16_777_215.0
        #expect(defaults.startFrames(sampleRate: 48_000, framesPerSecond: fps) == 3_195)
        #expect(defaults.ceilingFrames(sampleRate: 48_000, framesPerSecond: fps) == 4_792)
        // Unknown timing falls back to 48 kHz at 60 Hz, as the ceiling does.
        #expect(defaults.startFrames(sampleRate: 0, framesPerSecond: 0) == 3_200)
    }

    @Test func theStartThresholdNeverExceedsTheCeiling() {
        // Otherwise the queue could never fill far enough to start playing.
        let inverted = AudioQueueGovernor(ceilingVideoFrames: 2, startVideoFrames: 4)
        #expect(inverted.startFrames(sampleRate: 48_000, framesPerSecond: 60) == 1_600)
    }

    @Test func everythingIsKeptWhileTheQueueIsUnderTheCeiling() {
        let plan = governor.plan(queuedFrames: 1_600, incomingFrames: 800, sampleRate: 48_000, framesPerSecond: 60)
        #expect(plan == .init(keepFrames: 800, dropFrames: 0))
    }

    @Test func aChunkThatWouldCrossTheCeilingIsTrimmedToFit() {
        // Ceiling 4000, 3500 queued: only 500 of the 800 fit.
        let plan = governor.plan(queuedFrames: 3_500, incomingFrames: 800, sampleRate: 48_000, framesPerSecond: 60)
        #expect(plan == .init(keepFrames: 500, dropFrames: 300))
    }

    @Test func aFullQueueDropsTheWholeChunk() {
        let atCeiling = governor.plan(queuedFrames: 4_000, incomingFrames: 800, sampleRate: 48_000, framesPerSecond: 60)
        #expect(atCeiling == .init(keepFrames: 0, dropFrames: 800))
        let past = governor.plan(queuedFrames: 40_000, incomingFrames: 800, sampleRate: 48_000, framesPerSecond: 60)
        #expect(past == .init(keepFrames: 0, dropFrames: 800))
    }

    @Test func nothingIncomingIsANoOp() {
        #expect(governor.plan(queuedFrames: 0, incomingFrames: 0, sampleRate: 48_000, framesPerSecond: 60)
            == .init(keepFrames: 0, dropFrames: 0))
    }

    /// The failure that shipped: a 59.94 Hz core stepped at a flat 60 Hz for
    /// five minutes. Without governing the backlog reaches 18 000 frames
    /// (0.3 s) and keeps climbing; with it the queue never exceeds the ceiling.
    @Test func theQueueCannotDriftPastTheCeilingOverFiveMinutes() {
        let sampleRate = 44_100.0
        let fps = 59.94
        let perStep = 736 // what the core hands over each retro_run
        let playedPerTick = sampleRate / 60 // what the hardware drains per 60 Hz tick
        var queued = 0.0
        var dropped = 0
        var peak = 0.0
        for _ in 0..<(60 * 300) {
            let plan = governor.plan(
                queuedFrames: Int(queued), incomingFrames: perStep, sampleRate: sampleRate, framesPerSecond: fps
            )
            dropped += plan.dropFrames
            queued += Double(plan.keepFrames)
            peak = max(peak, queued)
            queued = max(0, queued - playedPerTick)
        }
        let ceiling = Double(governor.ceilingFrames(sampleRate: sampleRate, framesPerSecond: fps))
        #expect(peak <= ceiling)
        #expect(dropped > 0, "a 60 Hz timer on a 59.94 Hz core overproduces, and the surplus must be discarded")
        // The surplus is 0.1 % of production, not a steady stream of gaps.
        #expect(Double(dropped) / Double(perStep * 60 * 300) < 0.002)
    }

    /// The fault build 58 removed, as arithmetic. Builds 53–57 took the queue
    /// depth from `.dataPlayedBack` completions, which fire once the output
    /// *device* has played a buffer, so the depth counted everything still in
    /// flight through the route as if it were backlog. The Apple TV's HDMI
    /// route reports 80 ms; the ceiling was five video frames, 83 ms. A
    /// governor told that has about 3 ms to work with. In this model it
    /// settles into refusing one tick's audio in every six, and the hardware
    /// runs dry for that tick: a 17 ms dropout ten times a second. Told the
    /// truth — what the ring reports — the same governor discards nothing
    /// and the output never runs dry.
    @Test func countingTheRoutesLatencyAsBacklogDiscardsAudioAndStarvesTheQueue() {
        func play(routeLatency: Double) -> (droppedShare: Double, ticksWithAGapShare: Double) {
            let sampleRate = 48_000.0, fps = 60.0
            let step = 80, pull = 240, chunk = 800          // one loop step is 80 audio frames
            let latencyPulls = Int((routeLatency * sampleRate / Double(pull)).rounded())
            var queue = 1_600                               // the 33 ms of priming silence
            var renderedPerPull: [Int] = []
            var produced = 0, dropped = 0, ticks = 0, ticksWithAGap = 0
            var ranDrySinceTheLastTick = false
            for elapsed in stride(from: step, through: Int(sampleRate) * 20, by: step) {
                if elapsed % pull == 0 {
                    let taken = min(queue, pull)
                    queue -= taken
                    renderedPerPull.append(taken)
                    if taken < pull { ranDrySinceTheLastTick = true }
                }
                if elapsed % chunk == 0 {
                    let inFlight = renderedPerPull.suffix(latencyPulls).reduce(0, +)
                    let plan = governor.plan(
                        queuedFrames: queue + inFlight, incomingFrames: chunk, sampleRate: sampleRate, framesPerSecond: fps
                    )
                    if elapsed > Int(sampleRate) {           // past the start-up second
                        ticks += 1
                        if ranDrySinceTheLastTick { ticksWithAGap += 1 }
                        produced += chunk
                        dropped += plan.dropFrames
                    }
                    ranDrySinceTheLastTick = false
                    queue += plan.keepFrames
                }
            }
            return (Double(dropped) / Double(produced), Double(ticksWithAGap) / Double(ticks))
        }

        let measuredAtTheQueue = play(routeLatency: 0)
        #expect(measuredAtTheQueue.droppedShare == 0)
        #expect(measuredAtTheQueue.ticksWithAGapShare == 0)

        let measuredThroughHDMI = play(routeLatency: 0.080)
        #expect(abs(measuredThroughHDMI.droppedShare - 1.0 / 6) < 0.01, "dropped \(measuredThroughHDMI.droppedShare)")
        #expect(abs(measuredThroughHDMI.ticksWithAGapShare - 1.0 / 6) < 0.01, "gaps \(measuredThroughHDMI.ticksWithAGapShare)")
    }
}

struct FramePacerTests {
    @Test func theFirstTickRunsOneFrame() {
        var pacer = FramePacer()
        #expect(pacer.framesToRun(at: 10, framesPerSecond: 60) == 1)
    }

    @Test func aSixtyHertzTimerRunsASixtyHertzCoreOncePerTick() {
        var pacer = FramePacer()
        var now = 0.0
        var frames = 0
        for _ in 0..<600 {
            frames += pacer.framesToRun(at: now, framesPerSecond: 60)
            now += 1.0 / 60
        }
        #expect(frames == 600)
    }

    @Test func jitterDoesNotCauseSkipsAndDoubles() {
        var pacer = FramePacer()
        var counts: [Int: Int] = [:]
        var generator = SeededGenerator(seed: 7)
        for tick in 0..<1_200 {
            // A run-loop timer fires near fixed instants; each fire lands up
            // to a millisecond early or late, but the error does not carry
            // from one tick to the next.
            let now = Double(tick) / 60 + Double.random(in: -0.001...0.001, using: &generator)
            counts[pacer.framesToRun(at: now, framesPerSecond: 60), default: 0] += 1
        }
        #expect(counts[1] == 1_200, "every tick should run exactly one frame: \(counts)")
    }

    @Test func aPalCoreOnASixtyHertzTimerRunsFiftyFramesASecond() {
        var pacer = FramePacer()
        var now = 0.0
        var frames = 0
        for _ in 0..<(60 * 10) {
            frames += pacer.framesToRun(at: now, framesPerSecond: 50)
            now += 1.0 / 60
        }
        #expect(abs(frames - 500) <= 1)
    }

    @Test func anNtscCoreOnASixtyHertzTimerSkipsOneTickInAThousand() {
        var pacer = FramePacer()
        var now = 0.0
        var frames = 0
        for _ in 0..<(60 * 100) {
            frames += pacer.framesToRun(at: now, framesPerSecond: 59.94)
            now += 1.0 / 60
        }
        #expect(abs(frames - 5_994) <= 1)
    }

    @Test func aLateTickCatchesUp() {
        var pacer = FramePacer()
        _ = pacer.framesToRun(at: 0, framesPerSecond: 60)
        // Two ticks' worth of time passed (a dropped timer fire).
        #expect(pacer.framesToRun(at: 2.0 / 60, framesPerSecond: 60) == 2)
        #expect(pacer.framesToRun(at: 3.0 / 60, framesPerSecond: 60) == 1)
    }

    @Test func aStallIsCappedAndTheSurplusForgotten() {
        var pacer = FramePacer(maxFramesPerTick: 3, restartGap: 0.25)
        _ = pacer.framesToRun(at: 0, framesPerSecond: 60)
        // 100 ms late: six frames owed, three run, the rest dropped.
        #expect(pacer.framesToRun(at: 0.1, framesPerSecond: 60) == 3)
        #expect(pacer.framesToRun(at: 0.1 + 1.0 / 60, framesPerSecond: 60) == 1)
    }

    @Test func aLongGapOrAResetRestartsAtOneFrame() {
        var pacer = FramePacer()
        _ = pacer.framesToRun(at: 0, framesPerSecond: 60)
        #expect(pacer.framesToRun(at: 5, framesPerSecond: 60) == 1)
        _ = pacer.framesToRun(at: 5 + 1.0 / 60, framesPerSecond: 60)
        pacer.reset()
        #expect(pacer.framesToRun(at: 5 + 2.0 / 60, framesPerSecond: 60) == 1)
    }

    @Test func unknownRateFallsBackToSixty() {
        var pacer = FramePacer()
        var now = 0.0
        var frames = 0
        for _ in 0..<120 {
            frames += pacer.framesToRun(at: now, framesPerSecond: 0)
            now += 1.0 / 60
        }
        #expect(frames == 120)
    }
}

/// Deterministic so the jitter test cannot flake.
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
