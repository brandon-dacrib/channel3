# Audio timing learnings

What fixing "audio lags video by seconds on PlayStation" (issue #2, reported
against build 52) taught about driving a libretro core's audio from a tvOS
frontend. Companion to
[`core-verification-learnings.md`](core-verification-learnings.md). Read it
before touching `LibretroAudioPlayer`, the gameplay clock in `LibraryView`, or
anything that calls `LibretroSession.step`.

## 1. An unbounded queue turns every rate mismatch into delay

A libretro core hands the frontend one video frame's worth of audio per
`retro_run`. The original player scheduled each chunk onto an
`AVAudioPlayerNode` and forgot about it. That is correct only if the frontend
calls `retro_run` at *exactly* the rate the hardware drains the queue. Any
surplus — however small — never leaves the queue, and everything in the queue
is delay the user hears.

The surplus was not small. The gameplay view stepped every core from a fixed
60 Hz `Timer`, and almost no core runs at 60 Hz:

| Core | Declared fps | Audio produced per second at 60 steps/s | Lag after 5 min |
| --- | --- | --- | --- |
| PCSX-ReARMed, NTSC disc | 60.00 (machine runs 59.81) | +0.32 % | ~1 s |
| PCSX-ReARMed, PAL disc | 50.00 (machine 49.75) | +20 % | 60 s |
| Gambatte | 59.73 | +0.45 % | 1.4 s |
| FCEUmm, NTSC | 60.10 | −0.17 % | starvation, not lag |

PCSX-ReARMed is a special case worth knowing: with
`pcsx_rearmed_fractional_framerate` at its default `auto` it declares an
integer 60 or 50 (`psxGetFps`), while its SPU produces samples for the real
machine rate (`FPS_FRACTIONAL_NTSC` ≈ 59.81, `_PAL` ≈ 49.75). So even a
perfectly paced NTSC disc overproduces by a third of a percent, and a PAL disc
stepped at the display's 60 Hz is a fifth too fast — the "several seconds"
in the report. "Slightly on other cores" is the 0.1–0.5 % cases. The fix has
two halves, and both are needed: pacing alone cannot absorb a core whose
audio does not match its own declared timing, and governing alone would hold
a PAL disc's 20 % surplus down only by discarding a fifth of its audio.

## 2. Pace from the core's fps, not the display's

`retro_system_timing.fps` was captured by the host and never exposed. It now is
(`channel3_libretro_frames_per_second`, `LibretroSession.framesPerSecond`), and
the host follows `RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO` so a core that changes
timing mid-game (PCSX-ReARMed switching to a PAL disc) updates both the frame
rate and the sample rate.

`FramePacer` is the pure type that turns a 60 Hz tick into the right number of
`step` calls: it owes the core `elapsed × fps` frames per tick and runs the
nearest whole number. On a 59.94 Hz core that is one frame per tick with one
tick in a thousand running none; on a 50 Hz core, one tick in six. Two
details matter:

- **Round to nearest, not down.** A main-thread timer lands up to a
  millisecond early or late. Rounding down turns that jitter into 0-then-2
  patterns (a dropped frame followed by a doubled one) on every hiccup.
  Rounding to nearest absorbs it; `FramePacerTests.jitterDoesNotCauseSkipsAndDoubles`
  pins this with ±1 ms non-accumulating jitter.
- **Cap the catch-up and forget the surplus.** A stall (modal, debugger,
  background) must not be replayed as a burst of frames — that is also a burst
  of audio. Three frames per tick is the cap; hitting it zeroes the debt. A gap
  over 250 ms is treated as a restart.

The view keeps its 60 Hz `Timer`; the pacer decides how many frames each tick
runs (0–3). That is the only change to the gameplay clock path. A side
benefit: because the pacer works from elapsed time, the step rate no longer
depends on how many timer ticks arrive — a second subscription to the clock
(SwiftUI re-initialises the view struct, and with it a `let` publisher, on
every parent update) would double the old loop's rate and cannot double this
one.

## 3. Govern the queue anyway

Pacing matches production to wall-clock time; it cannot match it to the audio
hardware's clock, and it cannot help a core whose audio-per-frame does not
equal `sample_rate / fps` on every frame. `AudioQueueGovernor` is the
backstop: before scheduling a step's audio it asks how much is still unplayed
and trims the chunk so the queue never exceeds **five video frames** at the
core's timing (83 ms at 60 Hz; 3 679 frames at 44.1 kHz / 59.94 Hz). The newest
samples are the ones kept, because they belong with the frame on screen.

