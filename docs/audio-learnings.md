# Audio timing learnings

What two audio faults taught about driving a libretro core's audio from a tvOS
frontend: "audio lags video by seconds on PlayStation" (issue #2, reported
against build 52) and "audio janked" on an NES title (reported against build
57, December 21, 2026 — the first fix's own defect, §4 and §9). Companion to
[`core-verification-learnings.md`](core-verification-learnings.md). Read it
before touching `LibretroAudioPlayer`, `AudioRing`, the gameplay clock in
`LibraryView`, or anything that calls `LibretroSession.step`.

The short version: pace the core from its own frame rate, bound the queue, and
**measure the queue where it is** — in memory the app owns — never by asking
the audio system what it has finished playing.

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
backstop: before queueing a step's audio it asks how much is still unplayed
and trims the chunk so the queue never exceeds **six video frames** at the
core's timing (100 ms at 60 Hz; 4 792 frames at 48 kHz / 60.10 Hz). The newest
samples are the ones kept, because they belong with the frame on screen.

With pacing correct the governor should almost never act. That is why
`LibretroSession.audioFramesDropped` exists: a handful over a session is
jitter; a steady climb means pacing is wrong and the governor is hiding it —
or, as §4 records, that the depth it is being told is wrong. The on-device
tests assert drops stay at zero for a queue fed at exactly real time, and
under 1 % for PlayStation.

The ceiling was five frames through build 57. It is six because the start
threshold (§5) is four and the queue needs two frames of headroom above where
it peaks, for a late tick's catch-up frames.

What neither the pacer nor the governor does is bend the audio to the
hardware's clock (RetroArch's dynamic rate control). The pacer follows the
wall clock and the DAC follows its own. At a mismatch of 50 parts per million
the queue's margin lasts about a quarter of an hour; then there is one
underrun and a rebuffer, or, in the other direction, the governor trims a few
samples a tick at the ceiling. If `underruns` climbs slowly and steadily on a
main thread that is not stalling, that is the cause and resampling is the fix.

## 4. Measure the queue where it is

There are three ways to learn how much audio is waiting, and two of them are
wrong.

**`scheduled − player.playerTime.sampleTime`** is wrong after the first
underrun: the player's time keeps advancing while it renders silence, so from
then on the queue reads shallower than it is — by the length of every gap,
forever.

**Completion callbacks** (`scheduleBuffer(_:completionCallbackType:)`,
counting frames scheduled minus frames completed) are what builds 53–57
shipped, with `.dataPlayedBack`. Apple defines that callback as firing when
the buffer "has finished playing", accounting for "(possibly significant)
latency in the audio playback device". So the count of frames "not yet played
back" is the player's queue **plus everything in flight through the output
route**, and the route is not small: the Apple TV's HDMI output reports
`AVAudioSession.outputLatency` of **80 ms** (§9). Against a ceiling of five
video frames — 83 ms — that leaves the governor about 3 ms of real queue to
permit. Modelled
(`AudioQueueGovernorTests.countingTheRoutesLatencyAsBacklogDiscardsAudioAndStarvesTheQueue`),
it settles into refusing one tick's audio in every six, and the hardware runs
dry for that tick: a 17 ms dropout ten times a second, on every core, with
`audioFramesDropped` climbing by a sixth of everything produced and nothing
watching it. A slower route (Bluetooth headphones, AirPlay speakers) is worse:
once the route's latency exceeds the ceiling the governor discards nearly
everything.

`.dataRendered` would have excluded the route. It would still have been an
inference, a whole buffer coarse, delivered on someone else's queue — and it
still could not say when the queue ran dry.

**Counting it yourself** is right. Since build 58 the core's audio goes into
`AudioRing` (`LibretroHostC/AudioRing.c`), a single-producer,
single-consumer ring the main actor writes and an `AVAudioSourceNode` renders
from on the audio thread. The depth is frames written minus frames rendered:
exact to the frame, current to the last render call, and independent of the
route. The same structure yields what no callback could — a count of
underruns and of the silence they cost (`LibretroSession.audioUnderrunCount`,
`audioStarvedFrames`).

Two rules for the ring itself:

- **Neither side waits.** The render call runs on a real-time thread: no
  lock, no allocation, no Swift object traffic beyond reading one pointer.
  Indices are atomics; the producer only ever writes frames the consumer has
  released, so the two never touch the same sample. A flush is a marker the
  consumer honours on its next render, not a reset from the other thread.
