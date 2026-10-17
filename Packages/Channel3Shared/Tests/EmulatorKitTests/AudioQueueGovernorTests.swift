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