With pacing correct the governor should almost never act. That is why
`LibretroSession.audioFramesDropped` exists: a handful over a session is
jitter; a steady climb means pacing is wrong and the governor is hiding it.
The on-device test asserts drops stay under 1 % of production for exactly
this reason.

## 4. Measure the queue with completion callbacks, not `playerTime`

The obvious depth measurement is `scheduled − player.playerTime.sampleTime`.
It is wrong after the first underrun: the player's time keeps advancing while
it renders silence, so from then on the queue reads shallower than it is —
by the length of every gap, forever. The player counts frames through
`scheduleBuffer(_:completionCallbackType: .dataPlayedBack)` instead. Those
callbacks arrive on an audio-owned queue, so the counters live behind an
`OSAllocatedUnfairLock`, and a generation number bumped on every flush makes
callbacks from discarded buffers inert (`AVAudioPlayerNode.stop()` clears
scheduled buffers; whether it then calls their completions is not something
to depend on).

## 5. Prime the queue, or the fix is crackle

A bounded queue that starts empty hovers at zero to one frame, and then every
late tick is an audible gap. The player schedules 33 ms of silence whenever
playback starts or resumes, so the nominal depth sits at two to three frames
with the ceiling one to two frames above it. 33 ms of constant audio lag is
well under what lip-sync notices (broadcast tolerance is roughly +45/−125 ms);
the multi-second lag this replaced was not.

## 6. Flush on pause, and drain audio even without a frame

- `pauseGameplay` suspends the audio output (stop, discard, pause the engine)
  and `resumeGameplay` restarts it from a re-primed queue and resets the
  pacer. The paused interval is not owed to the core. This also covers the
  scene going inactive, which routes through `pauseGameplay`.
- `channel3_libretro_run_inputs` reports "ran" as "has a frame". `step` used
  to return before draining audio when that was false, which the test
  fixture (it draws nothing) exposed. Audio is now drained every step
  regardless; a real core that produced sound without a picture would
  otherwise have queued it silently.
- A sample-rate change (`SET_SYSTEM_AV_INFO`) reopens the output at the new
  rate rather than playing the new samples at the old one.

## 7. Request a small I/O buffer

`AVAudioSession.setPreferredIOBufferDuration(0.005)` is advisory and cheap; it
lowers the fixed output latency beneath the queue. It is wrapped in `try?`
because a refusal costs nothing but latency.

## 8. How it is tested

- `AudioQueueGovernorTests` — ceilings at PlayStation, 48 kHz, and PAL
  timing; trim-to-fit; drop-when-full; and a five-minute simulation of the
  shipped failure (59.94 Hz core, 60 Hz ticks) showing the queue never passes
  the ceiling and the discard rate is 0.1 %.
- `FramePacerTests` — one frame per tick at 60/60; 500 frames in ten seconds
  at 50 Hz; 5 994 in a hundred at 59.94; jitter without skips or doubles;
  catch-up; the stall cap; restart after a gap.
- `SessionAudioTimingTests` — the real host and session against the fixture
  core (now declaring 50 Hz and emitting one frame of silence per run) with a
  fake output: the declared timing is reported, each step's audio is
  scheduled, running 600 steps ahead of real time trims at exactly the
  ceiling, and suspend/resume reach the output.
- `ServerRomGameplayTests.testPlayStationAudioQueueStaysBoundedInRealTime` —
  on the Apple TV, pulls a PlayStation title from the paired RomM server and
  runs it paced for 60 s (`TVOS_AUDIO_SYNC_SECONDS` to lengthen), asserting
  the peak depth never exceeds the ceiling, the final depth is under 100 ms,
  frames rendered match `duration × fps` within 5 %, and the governor
  discarded under 1 %. Needs `ROMM_ORIGIN` and `ROMM_TOKEN` through
  `Scripts/test-tvos-device-cores.sh` with
  `TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/ServerRomGameplayTests/testPlayStationAudioQueueStaysBoundedInRealTime`.

What none of these prove: that the result *sounds* right. The simulator's
audio path is not the Apple TV's, and the unit tests use a fake output. Play a
PlayStation title on the device for five minutes and listen; that is the
qualification step, as it was for the original report.