- **The render block must not inherit the main actor.** `LibretroAudioPlayer`
  is `@MainActor`; a closure written inside one of its methods is too, and
  Swift 6 traps when the audio thread then calls it. The block is built in a
  `nonisolated static` function. `LibretroAudioPlayerTests` runs the real
  engine on the Mac so that trap, if it returns, happens in `swift test`.

## 5. Gate the output on a threshold; never play from empty

A bounded queue that starts empty hovers at zero to one frame, and then every
late tick is an audible gap. Builds 53–57 answered that by scheduling 33 ms of
silence whenever playback started. That fixes the depth at one instant only:
if the first ticks of a session arrive unevenly — a step at launch, then
nothing while the first picture is laid out — the priming is gone, and nothing
ever puts it back.

The ring gates its output instead:

- **Nothing plays until the start threshold is queued** — four video frames
  (`AudioQueueGovernor.startVideoFrames`; 67 ms at 60 Hz). Until then the
  render call outputs silence and leaves the queue alone.
- **Playback starts from exactly the threshold.** The chunk that crosses it
  can overshoot (a catch-up tick writes two or three frames at once), and
  whatever is queued when playback starts is the depth the queue holds from
  then on. The oldest surplus is skipped, so the delay is the same after every
  start and the peak stays clear of the ceiling.
- **Running dry closes the gate.** The remainder of that render call is
  silence, one underrun is counted, and playback does not resume until the
  queue is back at the threshold. A stall costs one gap and a rebuffer; it
  cannot leave the queue thin.

In steady play the queue then swings between three and four video frames. The
three frames beneath it are deliberate: three frames is what `FramePacer`
will catch up in a single tick, so any stall the pacer can repair does not
reach the bottom of the queue (`AudioPipelineSimulationTests`). The cost is
about 50–67 ms between a frame and its sound, plus the route; broadcast
lip-sync tolerance is roughly +45/−125 ms.

## 6. Flush on pause, and drain audio even without a frame

- `pauseGameplay` suspends the audio output (pause the engine, flush the
  ring) and `resumeGameplay` restarts it from an empty queue and resets the
  pacer; sound returns when four frames of fresh audio are waiting. The paused
  interval is not owed to the core. This also covers the scene going inactive,
  which routes through `pauseGameplay`.
- `channel3_libretro_run_inputs` reports "ran" as "has a frame". `step` used
  to return before draining audio when that was false, which the test
  fixture (it draws nothing) exposed. Audio is now drained every step
  regardless; a real core that produced sound without a picture would
  otherwise have queued it silently.
- A sample-rate change (`SET_SYSTEM_AV_INFO`) reopens the output at the new
  rate rather than playing the new samples at the old one.
- A route change stops the engine (`AVAudioEngineConfigurationChange`) and
  leaves the nodes connected. The player restarts it; before build 58 the game
  stayed silent until the next pause and resume.

## 7. Request a small I/O buffer

`AVAudioSession.setPreferredIOBufferDuration(0.005)` is advisory and cheap; it
lowers the fixed output latency beneath the queue. It is wrapped in `try?`
because a refusal costs nothing but latency.

## 8. How it is tested

- `AudioRingTests` — the ring driven the way the audio thread drives it: the
  gate stays shut below the threshold, playback starts from exactly the
  threshold, running dry is one underrun followed by a rebuffer, a flush
  empties the queue at once and is not an underrun, a write that does not fit
  is refused rather than wrapped, and two real threads hammering it never
  break the sample sequence.
- `AudioPipelineSimulationTests` — ring, governor and pacer on a simulated
  clock with a jittered 60 Hz ticker and a 256-frame hardware pull: five
  minutes of NES timing with no underrun and nothing dropped; a slow start
  that leaves a full margin behind it; a 50 ms stall that is inaudible; a
  200 ms stall that is exactly one underrun; PlayStation's 0.32 % surplus
  trimmed at the ceiling; a PAL core.
- `AudioQueueGovernorTests` — ceilings and start thresholds at NES,
  PlayStation, 48 kHz, and PAL timing; trim-to-fit; drop-when-full; and a
  five-minute simulation of the first shipped failure (59.94 Hz core, 60 Hz
  ticks).
- `FramePacerTests` — one frame per tick at 60/60; 500 frames in ten seconds
  at 50 Hz; 5 994 in a hundred at 59.94; jitter without skips or doubles;
  catch-up; the stall cap; restart after a gap.
- `SessionAudioTimingTests` — the real host and session against the fixture
  core (50 Hz, one frame of silence per run) with a fake output: the declared
  timing is reported, the start threshold follows it, each step's audio is
  queued, running 600 steps ahead of real time stops at exactly the ceiling,
  the output's underruns surface on the session, frames an output refuses are
  counted as dropped, and suspend/resume reach the output.
