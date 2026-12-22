import Foundation

/// Keeps the audio output queue from growing without bound.
///
/// Every `retro_run` hands the frontend one video frame's worth of audio. If
/// the frontend calls `retro_run` even slightly more often than the core's
/// declared frame rate (a 59.94 Hz core stepped by a flat 60 Hz timer, a
/// 50 Hz PAL disc stepped at 60 Hz), it produces more audio than wall-clock
/// time can play, and whatever is not yet played is delay the user hears.
/// Over minutes that delay reaches seconds. The pacing fix is `FramePacer`;
/// this type is the backstop that makes it impossible for the queue to drift
/// past a ceiling even when pacing is imperfect (timer jitter, a core whose
/// audio-per-frame does not quite match `sample_rate / fps`).
///
/// It is deliberately pure: callers pass what is already queued but unplayed
/// and what the core just produced, and get back how much of the new chunk
/// to schedule. The newest samples are the ones kept, because they are the
/// ones that belong with the frame on screen.
public struct AudioQueueGovernor: Equatable, Sendable {
    /// The most audio allowed to sit unplayed, in video frames of the core's
    /// declared rate: two frames above `startVideoFrames`, which is where the
    /// queue peaks in steady play. That leaves room for a late tick's
    /// catch-up frames before anything is trimmed. Six frames is 100 ms at
    /// 60 Hz — still inside what lip-sync tolerates, and a hundredth of the
    /// multi-second lag this replaced.
    public var ceilingVideoFrames: Double
    /// How much must be queued before the output starts playing, and before
    /// it restarts after running dry, in video frames. In steady play the
    /// queue then swings between this and one frame less, so the slack
    /// beneath it — three frames, 50 ms at 60 Hz — is exactly what
    /// `FramePacer` can catch up in one tick: a stall the pacer can repair
    /// does not reach the bottom of the queue.
    public var startVideoFrames: Double

    public init(ceilingVideoFrames: Double = 6, startVideoFrames: Double = 4) {
        self.ceilingVideoFrames = ceilingVideoFrames
        self.startVideoFrames = startVideoFrames
    }

    /// What to do with one step's audio.
    public struct Plan: Equatable, Sendable {
        /// Frames of the incoming chunk to schedule, taken from its end.
        public var keepFrames: Int
        /// Frames of the incoming chunk to discard, from its start.
        public var dropFrames: Int

        public init(keepFrames: Int, dropFrames: Int) {
            self.keepFrames = keepFrames
            self.dropFrames = dropFrames
        }
    }

    /// The ceiling in audio frames for the given timing. Unknown timing
    /// (a core that has not declared it) falls back to 60 Hz so the ceiling
    /// is always finite.
    public func ceilingFrames(sampleRate: Double, framesPerSecond: Double) -> Int {
        frames(videoFrames: ceilingVideoFrames, sampleRate: sampleRate, framesPerSecond: framesPerSecond)
    }

    /// The output's start threshold in audio frames for the given timing,
    /// with the same fallbacks as `ceilingFrames`. Never more than the
    /// ceiling, or the queue could not fill far enough to start.
    public func startFrames(sampleRate: Double, framesPerSecond: Double) -> Int {
        min(
            frames(videoFrames: startVideoFrames, sampleRate: sampleRate, framesPerSecond: framesPerSecond),
            ceilingFrames(sampleRate: sampleRate, framesPerSecond: framesPerSecond)
        )
    }

    private func frames(videoFrames: Double, sampleRate: Double, framesPerSecond: Double) -> Int {
        let fps = framesPerSecond > 0 ? framesPerSecond : 60
        let rate = sampleRate > 0 ? sampleRate : 48_000
        return max(1, Int((rate / fps * videoFrames).rounded()))
    }

    /// Decides how much of `incomingFrames` fits under the ceiling given
    /// `queuedFrames` already scheduled but unplayed.
    public func plan(
        queuedFrames: Int,
        incomingFrames: Int,
        sampleRate: Double,
        framesPerSecond: Double
    ) -> Plan {
        guard incomingFrames > 0 else { return Plan(keepFrames: 0, dropFrames: 0) }
        let ceiling = ceilingFrames(sampleRate: sampleRate, framesPerSecond: framesPerSecond)
        let room = max(0, ceiling - max(0, queuedFrames))
        let keep = min(incomingFrames, room)
        return Plan(keepFrames: keep, dropFrames: incomingFrames - keep)
    }
}

/// Decides how many core frames to run on each tick of a fixed-rate timer so
/// that the core advances at *its* declared frame rate, not the timer's.
///
/// tvOS gives the gameplay view a 60 Hz timer. Cores do not run at 60 Hz:
/// NTSC consoles declare 59.94 or 60.10, PAL discs 50, Game Boy 59.73. Stepping
/// every tick regardless produces audio faster or slower than real time, and
/// the difference accumulates as delay (or starvation). This accumulator owes
/// the core `elapsed × fps` frames per tick and runs the nearest whole number,
/// so over any interval the number of frames run matches wall-clock time.
///
/// Pure: it is fed the time of each tick and never reads a clock itself.
public struct FramePacer: Equatable, Sendable {
    /// The most frames to run on one tick. A late tick is caught up, but a
    /// long stall (debugger, a modal, the app returning from the background)
    /// must not turn into a burst that would itself produce a burst of audio.
    public var maxFramesPerTick: Int
    /// A gap longer than this is treated as a restart rather than a stall to
    /// catch up on: the next tick runs exactly one frame.
    public var restartGap: TimeInterval

    private var owedFrames: Double = 0
    private var lastTick: TimeInterval?

    public init(maxFramesPerTick: Int = 3, restartGap: TimeInterval = 0.25) {
        self.maxFramesPerTick = maxFramesPerTick
        self.restartGap = restartGap
    }

    /// Forget the previous tick, so the next one runs a single frame. Call on
    /// resume so the paused interval is not caught up on.
    public mutating func reset() {
        owedFrames = 0
        lastTick = nil
    }

    /// How many frames to run for a tick at `now` (seconds on any monotonic
    /// or wall clock; only differences matter). `framesPerSecond` is the
    /// core's current declared rate; 0 or negative falls back to 60.
    public mutating func framesToRun(at now: TimeInterval, framesPerSecond: Double) -> Int {
        let fps = framesPerSecond > 0 ? framesPerSecond : 60
        defer { lastTick = now }
        guard let lastTick, now - lastTick >= 0, now - lastTick <= restartGap else {
            owedFrames = 0
            return 1
        }
        owedFrames += (now - lastTick) * fps
        // Round to nearest so ordinary timer jitter (a tick a few hundred
        // microseconds early or late) still runs one frame per tick; the
        // remainder carries so the long-run rate is exact.
        let frames = min(maxFramesPerTick, max(0, Int((owedFrames + 0.5).rounded(.down))))
        // Hitting the cap means a stall: the surplus is dropped, not banked,
        // because catching it up in instalments would replay the stall as a
        // sustained speed-up (and a burst of audio).
        owedFrames = frames == maxFramesPerTick ? 0 : owedFrames - Double(frames)
        return frames
    }
}