- `LibretroAudioPlayerTests` — the real player on the Mac's audio device,
  silence only: the engine starts, the hardware pulls, pause empties the queue.
- `AudioOutputDeviceTests.testAudioQueueHoldsItsDepthOnThisAudioRoute` — on
  the Apple TV, content-free and silent: the real player fed at NES timing
  from a 60 Hz ticker for 20 s (`TVOS_AUDIO_ROUTE_SECONDS`). Asserts the
  hardware rendered what was produced, nothing was dropped, the queue never
  ran dry without the ticker itself stalling, and the depth stayed between one
  frame and the ceiling. It prints the route and its latency. **A sleeping
  Apple TV voids it** — see §9. Run with
  `TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/AudioOutputDeviceTests`
  through `Scripts/test-tvos-device-cores.sh`; it needs no credentials.
- `ServerRomGameplayTests.testPlayStationAudioQueueStaysBoundedInRealTime` —
  on the Apple TV, pulls a PlayStation title from the paired RomM server and
  runs it paced for 60 s (`TVOS_AUDIO_SYNC_SECONDS` to lengthen), asserting
  the peak depth never exceeds the ceiling, frames rendered match
  `duration × fps` within 5 %, the governor discarded under 1 %, and the queue
  did not run dry more often than the loop stalled. Needs `ROMM_ORIGIN` and
  `ROMM_TOKEN`.

What none of these prove: that the result *sounds* right. Play a title on the
device for five minutes and listen; that is the qualification step.

## 9. The December 2026 report: what was measured and what was not

The report was a phone recording of an NES title on the Apple TV, build 57,
with "audio janked". What is known, in order of how well:

- **Measured.** The Apple TV 4K's route is `HDMIOutput`, two channels, with
  `AVAudioSession.outputLatency` = 80.0 ms and a granted I/O buffer of 5.0 ms
  (tvOS 27.2.1, December 21, 2026; `AudioOutputDeviceTests` prints it).
- **Documented.** `.dataPlayedBack` includes the playback device's latency
  (`AVAudioPlayerNode.h`).
- **Derived.** Those two facts and the 83 ms ceiling give the dropout pattern
  in §4. It matches the complaint and it is in the code path every core
  shares, which is why it is recorded as the cause.
- **Not measured.** The old accounting was never observed misbehaving on the
  device. A probe that replayed it there ran only while the Apple TV was
  asleep, and that voids it (below). On the simulator, whose route reports
  0.1 ms, the old accounting discards 0.2–0.4 % under either callback type —
  consistent, and no proof. The phone recording could not settle it either:
  the game audio sits near −46 dBFS under room noise. To close this, wake the
  Apple TV and run
  `TVOS_AUDIO_LEGACY_PROBE=1 TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/AudioOutputDeviceTests/testBuild57DepthAccountingOnThisRoute bash Scripts/test-tvos-device-cores.sh`:
  a `playedBack` depth pinned near its ceiling with a `dropped` share far
  above the `rendered` run's is the confirmation.
- **Not ruled out.** Main-thread stalls in the real gameplay view. The XCTest
  host has no SwiftUI view tree, so no test can see them. Build 58 leaves
  three video frames beneath the queue for that reason, and makes a real
  session report on itself: `GameplayView` writes
  `LibretroSession.audioHealthSummary` to the unified log every time play
  pauses or ends (subsystem = the app's bundle identifier, category `audio`).
  `underruns` and `starved` there are gaps the player heard; `dropped` is
  audio the governor discarded. After five minutes of a 60 Hz console all
  three should be zero or close to it.

Two traps this investigation walked into:

- **A sleeping Apple TV voids every audio measurement.** `devicectl` and
  `xcodebuild` install and launch the test host on a sleeping device without
  complaint; the app never becomes active, the engine reports that it is
  running, and the hardware pulls audio in bursts — about a third of real
  time. The run looks like a catastrophically broken output. Check
  `xcrun devicectl device info displays --device <id>` for `backlight is off`
  (the device script now warns), wake the device with the remote — nothing in
  `devicectl` can — and `AudioOutputDeviceTests` fails itself as a void run if
  the app was not in the foreground throughout.
- **`Channel3Domain.framework` has the same duplicate-identifier fault as the
  package-product frameworks** on Xcode 27, and the device script only
  rewrote the latter, so the install failed with `DuplicateIdentifier` before
  any test ran (`on-device-testing.md`).
