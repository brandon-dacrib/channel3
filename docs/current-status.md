# Current implementation status

**Updated:** December 24, 2026
**Scope:** tvOS emulator prototype, with RomM 5 discovery, device pairing, and the
first native library shell.

## 1.0.1 (60): the game detail screen fits what is on it (December 24, 2026)

The maintainer photographed the detail screen on a television with a North
American Nintendo 64 title open. Four things were wrong, and the same four
reproduce in the simulator with a landscape cover and a 4:3 title screen. The
reasoning and the measurements are in
[`tvos-ui-learnings.md`](tvos-ui-learnings.md) §18.

- **The buttons broke mid-word.** Play, Add Favorite, More and Controller need
  over a thousand points side by side and the column beside About had 876, so
  the labels wrapped by character ("Add Fa-vorite", "Con-trolle-r") into a row
  of three heights: 137 pt for the wrapped ones, 66 for More. The row is now
  Play, Favorite, Controller, More, each label one line at a shared height.
  Favorite keeps its word and fills its heart when set; More is the ellipsis
  alone; "Controller ✓" still marks a custom layout. VoiceOver still reads
  "Add Favorite" / "Remove Favorite" and "More". About is 640 pt wide, down
  from 720, which leaves the row about a hundred points clear of it.
- **The cover was cropped.** It was filled into a 270×360 slot whatever its
  shape. A landscape box lost the ends of its title. The slot now takes the
  cover's own shape inside 420×360, so a portrait cover is drawn exactly as
  before and a landscape or square one is drawn whole.
- **The emulator outranked the game.** "Plays with Mupen64Plus-Next" was set at
  48 pt under a 46 pt title and wrapped to two lines. The title is 54 pt; the
  core line is one line at 31 pt.
- **The title screen sat in a wider box.** A 4:3 still in the 600×360 panel had
  a 60 pt bar on each side. The panel takes the still's shape, which also gives
  the title the width back.
- **The "no controller" caption moved under the row.** As a second line of the
  Play column it made that column as wide as its sentence.
- **While downloading, and after a failure, the other actions step aside.** The
  progress bar and the error message need the row; the actions return with
  Play. They stay beside the short Preparing step, so focus always has a
  control to rest on.

Not changed: the download and failure blocks themselves, the save-slot and file
pickers, the More menu's contents, and the one-screen budget
(`tvos-ui-learnings.md` §10) — the row is still a single row because a second
one would push the save slots off the bottom.

**Seeing it without a server.** Debug builds open the detail screen on a drawn
fixture game with `CHANNEL3_UI_TEST_DETAIL_FIXTURE` (`ROMDetailFixture`); the
art is drawn in-process and nothing is bundled or downloaded.

**Verification.** tvOS 27.0 simulator (Apple TV 4K 3rd generation), Xcode 27.1,
whole scheme: `Channel3Tests` 113 tests, 3 skipped (opt-in live server), 0
failures — five new, pinning the slot sizes for portrait, landscape, square,
missing and extreme shapes; `Channel3UITests` 15 tests, 1 skipped (opt-in live
discovery), 0 failures — five new in `ROMDetailLayoutUITests`, which measure
the row (one height, no overlap, clear of About, walked in order by the
remote), the cover's frame for a landscape and a portrait cover, the title
against the core line with a three-line title, the showcase's position with
three save slots, and which phases show the actions. Run against the old
layout with only the test hooks added, four of the five fail: the favourite and
controller buttons measure 137 pt tall, the cover image 493 pt wide in its
270 pt slot, and the core line 113 pt tall. The fifth guards the one-screen
budget, which held before as well. Every state was also read by eye from the
screenshots the tests attach.

Not verified: the gameplay clip in the reshaped panel (the fixture has no
clip, so a clip whose shape differs from its poster is untested), Bold Text,
and the download bar beside nothing — its own look is unchanged.

**On the Apple TV.** A Release build of commit `1270ad1`, development-signed,
was installed on "Living Room" (Apple TV 4K 3rd generation, tvOS 27.2.1) with
`devicectl device install app` at the maintainer's request, replacing the copy
there. `devicectl` reports 1.0.1 (60) installed; launched with `devicectl device
process launch`, the process was still running 47 seconds later (build 53's
fault was an exit within two). What the screen looks like on the television is
the maintainer's to judge; nothing here can photograph it.

**Archive and upload, 1.0.1 (60).** Archived from commit `1270ad1` in a detached
worktree outside `~/Documents` (27 submodule entries identical to the main
checkout, worktree clean). `bump-build-number.sh --check` OK (1.0.1, build 60);
`test-bump-build-number.sh`, `test-release-readiness.py`,
`test-core-dsym-pipeline.sh` and `verify-core-dsyms.sh --artifacts .build/cores`
pass; `verify-core-dsyms.sh --archive` verified 25 core dSYMs plus the app dSYM;
`archive-inventory.py` exited 0, inventory saved under
`.build/releases/build-60/`; the archive log's only warning is the usual
AppIntents one. **Exported with `.build/ExportOptions-AppStore.plist`** (no
`testFlightInternalTestingOnly`), because the maintainer asked during this
session for this build to be the App Store release: `Upload succeeded`,
`EXPORT SUCCEEDED`, December 24, 2026, 15:59 EST, no warnings or errors in the
export log. Build 59 was internal-only and cannot be attached to a version; 60
carries its fixes.

**App Store Connect as read the same afternoon** (nothing changed there by this
record): tvOS version 1.0 is "Ready for Distribution" with build 56, and no
1.0.1 version exists yet. In TestFlight, builds 58 and 59 sit in `Channel 3
Internal` only, and `External Testers` has 299 testers and **0 builds** — which
is why the public link answers "This beta isn't accepting any new testers right
now." A tester who asked for the tvOS requirement to be lowered was seeing that,
not an OS limit: the deployment target is tvOS 18.0 and always has been.

**App Store version 1.0.1 submitted to App Review (December 24, 2026, 16:10
EST).** The maintainer asked for build 60 to become the App Store release.
In App Store Connect: created tvOS version **1.0.1** (everything carried over
from 1.0: screenshots, description, keywords, URLs, sign-in information,
"Automatically release this version", "Release update to all users
immediately"); attached build **1.0.1 (60)** (59 is greyed out in the picker, as
an internal-only export should be); entered "What's New in This Version" (below)
and the corrected review notes
([`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §10,
[`../APPLE-TESTING.md`](../APPLE-TESTING.md)); Save; **Add for Review**. The
version reads "Ready for Review" and the draft submission lists "tvOS App 1.0.1,
1.0.1 (60)" as ready, with no export-compliance or other prompt. Both texts were
verified by SHA-256 against the drafts after a reload. The maintainer was shown
the What's New text, the automatic release and the four items below, and said
"yes submit it for review"; **Submit for Review** then reported "1 Item
Submitted" and the version reads **"Waiting for Review"**. Approval releases it
to every customer without a further step, and closes the 1.0.1 train to new
builds (`release-workflow.md` step 3). The review server
answered `/api/heartbeat` with 200 at both addresses (RomM 5.4.1), and the
listing's support and privacy pages return 200.

```text
- Smoother game audio: fixes crackle and dropouts, and sound recovers by itself when the audio output changes.
- Easier first-time setup: the app opens on the connection screen, forgives stray spaces in a server address, and adds an Open Library button after pairing.
- The game page now fits its buttons, cover art and title.
- Stability and security fixes for unusual file names, artwork addresses and save data sent by a server.
```

**External TestFlight, the same afternoon.** At the maintainer's request build
60 was added to `External Testers` (299 testers, no build until now) and
submitted to Beta App Review, with "Automatically notify testers" left on and
the What's New text above as "What to Test". The build reads **"Waiting for
Review"** with both groups attached; a new marketing version gets a fresh beta
review, so the public link keeps refusing new testers until Apple approves it.
External distribution is still blocked on paper by
[`app-store-release-gates.md`](app-store-release-gates.md) and gap G1; this is
the maintainer's override, as for earlier builds.

**Known when this was submitted, and accepted by the maintainer:**

- **Nobody is recorded as having listened to the 1.0.1 audio path on a
  television.** Build 58 replaced it (record below); 59 and 60 did not touch it.
  Build 60 is on the maintainer's Apple TV now, which is the first chance.
- Build 59's four fixes have not run on a real Apple TV against a real server.
- The in-app source link names `releases/tag/tvos-1.0.1-build.60`. The
  repository's only releases are `v1.0` (build 44) and a draft for build 35, and
  the repository is private, as it was for 1.0 (56), which is on the App Store.
  Gap G1 is unchanged by this build.
- App Store Connect shows 1.0 as "Ready for Distribution" with build 56 and
  automatic release, so 1.0 is the version on sale.

## 1.0.1 (59): fixes from the pre-publication security review (December 22, 2026)

A full security review ahead of publishing the source found four defects in how
the app handles what the paired server sends it. None needs a compromised device;
all need a server (or library metadata) that supplies the wrong thing. The rules
they produced are in [`coordination.md`](coordination.md) (decision log, December
22) and [`networking-learnings.md`](networking-learnings.md) §7; the trust model
is now stated in [`../SECURITY.md`](../SECURITY.md).

- **The device token left the paired server.** `RomMServerClient.artwork` took a
  server-supplied path, and when that path was an absolute URL it sent the request
  there *with* `Authorization: Bearer …`. RomM's platform `url_logo` is such a URL,
  on a metadata provider's image host, so this happened in ordinary use, not only
  against a hostile server; `testDownloadsAnAbsolutePlatformLogoFromTheAPIValue`
  asserted the header was present. The token now goes only to the paired origin
  (`ServerOrigin.isSameOrigin(as:)`: scheme, host and port), other hosts are
  fetched without it, and a URL that is not HTTP(S) is refused before any request.
- **A file name could crash the app.** `ServerOrigin.webURL(path:)` assigned a
  server-supplied path to `URLComponents.percentEncodedPath`, which ends the
  process on a space, a non-ASCII character, a stray `%` or a bracket. Reproduced
  against the real source before the fix with
  `/assets/romm/resources/media/Super Mario Bros 3.png`: fatal error, `SIGTRAP`.
  Paths are now escaped by `ServerOrigin.percentEncodedPath`, which leaves
  well-formed escapes alone; `apiURL(path:)` takes the same route.
- **A save's file name came from another device.** `/sync/negotiate` names saves
  written by other clients, and their `emulator` value went straight into
  `Caches/BatterySaves/<emulator>-romm-<id>.srm`. A value containing `../` moved
  the write (and the delete on a `delete` action) elsewhere in the app container,
  limited to names ending `-romm-<id>.srm`. `BatterySaveSync.stagingFileName` now
  reduces the tag to one path component.
- **A short save state was read past its end.** State bytes from the server went
  to `retro_unserialize` at whatever length they had. libretro promises a core
  `retro_serialize_size()` bytes and many cores read that much regardless, so a
  truncated state, or one written by another core, became a heap over-read inside
  the core. The host now hands a short state over in a zero-filled buffer of the
  full size and still reports the supplied length; longer states pass through
  unchanged, because variable-size cores accept them.
- **Private addresses are out of code and tests.** The plain-HTTP fixtures use
  `192.168.1.50:8090`, the search-domain test uses `example.net`, and the opt-in
  live discovery UI test reads its expected server from
  `CHANNEL3_LIVE_SERVER_ORIGIN`. `.nodeterm/` is ignored.

Reviewed and left as they are: archive expansion (`ROMArchive`), firmware staging
(names must match the fixed BIOS list), ROM file naming, the RASTATE parser, the
libretro host's audio/video/SRAM bounds, core loading (a fixed enum; the server
cannot influence `dlopen`), and the debug-only UI-test hooks. Redirects were
measured: `URLSession` drops the `Authorization` header on every redirect.

Known and not changed in this build, in rough order of worth:

- The bundled cores are memory-unsafe parsers of server-supplied ROMs. That is the
  product; it is now said plainly in `SECURITY.md`.
- Disconnecting deletes the local credential but does not revoke the token on the
  server, and the stored `expiresAt` is never checked.
- Nothing on the pairing screen says when a server is being reached over plain
  HTTP, where the token is readable on the local network.
- The Keychain item is stored with the default accessibility class rather than a
  `ThisDeviceOnly` one. Apple TV has no backups to restore it from, so this is
  form rather than exposure; it was not changed untested.
- A hostile server can still exhaust memory with an oversized JSON or error body.

Verification:

- `swift test --package-path Packages/Channel3Shared`: 226 tests, 0 failures (94
  XCTest, 132 Swift Testing); 11 are new and one, the absolute-logo test, now
  asserts the opposite of what it did. Run with `--scratch-path` outside
  `~/Documents`; in place, codesigning the test bundles fails on iCloud's
  `com.apple.FinderInfo` ("detritus"), the same fault as archiving in place.
- tvOS 27.0 simulator (Apple TV 4K, 3rd generation), signed Debug build with
  derived data outside `~/Documents`: `Channel3Tests` ran 108 tests with 0
  failures and 3 skipped (the two live-server gameplay tests and the legacy audio
  probe, all opt-in), and
  `GameplayFullscreenUITests/testAddressTypedWithoutASchemeConnectsOverPlainHTTP`
  passed against the renamed fixture address. The rest of the UI suite was not
  run; nothing it drives changed. The staging-name function's leading-dot rule
  was added after this run and is covered by the package tests only.
- `Scripts/test-core-dsym-pipeline.sh` and
  `Scripts/verify-core-dsyms.sh --artifacts .build/cores` pass (25 core dSYMs).
- Not verified: none of this has run on a real Apple TV, and no real RomM server
  was used. The token rule is proven against a stub transport, not against a
  server whose platform logos live on another host.
- The short-state test was run against the previous `LibretroHost.c` and fails
  there (`restored.dropFirst(4).allSatisfy { $0 == 0 }`), then passes with the fix.
  Its first version did not fail: `Data` copies a short slice taken from index 0
  into inline storage, which hid the buffer behind it. The slice now starts
  further in.
- The fixture core (`TestLibretroCore.c`) gained a 16-byte state that restores the
  careless way — the full declared size, whatever length it is told — so the host
  is tested against the behaviour it has to survive.

- **Archive and upload, 1.0.1 (59).** Archived from commit `9671897` in a detached
  worktree outside `~/Documents` (`make-release-worktree.sh`: 27 submodule entries
  identical, worktree clean). `bump-build-number.sh --check` OK (1.0.1, build 59);
  `test-bump-build-number.sh` and `test-release-readiness.py` pass;
  `verify-core-dsyms.sh --archive` verified 25 core dSYMs plus the app dSYM;
  `archive-inventory.py` exited 0, inventory kept in `.build/releases/build-59/`
  with both logs. The archive log's only warning is the usual AppIntents one.
  Exported with `.build/ExportOptions.plist`, so **this build is internal-only**
  (`testFlightInternalTestingOnly`): `Upload succeeded`, `EXPORT SUCCEEDED`,
  December 22, 2026, 16:35 EST, with no warnings or errors in the export log.
  Build 58 was the App Store-eligible export for 1.0.1 and does not have these
  fixes; a 1.0.1 submission that should carry them needs a new build number
  exported with `ExportOptions-AppStore.plist`. Processing in App Store Connect,
  the build's appearance in the internal group, and its export-compliance prompt
  were not checked.

## 1.0.1 (58): the audio queue is measured where it is (December 21, 2026)

The maintainer reported "audio janked" with a phone recording of an NES title on the
Apple TV, build 57. The audio path is shared by every core, so this is not an NES
fix. Reasoning, and what is still unproven, in
[`audio-learnings.md`](audio-learnings.md) §4, §5 and §9. This is the first build
of **version 1.0.1**: App Store Connect refused it as 1.0, which App Review has
approved and closed (last bullets).

- **Cause, derived rather than observed.** Builds 53–57 took the audio queue's depth
  from `.dataPlayedBack` completion callbacks, which Apple documents as firing after
  the playback *device's* latency. The Apple TV's HDMI route reports 80 ms. The
  governor's ceiling was 83 ms, so it saw a nearly full queue at all times: modelled,
  it refuses one tick's audio in six and the output goes silent for that tick, ten
  times a second. The second defect needs no route: the 33 ms of priming silence was
  the only margin, was spent once, and nothing detected or repaired an empty queue.
- **Fix.** `LibretroAudioPlayer` no longer schedules buffers on an
  `AVAudioPlayerNode`. The core's audio goes into `AudioRing`
  (`LibretroHostC/AudioRing.c`, lock-free, single producer and consumer) and an
  `AVAudioSourceNode` renders from it on the audio thread. Depth is frames written
  minus frames rendered: exact, and independent of the route.
- **Start threshold.** Nothing plays until four video frames are queued (67 ms at
  60 Hz); playback starts from exactly that depth; running dry is one counted
  underrun and a rebuffer to the threshold. The margin beneath steady play is three
  frames, which is what `FramePacer` can catch up in one tick. The governor's ceiling
  moves from five frames to six. Picture-to-sound delay from the queue is now
  50–67 ms at 60 Hz, plus the route.
- **Route changes.** The player restarts its engine on
  `AVAudioEngineConfigurationChange`. Before, a route change left the game silent
  until the next pause and resume.
- **A real session reports on itself.** `LibretroSession.audioUnderrunCount`,
  `audioStarvedFrames` and `audioHealthSummary` are new; `GameplayView` writes the
  summary to the unified log each time play pauses or ends (subsystem = the bundle
  identifier, category `audio`; counters only). This is the first logging in the
  app. It goes to the device's own log and nowhere else.
- **Device test pipeline.** `Scripts/test-tvos-device-cores.sh` had stopped
  installing on Xcode 27: `Channel3Domain.framework` now carries the app's bundle
  identifier, which the script's `*PackageProduct.framework` loop did not cover
  (`DuplicateIdentifier`). It rewrites every embedded framework's identifier now,
  passes `TVOS_AUDIO_SYNC_SECONDS`, `TVOS_AUDIO_ROUTE_SECONDS` and
  `TVOS_AUDIO_LEGACY_PROBE` to the device, and warns when the Apple TV's display is
  asleep.
- **No third-party code.** The ring is original; `docs/license.md` is unchanged.
- **Verification.** `swift test` (scratch path outside the checkout): XCTest 90
  tests, 0 failures; Swift Testing 129 tests passed (105 before). New:
  `AudioRingTests` (10, including two real threads on one ring),
  `AudioPipelineSimulationTests` (6: five minutes of NES timing with no underrun and
  nothing dropped, a slow start, a 50 ms stall, a 200 ms stall, PlayStation's
  surplus, a PAL core), `LibretroAudioPlayerTests` (the real engine on the Mac's
  output device), four more `SessionAudioTimingTests`, three more
  `AudioQueueGovernorTests` including the model of the old accounting on an 80 ms
  route. Built from the detached worktree for the tvOS 27.0 simulator (24J360),
  Apple TV 4K (3rd generation), signed, whole `Channel3` scheme: `Channel3Tests` 108
  tests, 0 failures, 3 skipped (two need RomM credentials, one is the opt-in legacy
  probe); `Channel3UITests` 10 tests, 1 skipped (live DHCP discovery), 0 failures,
  including `GameplayOverlayUITests` and `VideoSettingsUITests`. The UI tests ran
  before the last test-only edits; `Channel3Tests` was re-run on the final tree.
  `AudioOutputDeviceTests` on the simulator's route, 5 s: 230,017 frames produced,
  225,566 rendered, none dropped, 37–63 ms queued before each tick, one underrun
  against two ticker stalls of up to 181 ms. The gameplay view's own log line, read
  back from the simulator after `GameplayOverlayUITests` (a 31.4 kHz, 59.92 Hz core):
  `dropped=0 (0.00%) underruns=1 starved=37 ms depth=46.8 ms` at the first pause and
  no further underrun by the second — one gap at start-up, Debug build. The
  simulator's route reports 0.1 ms of latency, so none of this can show the fault.
  `test-core-dsym-pipeline.sh` passed; `verify-core-dsyms.sh --artifacts` verified 25
  matching core dSYMs.
- **Not verified: anything on the Apple TV.** The device was asleep for the whole
  session and nothing in `devicectl` wakes it. Three runs of
  `AudioOutputDeviceTests` installed and launched there (which proves the script
  fix) and are void as measurements: the app never became active and the hardware
  pulled about a third of real time. They do show that the Release build starts its
  engine on the device and that the render block runs on the audio thread there
  without trapping (67,560 frames rendered in the last run). The only other device
  figure is the route itself: `HDMIOutput`, 80.0 ms output latency, 5.0 ms I/O
  buffer, tvOS 27.2.1. **Nobody has listened to this build.** `testPlayStationAudioQueueStaysBoundedInRealTime` was
  not run either (no `ROMM_TOKEN` this session); its assertions were updated for the
  new ceiling and it compiles.
- **Qualification steps for the maintainer**, Apple TV awake, Xcode open:
  1. Play an NES title from build 58 for five minutes and listen. Then pause and
     read the `audio` log line in Console.app: `underruns`, `starved` and `dropped`
     should be at or near zero.
  2. `TVOS_DEVICE_ID=00008110-000528880E2A801E TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/AudioOutputDeviceTests bash Scripts/test-tvos-device-cores.sh`
     (20 s, silent, no credentials).
  3. To settle the cause, the same with `TVOS_AUDIO_LEGACY_PROBE=1`
     (`audio-learnings.md` §9).
  If the jank survives step 1 with clean counters, the fault is outside the queue;
  with `underruns` climbing, it is main-thread stalls in the gameplay view, which no
  test here can see.
- **First attempt, as 1.0: archived, upload refused, nothing reached TestFlight.**
  Archived from commit `9086358` in the detached worktree (25 submodules at their
  pins, worktree clean). `bump-build-number.sh --check` OK (1.0, build 58);
  `verify-core-dsyms.sh --archive` verified 25 core dSYMs plus the app dSYM;
  `archive-inventory.py` exited 0; the archive log's only warning is the usual
  "Metadata extraction skipped, no AppIntents.framework dependency found". The export
  with `.build/ExportOptions.plist` (`testFlightInternalTestingOnly=true`) failed at
  upload, December 21, 2026, 19:50 EST, `** EXPORT FAILED **`:
  *"Invalid Pre-Release Train. The train version '1.0' is closed for new build
  submissions"* and *"CFBundleShortVersionString [1.0] … must contain a higher
  version than that of the previously approved version [1.0]"*. Read literally,
  **version 1.0 has been approved by App Review** since the December 5 resubmission
  of build 56, and no build numbered 1.0 can be uploaded again, for internal testing
  or anything else. Whether 1.0 is on sale was not checked in App Store Connect.
  Build number 58 was not consumed.
- **Version 1.0.1, by the maintainer's decision the same evening.** Asked which
  version the fix should carry and how it should be exported, the maintainer chose
  **1.0.1** and an **App Store-eligible** export (no
  `testFlightInternalTestingOnly`), so that this build can be attached to a 1.0.1
  App Store version once it has been listened to. `MARKETING_VERSION` is 1.0.1 in
  both configurations; `Scripts/bump-build-number.sh` still never touches it, and
  `release-workflow.md` step 3, `CLAUDE.md` and `AGENTS.md` now say why 1.0 is over.
  A new version needs a fresh Beta App Review before external testers can have it;
  internal testers do not wait. Nothing was added to an external group and nothing
  was submitted to App Review. Before 1.0.1 is submitted: the in-app source link
  (`LegalView`) will point at `releases/tag/tvos-1.0.1-build.58`, which does not
  exist — the only releases are `v1.0` (build 44) and a draft for build 35 — and
  the submission pack and review notes still describe 1.0 (56).
- **Archive and upload, 1.0.1 (58).** Archived from commit `c3a0431` in the same
  detached worktree (clean; that commit changes only the marketing version and
  documentation relative to the tested tree, and the simulator suites were not
  re-run for it). `bump-build-number.sh --check` OK (1.0.1, build 58);
  `test-bump-build-number.sh` and `test-release-readiness.py` pass;
  `verify-core-dsyms.sh --archive` verified 25 core dSYMs plus the app dSYM;
  `archive-inventory.py` exited 0, inventory saved beside the archive; the archive
  log's only warning is the usual AppIntents one. Exported with
  `.build/ExportOptions-AppStore.plist` (no `testFlightInternalTestingOnly`). The
  first export failed with "The Internet connection appears to be offline" before
  anything was sent; the retry reported `Upload succeeded`, `EXPORT SUCCEEDED`,
  December 21, 2026, 20:02 EST, with no warnings or errors in its log. Processing
  in App Store Connect, the build's appearance in the internal group, and its
  export-compliance prompt were not checked.

## Build 57: first-run hardening from the build 56 audit (December 5, 2026)

Five changes to the path a first-time user, and an App Reviewer, follows from launch
to the library. Build 56 stays in App Review; this build is for internal TestFlight
and is the candidate if 56 is rejected again.

- **Server address** (`ServerOrigin`). Whitespace anywhere in the address is removed
  (`review. channel3.games`, the likely dictation result, used to be "not valid"), and
  trailing dots on the host are dropped (`review.channel3.games.` used to fail the TLS
  check and report "refused a secure connection"). A dots-only host is now
  `missingHost`.
- **Explicit `http://` to a public name.** With no port and a host that does not look
  local, HTTPS is kept as a second candidate, so App Transport Security's refusal no
  longer ends in "Use https://…" and a retyped address. An explicit `https://`, any
  address with a port, and local hosts are tried exactly as typed; nothing is ever
  downgraded. The field's hint ("Type http:// or https:// to use exactly one") is
  now slightly generous for that one case and was left alone.
- **First launch.** With no saved server and no pairing, the app opens the connection
  screen instead of waiting on Home for the "Connect to RomM" card
  (`FirstLaunchRouting`, called once from `LibraryView`'s task). Back leads to Home.
  Any `CHANNEL3_UI_TEST_*` launch switch turns it off, so UI tests start where they
  did.
- **After pairing.** "Paired and ready" now has an **Open Library** button that takes
  focus when pairing completes and when the screen is opened already paired; it
  dismisses to the library. The screen deliberately does not leave by itself: the
  build 56 review notes tell the reviewer to press Back, and Back on Home exits the
  app.
- **One label.** The button after a failed or expired pairing reads **New Code**, the
  same as the button beside a live code (it was "Try Pairing Again"). The
  accessibility identifiers are unchanged.
- **Review notes for the next submission.** Submission pack §10 and `APPLE-TESTING.md`
  describe build 56. When a build with these changes is submitted, step 1 loses "On
  Home, select Connect to RomM", step 5 becomes "choose Open Library, then Platforms",
  and the expiry line goes back to "New Code".
- **Verification.** `swift test` (scratch path outside the checkout): XCTest 90 tests,
  0 failures, including the two new `ServerOriginTests`; Swift Testing 105 tests
  passed. Built from the detached worktree at `f40b396` for the tvOS 27.0 simulator
  (24J360), Apple TV 4K (3rd generation), signed: `LibraryPresentationTests` 10 tests,
  0 failures (new first-launch rule test); `GameplayFullscreenUITests` 7 tests, 1
  skipped, 0 failures. The same build installed on a newly created simulator opened
  the connection screen on first launch with no interaction. **Not verified:** the
  Open Library button and its focus (needs a completed pairing, which no automated
  test performs), the "New Code" label on screen, the HTTPS fallback against a live
  server, the other UI test classes, and anything on a real Apple TV.

- **Archive and upload.** Archived from commit `b94da60` in the detached worktree
  (`Scripts/make-release-worktree.sh`: SUBMODULES-IDENTICAL, 27 entries, worktree
  clean). `bump-build-number.sh --check` OK (1.0, build 57);
  `test-core-dsym-pipeline.sh` passed; `verify-core-dsyms.sh --artifacts` verified 25
  matching core dSYMs; `verify-core-dsyms.sh --archive` verified 25 core dSYMs plus the
  app dSYM; `archive-inventory.py` exited 0, inventory saved beside the archive. The
  archive log's only warning is the usual "Metadata extraction skipped, no
  AppIntents.framework dependency found". Exported with `.build/ExportOptions.plist`
  (`testFlightInternalTestingOnly=true`): `Upload succeeded`, `EXPORT SUCCEEDED`,
  December 5, 2026, 15:24 EST, no warnings or errors in the export log. **Internal
  TestFlight only:** this upload cannot be attached to the App Store version; if build
  56 is rejected and these changes should replace it, re-export a new build number
  with `.build/ExportOptions-AppStore.plist`. Processing in App Store Connect was not
  checked.

## 1.0 (56) resubmitted to App Review (December 5, 2026)

Resubmitted December 5, 2026, between 14:32 and 14:50 EST; submission
`068ea28f-0d25-4125-9dea-95b65c3f07ec` reads **Waiting for Review** with 1.0 (56).

- **Blockers cleared on the way.** "Update Review" was refused twice: first until the
  Account Holder accepted the new Paid Apps Agreement, then with "Unable to Add for
  Review" until two new China-mainland declarations on the App Compliance page were
  answered. Both were answered **No** at the maintainer's direction (Security
  Assessment: no end-to-end encrypted messaging or AI-generated content distribution;
  AI Generated or Synthetic Content: no AIGC services) and read "Active".
- **Sent.** "Update Review" pressed (item became "Ready for Review"); the reply in
  `docs/legal/app-review-reply-2026-12-draft.md` posted at 14:32 EST (2,769
  characters, message 8 on the submission); "Resubmit to App Review" pressed.
- **Still open.** The review server must stay up; an "Update Your Age Ratings
  Responses" notice is due January 15, 2027; a real Apple TV pairing through
  `review.channel3.games` was never done. The verification behind this resubmission
  is in the next section.

## 1.0 (56) pre-resubmission checks: path re-verified, notes corrected (December 5, 2026)

- **Review server, December 5, 14:03–14:11 EST.** `review.channel3.games` and the
  public Funnel address each answered 61 of 61 heartbeats over five minutes (RomM
  5.4.1); a fetch from outside this network also returned 200. API pairing through the
  short address: init 201, approve 200, token 200 with 11 scopes, 13 platforms / 167
  titles, µCity 131,072 bytes with matching hashes, Range 206. **The approval page was
  tested in a browser for the first time** (Playwright, desktop Chromium): signed-out
  redirect to login keeps the code, sign-in as `appreview`, Approve, "Device
  authorized", token issued. Test devices and tokens were deleted. The
  `review.channel3.games` certificate is now valid December 4, 2026 – March 4, 2027.
- **Build 56 audit.** `ServerConnectionView.swift` and `ServerOrigin.swift` are
  unchanged since build 55. The existing build-56 simulator app on a new tvOS 27.0
  simulator connected with `review.channel3.games`, capitalised and padded variants
  included ("Connected to RomM 5.4.1"). The pairing address and QR use the typed host.
  Inputs that fail: explicit `http://`, a trailing dot, a space inside the name.
  No blocking defect.
- **Notes corrected.** The December 3 notes skipped or misnamed three steps: the first
  screen is Home ("Connect to RomM"), the app stays on the connection screen after
  pairing (press Back, then Platforms), and the button after a code expires is "Try
  Pairing Again". Submission pack §10, `APPLE-TESTING.md` and the reply draft were
  changed together; the notes (3,985 characters) were saved in App Store Connect and
  confirmed after reload.
- **Not verified:** a real Apple TV pairing through the short address, the
  QR code, phone browsers, IPv6.
- **For a later build** (`app-review-learnings.md` §9): strip a trailing dot and
  interior spaces from the server address, retry a blocked `http://` over HTTPS, open
  the connection screen directly on first launch, return to the library after pairing,
  and use one label for a new code.

## Build 56 archived and uploaded to App Store Connect (December 3, 2026)

Build 56 carries the RomM 5.4 save-sync fix below (commit `ed8dbac`) and no change to
the connection or pairing screens. Archived from commit `df71eb8`.

- **Verification.** Built from the detached worktree (`Scripts/make-release-worktree.sh
  df71eb8`: SUBMODULES-IDENTICAL, 27 entries, worktree clean). `swift test`: XCTest 90
  tests, 0 failures (7 in `RomMServerCompatibilityTests`); Swift Testing 105 tests, all
  passed. tvOS 27.0 simulator (24J360, matching the tvOS 27.0 SDK), Apple TV 4K (3rd
  generation), signed build: `Channel3Tests` 105 tests, 2 skipped (no RomM
  credentials), 0 failures; `GameplayFullscreenUITests` 7 tests, 1 skipped, 0 failures.
  `Scripts/test-core-dsym-pipeline.sh` passed; `verify-core-dsyms.sh --artifacts`
  verified 25 matching core dSYMs; `verify-core-dsyms.sh --archive` verified 25 core
  dSYMs plus the app dSYM; `archive-inventory.py` exited 0 and the inventory was saved
  beside the archive. **Not verified:** nothing was run on a real Apple TV; the
  server-ROM tests that need RomM credentials were skipped; the other UI test classes
  were not run; the new `delete` handling in `reconcileBatterySave` has no test of its
  own (compile-checked, decode covered by the package tests).
- **Upload.** The first export (20:54 EST) failed with `PLA Update available`: the
  Account Holder had to accept an updated Apple Developer Program License Agreement.
  After acceptance the same archive exported with `.build/ExportOptions-AppStore.plist`
  (no `testFlightInternalTestingOnly`, so the build can be attached to the App Store
  version): `Upload succeeded`, `EXPORT SUCCEEDED`, no warnings or errors in the export
  log, December 3, 2026, 20:59 EST. **App Store Connect, December 3 (draft state only):** the
  App Review notes were replaced with the submission pack §10 text (3,989 characters,
  confirmed after reload), build 55 was removed from the version and build 56 added,
  and the version was saved; it now reads "Prepare for Submission". **Not done:**
  "Update Review" was not pressed, the reply to App Review was not posted (it is
  still the draft in `docs/legal/app-review-reply-2026-12-draft.md`), and nothing
  was resubmitted.

## November 2 rejection of 1.0 (55): mistyped server address; `review.channel3.games` (December 3, 2026)

Apple rejected 1.0 (55) on November 2, 2026 (submission
`068ea28f-0d25-4125-9dea-95b65c3f07ec`, tvOS 26.6.1, Guideline 2.1(a)): *"We were
unable to access the app because as we got an error message when inputting the
server information."* It went unnoticed until December 3. An earlier rejection of
1.0 (52) on September 29 (*"did not connect to the demo server"*, answered the same
evening with "add https:// in front of the url") was also never recorded here.

- **Diagnosis.** `Screenshot-1102-092351.png` shows the Server field reading
  `channel3-review.longhair-tet.ts.netst` and the app's "Could not find … Check the
  spelling" message: the address was mistyped by two letters. No app defect.
- **Short address.** `https://review.channel3.games` now fronts the review server:
  a Cloudflare Worker (`channel3-review-proxy`, source in the website repository,
  commit `41eed43`, deployed December 3). The Tailscale address still works.
- **Verification (December 3, both addresses, RomM 5.4.1).** Heartbeat identical
  through the proxy; `http://` and `:8080` redirect to HTTPS; certificate valid to
  February 11, 2027. API-level pairing as the app performs it: device init (201),
  approval as `appreview`, device token with all 11 requested permissions, platform
  list (13), µCity detail and full download (131,072 bytes), Range request (206).
  Separately, on the Tailscale address: 85 heartbeats over nine minutes all 200,
  `appreview` login, 167 titles matching `APPLE-TESTING.md`. **Not verified:** the
  Approve button in a browser, a real Apple TV pairing through the short address,
  and the proxy from a second network (the Mac's resolver had cached the name as
  missing, so the checks pinned Cloudflare's address).
- **Server reliability found on the way.** The review cluster's single Funnel proxy
  was dark for up to five hours on November 12 and RomM for up to fourteen hours on
  November 14; the proxy's node also rebooted on the evening of November 2. Logs
  from the review day itself no longer exist.
- **Reviewer material.** `APPLE-TESTING.md` and the submission pack §10 notes lead
  with the short address; the reply is drafted in
  `docs/legal/app-review-reply-2026-12-draft.md`. **Nothing has been sent to Apple**; the notes and build were later staged in App Store Connect (see the build 56 entry above). `app-review-learnings.md` §9 records the
  findings.

## RomM 5.4.1 compatibility audit (December 3, 2026; shipped in build 56)

The App Review server moved from RomM 5.2.0 to **5.4.1**. Every endpoint the
app uses was re-checked against the live review server and against the upstream
5.2.0 → 5.4.1 diff (tags 5.3.0, 5.3.1, 5.4.0, 5.4.1; there were no 5.2.x
patches).

**One real incompatibility, fixed.** RomM 5.4 added a fifth action, `delete`,
to `POST /api/sync/negotiate` ("the slot the client still holds was emptied
here": the save was deleted on the server after the device last wrote it).
`RomMSyncOperation.Action` was a closed four-case enum, so one `delete`
operation failed the decode of the whole negotiation. Because the device offers
every local autosave on every negotiation, one save deleted in RomM's web UI
stopped battery-save sync for **every** game on that Apple TV until the local
file went away. Now:

- `Action` gained `delete` and an `unsupported` fallback; an action this build
  does not know costs that one operation, never the plan.
- `reconcileBatterySave` honours `delete`: the local bytes are written to a
  `conflict-<timestamp>` backup beside the staging file and the staging file is
  removed, so the deletion does not undo itself on the next sync and nothing is
  destroyed. `unsupported` leaves the local save untouched and reports the
  operation as failed.
- `rom_user.status` decodes leniently: a status a later RomM adds reads as "no
  status" for that game instead of failing the library page it arrived in.

**Everything else works unchanged on 5.4.1** — heartbeat (the gate is "major is
5"; 5.2 capabilities stay on), device authorization (`verification_path` and
`verification_path_complete` are unchanged, `/pair/device?user_code=` still
serves), platforms, collections, ROM listing/search/filters/sorts, `/roms/{id}`,
`/roms/random`, ROM file download with `Range` (206, `Content-Range`, 416 past
the end), covers and scraped media, platform icons, saves and states listing,
save download. Additive changes the decoders already tolerate: `rom_id_index`
in the ROM page envelope, `rom_user.pinned_media`, the physical-game keys
(`is_physical`, `has_file_on_disk`, `upc`), new heartbeat sections, `labels` /
`is_favorite` on saves, and `download_path` gaining a `&name=` query item.

Behaviour worth knowing, no change made:

- **Physical games (5.3)** are ROM rows with no file. They list like any other
  game and their Play button is disabled (`launchFile == nil`). RomM's new
  `physical=false` filter would hide them; not adopted here.
- **Save/state uploads (5.4)** reject an `emulator` over 50 characters or one
  that is not a plain folder name, and file names over 255 bytes. The app sends
  the bundled core's raw name and `<core>-romm-<id>.srm`, both well inside.
- **Server-side retention (5.3)**: `MAX_SAVES_PER_SLOT` (default 50) prunes old
  versions in a slot even without `autocleanup`.
- `with_total=false` still answers with a `total` on 5.4.1, because
  `with_rom_id_index` defaults to true and makes the count free. Harmless: the
  search-index crawl terminates on a short page either way.

**Verification performed.** `swift test --package-path Packages/Channel3Shared`
— 90 XCTest + 105 Swift Testing cases, 0 failures (83 + 105 before; the 7 new
cases are `RomMServerCompatibilityTests`, synthetic 5.4-shaped fixtures). Live
5.4.1 responses for every read endpoint above were captured from the review
server with the reviewer account and decoded through the real `RomMServerClient`
with a replay transport (not committed). **Not verified:** the write paths
(save/state upload, `sync/negotiate`, play sessions, favourites, `props`) were
read from the 5.4.1 sources rather than exercised, since the audit was
read-only; the `/auth/device/token` success body likewise; and firmware
download, because the review library has no firmware. No on-device run.

## Build 55: pairing address with the code on screen; App Review resubmission (October 19, 2026)

Apple rejected 1.0 (52) on October 15, 2026 (submission
`068ea28f-0d25-4125-9dea-95b65c3f07ec`, tvOS 27.0 Apple TV) on two points:
Guideline 2.1 — a written affirmation of rights to the ROMs provided for review —
and 2.1(a) — *"the website did not prompt the user to enter a character code and
immediately returns a pairing error after completing the login process."*

- **Diagnosis.** The attached `Screenshot-1015-105412.png` (retrieved with the
  blob hook in `app-review-learnings.md` §1) is RomM's `/pair/device` page on
  the reviewer's phone showing *"No pairing code provided."* RomM 5.2.0's
  approval page reads the code only from `?user_code=` and has no input field;
  the reviewer typed the bare path from our notes. The app's own pairing screen
  showed the bare `verification_uri` next to the code, which reproduces the
  same dead end for any user who types what they see. Verified against the live
  review server: `POST /api/auth/device/init` returns
  `verification_path=/pair/device` and
  `verification_path_complete=/pair/device?user_code=…`; heartbeat 5.2.0.
- **Fix.** `ServerConnectionView.pairingCode` now shows
  `verificationURLComplete` (address with the code) under a "Scan the QR code,
  or open this address on a phone or computer and sign in to RomM" caption,
  accessibility identifier `channel3-pairing-url`. No server-side change; the
  QR code was already the complete URL.
- **Regression test.** `GameplayFullscreenUITests.testDevicePairingPresentsQRCodeAndShortCode`
  now also asserts the on-screen address ends in `/pair/device?user_code=ABCD1234`.
- **Reviewer material.** `APPLE-TESTING.md` and the submission pack §10 notes
  give the exact `?user_code=` address form, state that the code must be part of
  the address, carry the Guideline 2.1 affirmation sentence, and name µCity
  (GBC, `ucity.gbc`, GPL-3.0-or-later code, CC BY-SA 4.0 media, ROM distributed
  free by Antonio Niño Díaz) as the test title. `app-review-learnings.md` §8
  records the finding.
- **Verification.** Built from the detached worktree (`Scripts/make-release-worktree.sh
  fc47316`, SUBMODULES-IDENTICAL, 27 entries) after `brctl download` of the
  iCloud-evicted files under `.git`, `.build/cores` and `Scripts` (the first
  worktree attempt died with `fatal: mmap failed: Operation timed out`). tvOS
  27.0 simulator, Apple TV 4K (3rd generation): `Channel3Tests` 105 tests, 2
  skipped (no RomM credentials), 0 failures; `GameplayFullscreenUITests` 7
  tests, 1 skipped, 0 failures, including the extended pairing test.
  `Scripts/test-core-dsym-pipeline.sh` and `verify-core-dsyms.sh --artifacts`
  passed (25 cores); `verify-core-dsyms.sh --archive` reported 25 matching
  core dSYMs plus the app dSYM; inventory saved beside the archive. The
  App Store Connect notes were replaced with the §10 text (3,967 characters)
  and saved on the version page. Not verified: the new pairing screen on a
  real Apple TV (the change is presentation only; the QR payload is
  unchanged).
- **Upload.** Archived from the worktree (`ARCHIVE SUCCEEDED`), exported with a copy of
  the export options that omits `testFlightInternalTestingOnly`
  (`.build/ExportOptions-AppStore.plist`, so the build is eligible for the
  version's Add Build picker): `Upload succeeded`, `EXPORT SUCCEEDED`, no
  warnings in the export log, October 19, 2026, 19:56 EDT. Build 55 reached "Ready to
  Submit" at 19:57 EDT. **Resubmitted October 20, 2026, 4:24 PM EDT** on the
  same submission (`068ea28f-…`): build 52 removed from the version, 55 added,
  Save, Update Review, the reply posted to App Review (affirmation sentence,
  µCity as the test title, the `?user_code=` explanation), then Resubmit. The
  submission reads "Waiting for Review" with 1.0 (55). The review server stays
  up and the `appreview` account untouched until Apple finishes.

## Build 54: build 53 would not open on a real Apple TV — scene life cycle adopted (October 19, 2026)

The maintainer reported that build 53 no longer opens on the Apple TV 4K
(tvOS 27.0) where build 52 ran. GitHub #6.

- **Diagnosis.** `xcrun devicectl device process launch --console
  games.channel3.atv` on the paired "Living Room" Apple TV: the process ended
  within 1.5 s with exit code 0, no crash report under
  `--domain-type systemCrashLogs`, no Channel 3 process afterwards. Build 53 was
  the first archive built with Xcode 27 (`DTSDKName appletvos27.0`); build 52
  came from Xcode 26.6. The app built its window in
  `application(_:didFinishLaunchingWithOptions:)` with no scene manifest, and
  the tvOS 27 SDK requires the UIScene life cycle. Reproduced on a fresh tvOS
  27.0 simulator (Xcode 27 ships only the 26.5 runtime, which is why every
  simulator gate passed): the unified log reads *"Application failed to launch:
  UIScene life cycle is required for apps built with this SDK."*
- **Fix.** `SceneDelegate` (`@objc(SceneDelegate)`, `UIWindowSceneDelegate`)
  owns the window; `Channel3App` keeps the process-wide
  `ControllerInputProvider` and server coordinator, returns the
  `UISceneConfiguration` from `application(_:configurationForConnecting:options:)`,
  and exposes `makeRootViewController()` for the `GCEventViewController` root.
  `Info.plist` declares `UIApplicationSceneManifest` (single scene). No change
  to controller routing, gameplay, or the four build 53 features.
- **Regression test.** `Channel3Tests/SceneLifecycleTests` pins the manifest,
  that the live scene session is configured with `SceneDelegate`, and that the
  key window belongs to a window scene with the `GameControllerRootViewController`
  root.
- **Verification.** tvOS 27.0 simulator (new runtime, Apple TV 4K 3rd
  generation): `Channel3Tests` 105 tests, 2 skipped (no RomM credentials),
  0 failures; `GameplayFullscreenUITests` 7 (1 skipped),
  `GameplayOverlayUITests` 1, `VideoSettingsUITests` 1,
  `ControllerProfilesUITests` 1, all passed. On the real Apple TV a
  development-signed build of this revision installed with `devicectl`,
  launched, stayed running, and showed the connected library (Home with the
  F-Zero hero and Continue Playing). `Scripts/test-core-dsym-pipeline.sh` and
  `Scripts/verify-core-dsyms.sh --artifacts .build/cores` passed (25 cores).
- **Upload.** Archived (`ARCHIVE SUCCEEDED`), `verify-core-dsyms.sh --archive`
  reported 25 matching core dSYMs plus the app dSYM, inventory saved beside the
  archive. `xcodebuild -exportArchive` with `.build/ExportOptions.plist`
  (internal TestFlight only): `Upload succeeded`, `EXPORT SUCCEEDED`, no
  warnings in the export log. Build 54 is processing on App Store Connect.
- **Process changes.** `docs/release-workflow.md` step 2 and `CLAUDE.md` now
  require a simulator runtime matching the SDK's major OS;
  `docs/tvos-ui-learnings.md` §17 records the symptom and the diagnosis path.
- **Still open on hardware.** The build 53 feature checks (#2 PS1 audio sync,
  #3 4:3 picture, #4 per-game override, #5 controller chord) remain to be
  exercised on the Apple TV, now possible since the app launches there.

## Build 53 archived and uploaded to internal TestFlight (October 17–18, 2026)

Build 53 bundles the four tester-feedback changes (GitHub #2 audio latency,
#3 video settings, #4 controller profiles, #5 in-game menu) merged on
`merge/feedback-round-1` and fast-forwarded into `main`.

- **Verification on the merged revision (`f2ed2c8`).**
  `swift test --package-path Packages/Channel3Shared`: 83 XCTest and
  105 Swift Testing tests, 0 failures. tvOS simulator (Apple TV 4K 3rd
  generation): `Channel3Tests` 102 tests, 2 skipped (no RomM credentials),
  0 failures; `GameplayFullscreenUITests` 7 (1 skipped), `GameplayOverlayUITests`
  1, `VideoSettingsUITests` 1, `ControllerProfilesUITests` 1, all passed.
  `Scripts/test-core-dsym-pipeline.sh` and
  `Scripts/verify-core-dsyms.sh --artifacts .build/cores` passed.
  `ROMDetailSelectionTests.testLibraryHidesEveryPlatformThisBuildCannotPlay`
  had been failing on `main` since Nintendo 64 became playable in build 50; the
  expectation now lists `n64`.
- **Archive.** Release, `generic/platform=tvOS`, archived to
  `/tmp/channel3-release/Channel3-build53.xcarchive` (outside the synced
  folder): `ARCHIVE SUCCEEDED`. `verify-core-dsyms.sh --archive` reported 25
  matching core dSYMs plus the app dSYM; `archive-inventory.py` output saved
  beside the archive.
- **Upload.** On October 17 `xcodebuild -exportArchive` with
  `.build/ExportOptions.plist` (internal TestFlight only) failed twice with
  *"Failed to Use Accounts — App Store Connect access for CSDN779BKK is
  required"*: the Mac's Xcode account session had expired. After signing in
  again in Xcode → Settings → Accounts, the same command against the saved
  archive succeeded on October 18 (`Upload succeeded`, `EXPORT SUCCEEDED`,
  log at `/tmp/channel3-release/export-retry.log`). The log contains no
  warnings. Build 53 is now processing on App Store Connect for internal
  testers.
- **Still open on hardware.** None of the four changes has been exercised on
  the paired Apple TV: PlayStation audio sync over five minutes (#2), the
  4:3 / core-reported picture with a PS1 title (#3), a per-game controller
  override in play (#4), and the in-game menu chord with a real pad (#5).
- **Machine note.** iCloud had evicted hundreds of files under the checkout
  (including `.git/info/exclude` and loose objects), which is what made `git`
  and `xcodebuild` hang under `~/Documents`; `brctl download` restores them.

## In-game menu: controller chord, slot ring, core options, controller and video pages — issue #5, branch `feat/gameplay-overlay-issue-5` (October 17, 2026)

**What changed.** A build-52 tester asked for an in-game overlay reachable by
a controller combination that handles save states, restarts, core options
and input settings ([issue #5](https://github.com/brandon-dacrib/channel3/issues/5)).
The pause overlay in `LibraryGameView` is now that menu, built on the three
sibling fixes rather than beside them:

- **Chord.** `ControllerShortcutAction.openOverlay` ("Open game menu") joins
  the Controller Settings shortcuts, default **Select + Start** (the pad's
  Options and Menu buttons). That chord was *Exit game*'s default in build
  52; Exit moves to **L3 + R3** (stick clicks), and a chord a player set
  themselves is kept over either default. The menu offers Exit, so the direct
  exit chord is the rarer need. `ControllerShortcutDetector` now fires only
  the first action (in `allCases` order, where `openOverlay` is first) when
  two actions share a chord, so a player who binds both to the same buttons
  gets the menu, not the menu and an exit. The chord and the remote's Menu
  press both go through `GameplayPauseState.menuPress()`, so one press is
  one decision whichever path delivers it; while the menu is up the chord
  backs out one page at a time, exactly like Menu.
- **Pause.** Opening the menu still calls `session.suspendAudio()` and
  `controllerRouting.endGameplay()`; resuming calls `resumeAudio()`, resets
  the `FramePacer`, drops any chords pressed over the menu, and re-resolves
  the controller profile (`controllerInput.activate(platformSlug:romID:)`,
  `session.stickMode`) because the Controller page may have changed scope.
- **Slots.** The menu shows the *current slot* — "New slot", or
  "Slot N · date" — with previous/next arrows that walk a ring of New slot
  plus every RomM state for this core, newest first. **Save** writes into
  the current slot (creating one at the New slot position) and **Load**
  restores it (the local save point at the New slot position, when there is
  one); **All slots** opens the card picker (`SaveSlotCard`), where a card
  becomes the current slot. Saving or loading from the picker used to be two
  modes of one screen; it is now one chooser plus the two buttons.
  `GameplayOverlayState` (pure) owns the page and the ring.
- **Restart** keeps the existing confirmation (focus on Cancel; Menu cancels).
- **Core options** (`CoreOptionsOverlayPanel`). The libretro host now keeps
  each `SET_VARIABLES` declaration whole — description, the unsplit `a|b|c`
  list, and the default — and enumerates them
  (`channel3_libretro_core_option_count` / `_core_option_at`, reporting the
  value `GET_VARIABLE` answers now). `LibretroSession.coreOptions:
  [CoreOption]` (key, description, choices, default, value,
  `isPinnedByApp`) is published; `setOption(key:value:)` pins the value on
  the live core (`channel3_libretro_set_option`, so `GET_VARIABLE_UPDATE`
  reports it) and persists it through `CoreOptionStore` under
  `channel3.core-options.<core>` as a `[key: value]` dictionary of non-default
  values; `init(core:…)` pins the stored values before `retro_init` on the
  next launch, beneath the app's own `launchCoreOptions` (which the menu
  shows locked: the N64 software renderer is a requirement, not a
  preference) and above nothing else. `resetOptionsToDefaults()` clears
  both. Each option is one focus stop that steps to the next choice.
  **Gap noted, not expanded:** the host never answers
  `GET_CORE_OPTIONS_VERSION`, so cores built with libretro-common fall back
  from the v1/v2 `SET_CORE_OPTIONS` calls to `SET_VARIABLES` and are listed
  with their v0 descriptions; a core that declares *only* through v1/v2 (none
  of the bundled ones, by the fixture and smoke evidence so far) would list
  nothing, and categories/sublabels from v2 are not shown.
- **Controller** hosts `ControllerProfileEditorView` for the game scope
  inside the menu, not on a navigation stack: the gameplay view sits beside
  the library's `NavigationStack`, and a push would cover it and end the
  session through `onDisappear`. Edits go to the single provider's store.
- **Video** (`VideoOverlayPanel`) edits the platform's `VideoSettingsOverride`
  (aspect, integer scaling, smoothing, each with Default) through
  `VideoPreferenceStore` and re-resolves the running picture at once, so the
  change is visible behind the menu. Per platform, not per game: a console's
  aspect is a property of the console, and Settings › Video edits the same
  keys. A per-game layer was not added.
- **UI-test entry.** `CHANNEL3_UI_TEST_GAMEPLAY_PROBE=core:ext:bytes` (DEBUG
  only) starts the app in gameplay on a zero-filled, content-free file —
  the smoke tests' probe technique — with no server paired, so the menu can
  be driven in the simulator. Stella loads a 4 KB file as a plain cartridge.

**Verification.** `swift test --package-path Packages/Channel3Shared`: 83
XCTest + 76 and 29 Swift Testing tests, 0 failures (`CoreOptionTests`,
`LibretroSessionTests`, the overlay chord tests). Apple TV 4K (3rd
generation) simulator, Debug: `Channel3Tests` 102 tests (2 skipped, 0
failures, `GameplayOverlayStateTests` among them); `GameplayFullscreenUITests`
7 tests (1 skipped, 0 failures); `GameplayOverlayUITests` 1 test passed in
165 s — Menu opens the menu with Resume focused, "New slot" is the current
slot, and Slots, Core options (an option steps its value), Controller (the
override editor is hosted) and Video (4:3 applies, Default restores) each
open and Back out to the menu, which then resumes and finally exits. The
UI test found two real faults before it passed: the overlay's page roots
had no accessibility element, and a press at the top of the Video page
moved focus into the library sidebar behind the game — both fixed and
recorded in `docs/tvos-ui-learnings.md` §16. Not verified: the controller
chord, Save/Load against a RomM server, and anything on the paired Apple
TV; this build has not run on the device.

## Audio no longer drifts behind the picture — branch `fix/audio-latency-issue-2` (October 17, 2026)

A build 52 tester reported PlayStation sound "delayed several seconds" and
other consoles "delayed too, but way less"
([issue #2](https://github.com/brandon-dacrib/channel3/issues/2)). Two
defects, both fixed; the reasoning is in
[`audio-learnings.md`](audio-learnings.md).

- **Root cause.** `LibretroAudioPlayer` scheduled every chunk the core
  produced onto an `AVAudioPlayerNode` with no measurement and no bound, and
  `GameplayView` stepped every core once per tick of a fixed 60 Hz `Timer`.
  Any core not at exactly 60 Hz therefore produced more audio than real time
  (Gambatte 59.73 Hz: +0.45 %; a 50 Hz PAL PlayStation disc: +20 %), and the
  surplus accumulated as delay for the whole session. PCSX-ReARMed is the
  worst case even on NTSC because, at its default `fractional_framerate=auto`,
  it declares an integer 60 while its SPU produces audio for the real
  59.81 Hz machine.
- **Fix, pacing.** The host now records `retro_system_timing.fps`
  (`channel3_libretro_frames_per_second`), follows `SET_SYSTEM_AV_INFO`, and
  `LibretroSession.framesPerSecond` is refreshed every step. `FramePacer`
  (pure, EmulatorKit) turns each 60 Hz tick into the nearest whole number of
  frames the core is owed at its own rate (0–3), so a 59.94 Hz console or a
  50 Hz disc runs at wall-clock speed from the same timer.
- **Fix, bounding.** `AudioQueueGovernor` (pure) trims each step's audio so
  no more than five video frames at the core's timing (83 ms at 60 Hz) are
  ever unplayed, keeping the newest samples; `audioFramesDropped` counts what
  it discarded so a pacing regression cannot hide behind it. The player now
  measures the queue through `.dataPlayedBack` completions (not
  `playerTime`, which under-reports after any underrun), primes 33 ms of
  silence on start/resume so the queue never hovers at zero, flushes on
  pause, reopens at a changed sample rate, and requests a 5 ms I/O buffer.
  `step` drains audio even when the host reports no frame.
- **Measurable.** `LibretroSession.audioQueueDepthFrames` /
  `audioQueueDepthSeconds` / `audioQueueCeilingFrames` expose the live depth.

**Verification performed**

- `swift test --package-path Packages/Channel3Shared`: 83 XCTest and 65 Swift
  Testing tests pass, including the new `AudioQueueGovernorTests` (ceilings at
  PlayStation/48 kHz/PAL timing, trim-to-fit, drop-when-full, and a
  five-minute simulation of the shipped 59.94-on-60 failure staying under
  the ceiling with 0.1 % discarded), `FramePacerTests` (60/60, 50 Hz and
  59.94 Hz long-run counts, ±1 ms jitter without skips or doubles, catch-up,
  stall cap, restart) and `SessionAudioTimingTests` (real host + session
  against the fixture core, which now declares 50 Hz and emits a frame of
  silence per run, with a fake output: timing reported, audio scheduled per
  step, 600 steps ahead of real time trimmed at exactly the ceiling,
  suspend/resume reach the output).
- tvOS simulator Debug build (`-derivedDataPath /tmp/dd-issue2`):
  `Channel3Tests` `GameplayPauseStateTests`, `BundledCoreSmokeTests` (all 24
  cores load and initialise through the modified host) and
  `ServerRomGameplayTests` — 25 tests, 2 skipped (no RomM credentials),
  0 failures.
- `GameplayFullscreenUITests`: `testAddressTypedWithoutASchemeConnectsOverPlainHTTP`,
  `testAutomaticDiscoveryConnectsToRommLocal`,
  `testCardStyledHeroTakesFocusAndActivates` and
  `testDevicePairingPresentsQRCodeAndShortCode` passed; the run then hit
  "unexpected exit, crash, or test timeout" on
  `testLegalInformationIsAccessibleBeforePairing` and
  `testServerConnectionScreenValidatesAnEmptyAddress` while another branch's
  build was being installed on the same shared simulator under the same
  bundle id. A re-run on a private simulator could not install the app at all:
  **the Mac had 611 MiB free** ("No space left on device"). Neither test
  touches gameplay; re-run the class once the disk has room.
- **Not verified on the Apple TV.** The new
  `ServerRomGameplayTests.testPlayStationAudioQueueStaysBoundedInRealTime`
  (a server PlayStation title, paced, 60 s; asserts peak depth ≤ ceiling,
  final depth < 100 ms, frames = duration × fps ± 5 %, < 1 % discarded) has
  not run: the "Living Room" Apple TV stayed under `== Devices Offline ==` in
  `xctrace` for the whole session with Xcode and its Devices window open
  (CoreDevice had a live tunnel to it), and no `ROMM_TOKEN` was available.
  Qualification step for the maintainer, with Xcode open and the device
  online: `TVOS_DEVICE_ID=00008110-000528880E2A801E ROMM_ORIGIN=https://romm.dacrib.net ROMM_TOKEN=… TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/ServerRomGameplayTests/testPlayStationAudioQueueStaysBoundedInRealTime bash Scripts/test-tvos-device-cores.sh`,
  then play a PlayStation title for five minutes and listen. Until then the
  "verified on the Apple TV" box in issue #2 stays open.
- Build number not bumped and not merged: this branch is one of several
  being merged together by the coordinator.

## Video settings: aspect ratio, integer scaling, smoothing, per-platform overrides — GitHub #3 (October 17, 2026)

**What changed.** A build-52 tester reported PlayStation games drawn
stretched with no way to pick 4:3. The cause was the no-bezel gameplay path
in `LibraryGameView`: it aspect-fitted the raw `CGImage`, i.e. the frame's
*pixel* aspect, so PCSX ReARMed's 640×240 and 512×240 modes drew at
2.67:1 and 2.13:1 instead of the 4:3 the core declares (the bezel path
already used `session.displayAspectRatio`). Both paths now go through one
pure resolver, `VideoFrameLayout` in `Channel3Domain`
(`Packages/Channel3Shared/Sources/Channel3Domain/VideoLayout.swift`):

- `VideoAspectMode`: **Core-reported** (default; the frame's pixel aspect
  when the core declares none, as Gambatte does), **4:3**, **Pixel-perfect**
  and **Stretch to fill**. `VideoSettings` adds **Integer scaling** (height
  rounded down to a whole multiple of the frame's lines, width following the
  aspect, so 240-line consoles draw 960 of 1080 lines; ignored for Stretch)
  and **Smooth pixels** (`Image.interpolation(.medium)` instead of `.none`).
- `VideoPreferenceStore` persists the globals under `channel3.video.aspect`,
  `channel3.video.integer-scaling`, `channel3.video.smoothing` and a
  per-platform override under the same keys suffixed `.<slug>` (slug
  lower-cased, `_` → `-`). A game resolves its override through RomM's
  platform list so API and folder slugs land on the same key.
- Inside a bezel, Core-reported and 4:3 still go through
  `BezelWindow.pictureRect` (window snapping within tolerance); Pixel-perfect
  aspect-fits inside the window without snapping, because snapping would
  re-stretch what the mode exists to keep square; Stretch fills the window;
  integer scaling then shrinks the result centred in the window.
- Settings → **Video** (`VideoSettingsView.swift`): aspect chips, the two
  toggles, and a per-platform list (the library's playable platforms) whose
  pages offer Default / each value. Unpaired, the list shows a pairing hint.
- Resolution scaling (internal render resolution) is out of scope: every
  bundled core renders in software at native resolution.

**Verification.** Package suite: `swift test --package-path
Packages/Channel3Shared` — 19 new `VideoLayoutTests`/`VideoLayoutBezelTests`
(PS1 640×240 declared 4:3, NES 256×240, Game Boy 160×144 with no
declaration, BlastEm's 1.57 declaration under 4:3, integer-scaling
arithmetic, degenerate inputs, override layering and slug normalisation),
whole suite green. Simulator (Apple TV 4K 3rd generation, Debug, built from a
`/tmp` worktree): `Channel3UITests/GameplayFullscreenUITests` 6 passed, 1
skipped (live server); new `Channel3UITests/VideoSettingsUITests` opens
Settings → Video with the remote, asserts Core-reported is selected by
default, selects 4:3, relaunches and asserts it persisted. **Not yet
verified:** the PlayStation picture on the Apple TV itself (the simulator has
no paired library in the test run); the issue's device checklist item stays
open until a PS1 title has been played there under Core-reported and 4:3.
## Per-platform and per-game controller profiles — issue #4, branch `feat/input-profiles-issue-4` (October 17, 2026)

**What changed.** Tester feedback on build 52 asked for input settings per
platform and per game with more options. The single global mapping is now the
*default profile* of a three-level model in EmulatorKit
(`Packages/Channel3Shared/Sources/EmulatorKit/ControllerProfile.swift`):

- `ControllerProfile` holds the button map, Start and Select, a face-button
  layout preset (Nintendo keeps the emulator's labels; Xbox swaps A↔B and X↔Y
  on top of the map), a shoulder/trigger swap, the stick/D-pad mode (core
  decides — the prior behaviour — / left stick also D-pad / D-pad only / D-pad
  also drives the stick), a radial stick dead zone with rescaling, and the
  libretro port each connected controller plays on (always a permutation; a
  controller assigned Player 2 leaves port 0 silent).
- `ControllerProfileSet.resolve(platformSlug:romID:)` is the pure resolution:
  game override, else platform override (slugs normalised the way the core
  resolver spells them), else default. Overrides are whole profiles, created as
  a copy of what the scope resolved to, and carry the name they are listed
  under.
- `ControllerProfileStore` persists the set as one JSON blob in
  `UserDefaults` (the durable store that is writable on a real Apple TV) and
  seeds the default profile from the build ≤ 52 per-key bindings on first run.
- `ControllerInputProvider` keeps being the one instance the app owns:
  `activate(platformSlug:romID:)` resolves and applies a profile to it,
  `activateDefaultProfile()` puts the default back, and the existing setters
  edit the active scope (the default outside gameplay). Its published
  `buttonMap`/`startBinding`/`selectBinding` are now the *effective* bindings
  with the layout transforms applied; `inputsForNextFrame()` applies the dead
  zone and reorders controllers onto their ports. `LibretroSession.stickMode`
  carries the stick/D-pad override into `LibretroInputProfile.retroPadInput`.
- UI: Controller Settings gains a *Profiles* section — *Default profile
  options* (the new options for the default), *Per platform* (the library's
  platforms, or a bundled catalogue when unpaired, each marked Default /
  Customized) and *Per game* (the games that have one). The ROM detail screen
  gains a *Controller* action beside *More* that opens the same editor for
  that game (`Channel3/App/ControllerProfileViews.swift`). `LibraryGameView`
  resolves the profile at launch and restores the default on exit.

**Verification.** `swift test --package-path Packages/Channel3Shared`: all
suites pass, including the new `ControllerProfileTests` (resolution
precedence, slug normalisation, removal fall-through, Xbox and shoulder/trigger
presets, dead zone, port assignment, stick-mode overrides against both core
profiles, JSON round trip, tolerant decoding, store persistence and reload,
legacy-key migration, and the provider applying/editing the active scope).
tvOS simulator (Apple TV 4K 3rd generation): `Channel3Tests` and
`Channel3UITests`, including the new
`ControllerProfilesUITests/testCreatingAPlatformOverrideListsItAsCustomized`,
which walks Controller Settings → Per platform → NES → Customize and checks
the list marks NES as customized on return. **Not yet verified on the Apple
TV:** that a per-game override takes effect only for that game in play, the
Siri Remote's Menu press popping one profile screen at a time (§14 of
`tvos-ui-learnings.md`), and dead zone / port assignment feel with real pads.
The in-game overlay link (issue #5) is not part of this change.

## 1.0 (52) resubmitted to App Review (September 25, 2026)

Build 52 finished App Store Connect processing ("Ready to Submit") within
minutes of the 17:15 EDT upload. On the tvOS 1.0 version page build 44 was
removed, 1.0 (52) added, and the page saved; its status moved from
"Rejected" to "Prepare for Submission". The subtitle, description and review
notes entered earlier in the day all read back correctly after a fresh
sign-in. **App Store Connect quirk worth knowing:** the review submission's
"Resubmit to App Review" button stays disabled ("Unresolved Issues", item
still "Rejected") after the build swap; pressing **Update Review** on the
version page is what re-marks the item "Ready for Review" and enables the
button. Resubmitted at **17:22 EDT**; the App Review list shows the tvOS 1.0
submission "Waiting for Review". The review server stays up until Apple is
done. Not done: External Testers distribution of 52 (internal group only, by
automatic assignment), and Siri Remote gameplay (see the build 52 entry).

## Build 52 archive gates and App Store upload (September 25, 2026)

Archived commit `2ca710a` (`review-resubmission-52`) for `generic/platform=tvOS`
with automatic signing, from a detached worktree at `/tmp/channel3-wt` built by
the new `Scripts/make-release-worktree.sh` (`SUBMODULES-IDENTICAL`, 27
entries; cores and export options staged), because `xcodebuild` — even
`-list` — hung at its banner on the checkout under `~/Documents` while the
same project copied to `/tmp` answered in two seconds. Archive and derived
data under `/tmp`. Gates: `bump-build-number.sh --check` OK;
`test-core-dsym-pipeline.sh` PASS; `verify-core-dsyms.sh --artifacts` 25;
`verify-core-dsyms.sh --archive` PASS, 25 core dSYMs plus the app;
`archive-inventory.py` 25 frameworks, build 52, provenance commit `2ca710a`
(`/tmp/channel3-archive/build52/archive-inventory.json`). The built
`Info.plist` carries `GCSupportedGameControllers` = ExtendedGamepad +
MicroGamepad and no `GCRequiresControllerUserInteraction`.

Exported with a copy of `.build/ExportOptions.plist` **without**
`testFlightInternalTestingOnly`, because this build replaces 44 in the 1.0
App Store submission and must be eligible for it; Xcode reported "Upload
succeeded" at 17:15 EDT with no missing-dSYM or "Upload Symbols Failed"
warning. An earlier export of the same build number (commit `ce3569b`, with
the Boolean `GCRequiresControllerUserInteraction`) was refused by App Store
Connect validation (ITMS-90039 "Type Mismatch") before any build record was
created, so build number 52 was not consumed.

Tests before the archive: package suite 110 tests, 0 failures;
`Channel3Tests/ROMDownloadStatusTests` (6) and
`ControllerRequirementNoticeTests` (2) passed on the Apple TV 4K (3rd
generation) simulator from the worktree. Next: App Store Connect processing,
then attach 52 to version 1.0 in place of 44 and resubmit.

## Controller requirement disclosed and shown; downloads resume through relay dropouts — build 52 (September 25, 2026)

**What changed.** The ROM (and firmware) download path no longer hands the
whole transfer to one `URLSessionDownloadTask` and hopes. In `Channel3API`:

- `HTTPTransport.download(_:to:progress:)` streams the body through a data
  task into the destination file as chunks arrive. It reports bytes-so-far and
  the expected final size (from `Content-Range` or `Content-Length`) instead
  of a fraction; appends a `206 Partial Content` body to the file it was asked
  to continue, replaces the file for any other 2xx, refuses a 206 whose start
  is not the file's current size, and **keeps the bytes already written when
  the connection drops**. The download task could not do the last part: it
  discards its temporary file on failure, which is exactly the case where the
  bytes are worth keeping. A non-2xx body still comes back in memory and never
  touches the file. The buffering protocol extension for `data(for:)`-only
  transports follows the same append/replace rule.
- `RomMServerClient.downloadROMFile` and `downloadFirmware` share
  `downloadResumably`, which re-requests from the file's current size with a
  `Range: bytes=N-` header whenever an attempt fails on the transport, under
  `RomMDownloadRetryPolicy.standard`: a **20-second idle timeout** per attempt
  (bytes still arriving never trip it), up to **six consecutive attempts
  without a byte**, 1/2/4/8/8-second backoff, an attempt that did deliver bytes
  resetting the count, and a hard ceiling of 20 attempts. A `416` after a
  resume deletes the partial file and starts over; every other HTTP error and
  any cancellation is thrown at once, never retried. The pause between
  attempts is injectable so tests do not sleep. Each attempt announces itself
  through the progress callback before its first byte, with the byte count
  and total carried over, so the screen can say it is retrying. The client
  init gains `downloadRetryPolicy` and `sleep` parameters with defaults; no
  caller changed.
- `RomMDownloadProgress` (`bytesReceived`, `totalBytes?`, `attempt`, with
  `fraction`, `isComplete`, `isResumed`) replaces the bare `Double` in
  `RomMLibraryServing.downloadROMFile`, `ServerConnectionCoordinator.romURL`
  and `ROMAcquisition`.

In the app, `ROMAcquisition` publishes a `ROMDownloadStatus`: byte count,
total, attempt, and a stall flag that a one-second watchdog sets after
**five seconds without a new byte**. The detail screen's bar now reads
"Downloading · 3.2 MB of 8.4 MB · 38%", becomes "Waiting for the server…"
when quiet, "Connection dropped — retrying (attempt 2)…" once a resumed
request is in flight, and "Downloading (resumed)" when its bytes arrive; an
unknown total draws an indeterminate bar rather than a frozen 0%. The view
redraws only when those words would change, so the per-chunk reports cost
nothing on screen. Cancel stays available throughout, and the existing "Try
Again" path is what appears after the retry budget is spent.

**Controller requirement disclosed and shown.** Review Guideline 2.4.3 lets
an Apple TV app require a game controller if the metadata "clearly explains"
it, so the App Store description's WHAT YOU NEED list now says "A game
controller (MFi, PlayStation or Xbox) — required to play; the Siri Remote
browses the library and pauses", and the review notes open with the same
line. There is no Info.plist declaration for it on tvOS any more: the first
upload of build 52 failed App Store Connect validation with ITMS-90039 "Type
Mismatch" on `GCRequiresControllerUserInteraction = true`, and Apple's
current documentation types the key as a dictionary whose only sub-keys are
`iOS` (recommended) and `visionOS` (required) — tvOS is not listed — so the key
was dropped rather than gamble another ten-minute archive on an undocumented
`tvOS` sub-key. `Channel3/Info.plist` keeps `GCSupportsControllerUserInteraction`
and gains `GCSupportedGameControllers` listing `ExtendedGamepad` and
`MicroGamepad` (both documented for tvOS 9+; the app handles the remote's
Menu). In the app,
`ControllerRequirementNotice` (pure, tested) decides when to say so: the
gameplay view overlays "Connect a game controller to play — pair an MFi,
PlayStation, or Xbox controller in Settings › Remotes and Devices › Bluetooth.
The Siri Remote only pauses (Menu) and exits." along the bottom of the picture
whenever the core is running unpaused with `controllerNames` empty, and takes it
down the moment a gamepad connects; the detail screen shows "No game controller
connected — one is required to play." under Play in the same condition.
`ROMDetailView` gains the `ControllerInputProvider` environment object for
that. Playing with the Siri Remote itself (microGamepad d-pad/click/play-pause
mapped to D-pad/A/Start while no gamepad is present) is the natural next step
and is deliberately not in this build: it needs a real Apple TV and remote in
hand to qualify, and the resubmission should not wait on it.

**Why this shape.** Apple's *Networking Overview* (the page the rejection
cites) asks for exactly this: avoid hard timeouts and let the user cancel
instead, retry automatically when the network is back, offer resume for
large files, and never make the user babysit a malfunctioning connection.
The idle timeout is kept — a black-holed TLS handshake would otherwise wait
forever — but it is per attempt, short, and followed by an automatic resume,
so the user sees a labelled pause of up to about two and a half minutes
rather than a dead bar and then an error. Worst case before "Try Again":
6 × 20 s + (1 + 2 + 4 + 8 + 8) s ≈ 143 s, longer than the one-to-three-minute
relay windows measured against the review server.

**Verification.** `swift test --package-path Packages/Channel3Shared`: 110
tests, 0 failures. New coverage: `URLSessionTransportTests` drive the real
`URLSession` delegate path through a stubbed `URLProtocol` (streams to disk
with byte progress, appends a 206, replaces on 200, keeps the bytes of a
dropped connection, returns an error body in memory, rejects a 206 from the
wrong offset, cancels cleanly); `RomMServerClientTests` script a transport to
prove resume with `Range`, the failure budget and backoff sequence, budget
reset on progress, 416 restart, no retry on HTTP errors or cancellation, the
firmware path, and the buffering fallback's append/replace rule. One trap
found writing them: CFNetwork holds a stubbed protocol's small chunks back
until the load finishes and drops them on failure, so the dropped-connection
test sends a 200 KB chunk to get the progressive delivery a real socket
gives. `Channel3Tests/ROMDownloadStatusTests` pin the label transitions and
the five-second stall rule; `ControllerRequirementNoticeTests` pin when the
notice appears. Not yet exercised: an actual relay dropout on device, and the
notice on a real Apple TV without a controller; the simulator run and archive
gates are recorded below with the build.

## App Review rejected 1.0 (44): subtitle wording and a stalled download bar (September 21–25, 2026)

Apple rejected the September 16 submission (`068ea28f-0d25-4125-9dea-95b65c3f07ec`,
reviewed on an Apple TV running tvOS 26.6, message dated September 22, 02:30 EDT)
on two guidelines:

- **5.2.5 Legal — Intellectual Property.** "Terms for Apple TV in the app subtitle
  in an inappropriate manner." The subtitle was `Your RomM library on Apple TV`.
  **Fixed September 25** in App Store Connect → App Information: it is now
  `Your RomM library on TV` (23/30), saved and re-read after a reload. The
  description's two "your Apple TV" sentences were not cited, but at the
  maintainer's request they were reworded the same day ("the living-room front
  end for the RomM server you already run"; "fill your device with copies").
  Recorded in `legal/app-store-submission-pack.md` §1–2.
- **2.1(a) Performance — App Completeness.** "We were unable to use the core
  feature, Games, because the loading bar for this game is stuck here and won't
  load", with a screenshot (`Screenshot-0922-142619.png`) attached to the
  submission.

**What was checked for the stalled bar (September 25).** The "loading bar" is the
detail screen's ROM download `ProgressView` (`ROMAcquisition.Phase.downloading`),
the only bar in the launch path; the code is byte-for-byte identical in builds 44
and 50. The review server itself is healthy: from inside the `channel3-review`
namespace the heartbeat answers in 34 ms, the `appreview` login in 0.8 s and the
167-title list in 0.3 s, and the RomM pod's two restarts were the usual
database-not-ready race at pod start. The public path is what fails. With
Tailscale stopped on the Mac, so that `channel3-review.longhair-tet.ts.net`
resolved to Tailscale's public Funnel ingress exactly as it does for a reviewer,
a login timed out at 20 s, the ROM list at 30 s, and two of three heartbeats
died in the TLS handshake after 30 s — while the same minute's log from the
`ts-romm-funnel` proxy pod showed it losing its DERP relay connection
(`derp.Recv: i/o timeout`) and re-homing from `derp-27` to `derp-1`. Funnel
traffic is relayed through DERP, so during such a window the handshake hangs
until the client gives up. Those windows recur several times a day in the last
48 h of proxy logs and last one to three minutes. When the path is up, an 8 MB
GBA title downloads in 3–4 s at about 2 MB/s and a 4 MB Genesis title in
1.7 s, so bandwidth is not the cause. Server-side logs from the review itself
are gone: all three review pods were recreated on September 23 at 20:08 UTC.

On the app side the download request carries a 60-second **idle** timeout
(`URLRequest.timeoutInterval`, "no bytes for this long"), after which
`ROMAcquisition` shows the error and a Try Again button. A slow transfer never
trips it; a stalled or black-holed connection freezes the bar for a full
minute first. Nothing in the bar itself distinguishes "slow" from "no bytes
have arrived".

**The screenshot says otherwise (retrieved September 25).** Apple's
`Screenshot-0922-142619.png` (1920×1080) is not the detail screen at all: it
is gameplay, with NES *Elite*'s box art as the bezel and the game's title
screen — the winged ELITE logo, the spinning ship — inside the CRT window, and
a grey bar at the bottom left of the game picture that the game draws itself.
So for that reviewer the download completed, the archive expanded, FCEUmm
started, and frames rendered. What they photographed is a title screen waiting
for Start. The Review Environment lists only "Apple TV"; games take input from
a game controller only (the Siri Remote pauses and exits, and the gameplay
view's `onPlayPauseCommand`/`onTapGesture` handlers are not reached while the
root `GCEventViewController` has `controllerUserInteractionEnabled` off), so
with no controller paired the game can only sit there. The relay dropouts
measured above are real and the download hardening below ships anyway, but
they were not what this reviewer hit. Apple's *Networking Overview*, which
the rejection cites, asks for cancelable operations, automatic retry and
resume rather than hard timeouts, and no "babysitting" — the download work
follows it; the controller requirement is the actual defect.

## Build 51 archive gates and internal TestFlight upload (September 17, 2026)

Archived commit `f5c3c9f` (`n64-input-profile`, fast-forwarded to `main`) for
`generic/platform=tvOS`, automatic signing, archive and derived-data paths
under `/tmp`. `verify-core-dsyms.sh --archive`: PASS, 25 core dSYMs plus the
app. `archive-inventory.py`: 25 frameworks, build 51, signatures clean
(`/tmp/channel3-archive/build51/archive-inventory.json`). Exported with
`testFlightInternalTestingOnly=true`; Xcode reported "Upload succeeded" at
22:00 EDT with no missing-dSYM or "Upload Symbols Failed" warning. Internal
testers only; not submitted to External Testers. App Store Connect processing
and the "What to Test" notes were not checked in this session.

## Nintendo 64 controls: per-core input profile, stick no longer presses the D-pad — build 51 (September 17, 2026)

Fixes the two control faults from the build 50 report below; the third (C-up
on the right stick) is left for on-device confirmation.

- **Input translation moved out of the provider and into the session.**
  `ControllerInputProvider.read` now reports the controller as it is: the
  D-pad in `up`…`right`, both sticks as axes, face and shoulder buttons through
  the player's `ControllerButtonMap`. `LibretroSession.step` translates every
  snapshot through the core's `LibretroInputProfile`
  (`BundledLibretroCore.inputProfile`, new file `LibretroInputProfile.swift`)
  before it reaches `retro_run`. `.retroPad` (every core but one) is the old
  behaviour verbatim: the left stick beyond 35 % travel also presses the
  D-pad ids. `.nintendo64` (Mupen64Plus-Next) never synthesises D-pad
  presses — the stick is the control stick only — which removes the
  stick-up-plus-D-pad-up pair GoldenEye read as "look down".
- **The N64 gets its own button table.** `launchCoreOptions` now pins
  `mupen64plus-alt-map=True` ("Independent C-button Controls"), under which
  the core reads every N64 button from its own libretro id; the profile fills
  them from the player's map:

  | N64 | Physical (default) | libretro id the core reads |
  |---|---|---|
  | A | A | B (0) |
  | B | B | Y (1) |
  | C-up | Y | X (9) |
  | C-left | X | L (10) |
  | C-down / C-right | right stick only | A (8) / R (11), left unpressed |
  | Z | left trigger | L2 |
  | L | left shoulder | Select |
  | R | right shoulder | R2 |
  | Start | Start binding | Start |
  | D-pad | D-pad | 4–7 |
  | control stick / C-buttons | left / right stick | analog left / right |

  Physical A now presses N64 A (build 50 needed physical B), and physical A/X
  are no longer dead. The Options button (Select) and right trigger have no
  N64 meaning. Controller Settings gains a Nintendo 64 footnote under the
  button-mapping card; the per-button labels stay RetroPad-named. Shortcut
  suppression is unchanged because it runs on the provider snapshot before
  translation (the L+R save-point chord still zeroes N64 L/R for that frame).
- **Regression tests** (`InputProfileTests`, 7): the pure `.nintendo64`
  table button by button; the stick never pressing the N64 D-pad; `.retroPad`
  still steering from the stick and passing every button through; only
  Mupen64Plus-Next carrying the profile and the alt-map option; and, through
  the fixture core, that a session built with `.nintendo64` reports no D-pad
  up for a forward stick and turns physical A into libretro B — the same
  inputs on `.retroPad` do report D-pad up.

**Verification performed.** `swift test --package-path Packages/Channel3Shared`:
45 tests, 0 failures. tvOS simulator `BundledCoreSmokeTests` (Apple TV 4K 3rd
gen, Debug): 18 tests, 0 failures, including the N64 renderer probe with
`mupen64plus-alt-map=True` pinned. `git diff --check` clean. **Not verified:** real-content play
on the Apple TV; the maintainer's build 51 session should confirm (1) forward
on the stick walks forward in GoldenEye 007 with no look-down, (2) physical A
fires N64 A, (3) C-up on the right stick in Super Mario 64's first-person
view, and (4) Y/X act as C-up/C-left.

**Left for later:** N64-specific `GameButton` cases so Settings can label and
remap Z and each C-button individually (plan Phase 4 item 1); the
"connect a game controller" gate (item 3); GLideN64 over OpenGL ES.

## Build 50 on the Apple TV: Nintendo 64 renders (Tier 1), controls wrong — findings for the next session (September 17, 2026)

Maintainer report from build 50 on the paired Apple TV 4K: "it works but it's
a little slow and something is definitely wrong with the button mapping;
especially when trying to play 007, moving forward made me look down."

- **Tier 1 for Mupen64Plus-Next.** A real N64 game (GoldenEye 007) from the
  paired server boots, renders, and takes input on the Apple TV through the
  Angrylion software RDP, CXD4 RSP, and cached interpreter. "A little slow"
  is the expected cost of that configuration; GLideN64 over OpenGL ES
  (`n64-support-plan.md` Phases 1–3) is the fix and is deferred to a new
  session.
- **Controls are wrong for three separate reasons**, established from the
  core's input plugin
  (`Vendor/Mupen64PlusNext/custom/mupen64plus-core/plugin/emulate_game_controller_via_libretro.c`,
  `inputGetKeys_default`) and our `ControllerInputProvider.read`:
  1. **The stick also presses the D-pad.** `read()` synthesises D-pad
     up/down/left/right from the left thumbstick at 35 % travel for every
     core, and the N64 core maps libretro D-pad ids straight to the N64
     D-pad. Pushing the stick forward therefore sends *both* control-stick
     up and D-pad up to the game. This is the leading candidate for the
     GoldenEye symptom and is a real bug for any N64 title that reads the
     D-pad; the synthesis must be skipped (or the D-pad fields cleared) for
     cores that take the stick as analog.
  2. **The core's default face-button layout does not match ours.** In its
     default (non-alternate) mode the plugin reads N64 **A from libretro B**
     (id 0, our `secondary`, physical B) and N64 **B from libretro Y** (id 1,
     our `tertiary`, physical Y). Libretro A and X do nothing unless R2 is
     held ("C-button mode", then A/Y/B/X become the four C-buttons per the
     `mupen64plus-{r,l,d,u}-cbutton` options) or `mupen64plus-alt-map` is
     `True` (A/B on B/Y, C-buttons on A/X/L/R, R on R2, L on Select). Our
     Controller Settings labels the emulator buttons "A button" / "B button"
     assuming the emulator's A sits on physical A, so for N64 the labels
     lie. Z = L2 (left trigger), L/R = shoulders, Start = Start are right.
  3. **C-buttons live on the right stick** with a half-travel dead zone
     (`CSTICK_DEADZONE 0x4000`), which is fine, but the sign is only
     inferred: the plugin treats negative libretro Y as C-up, and our
     `libretroAxis` inverts the framework's positive-up Y to libretro's
     positive-down, which should be correct. Not yet confirmed on a game
     where C-up is unmistakable (Super Mario 64's first-person view).
- **Control-stick sign is right.** The plugin negates libretro Y
  (`Keys->Y_AXIS = -(radius * sin(angle))`), so our inversion produces N64
  up for stick up; forward movement in GoldenEye confirms it.

**Verification performed.** Real-content play on device by the maintainer
(GoldenEye 007, build 50). Code reading of the plugin and provider as cited;
no code changed in this entry.

**Next session (input first, then GL):**
1. Add `BundledLibretroCore.usesAnalogStick` (Mupen64Plus-Next only) and skip
   the stick-to-D-pad synthesis for it in `ControllerInputProvider.read`,
   with a unit test that an N64 stick push leaves the D-pad fields false.
2. Give N64 its own button map: either pin `mupen64plus-alt-map=False` and
   remap our `primary`/`secondary` so physical A → libretro B (N64 A) and
   physical B → libretro Y (N64 B), or introduce N64-specific `GameButton`
   cases (A, B, Z, C-up/down/left/right, L, R) as Phase 4 of the plan
   describes. The second is the real fix; the first is a one-evening stopgap.
3. Verify C-up on the right stick in Super Mario 64, then re-test GoldenEye.

## Build 50 archive gates and internal TestFlight upload (September 17, 2026)

Archived commit `a64cfe2` (`main`) for `generic/platform=tvOS`, automatic
signing, paths outside the synced tree. `verify-core-dsyms.sh --archive`: PASS,
25 core dSYMs plus the app. `archive-inventory.py`: 25 frameworks, signatures
clean. Exported with `testFlightInternalTestingOnly=true`; Xcode reported
"Upload succeeded" with no missing-dSYM or "Upload Symbols Failed" warning.
Internal testers only; not submitted to External Testers.

App Store Connect (8:01 PM upload, processed within five minutes): build 50
shows **Testing**, marked Internal, attached to **Channel 3 Internal** only.
"What to Test" notes record the build 49 cause, the fix, the controller
layout, and ask the tester to quote the load message if a launch still fails.

## N64 launch fix: Angrylion needs an LLE RSP; core errors now reach the message — build 50 (September 17, 2026)

Maintainer report from build 49 on the Apple TV: every Nintendo 64 launch
ended in "the bundled core rejected this ROM". Asked whether zipped ROMs were
the cause.

- **Not the zip.** Mupen64Plus-Next is not in the accepts-archives set, so the
  launch path expands the archive and hands the core a plain file; the
  option key prefix (`mupen64plus-`) also matched. The failure was inside
  `retro_load_game`, before the ROM is examined: asked for Angrylion with an
  HLE RSP, the core logs "Requested Angrylion but no LLE RSP available,
  falling back to GLideN64!", GLideN64 asks for a GL context the host
  declines, and the load fails with "libretro frontend doesn't have OpenGL
  support" — both lines only on stderr. Build 49 had compiled every LLE RSP
  out (`LLE=0`).
- **Fix.** The core is rebuilt with `LLE=1`, which adds only
  `mupen64plus-rsp-cxd4/rsp.c` (CC0; `nm` shows the CXD4 symbols and still
  nothing from ParaLLEl or lightning), and `launchCoreOptions` pins
  `mupen64plus-rsp-plugin=cxd4`. Ledger, manifest, and plan updated: CXD4 is
  now compiled in.
- **Diagnosability.** The host keeps a core's last `RETRO_LOG_ERROR` line and
  appends it to the rejection message ("the bundled core rejected this ROM
  (mupen64plus: failed to load ROM)"), the fixture core exercises it
  (`rejectedLoadCarriesTheCoresLoggedReason`), and
  `LibretroSession.probeBundledCoreLoadFailure` returns the reason. Probes
  now pin the same `launchCoreOptions` as a real launch
  (`channel3_libretro_probe_load_with_options`): with core defaults a probe
  tested a configuration the app never runs.
- **Regression test.** `testNintendo64CoreSelectsItsSoftwareRendererBeforeReadingTheROM`
  feeds the core a zero-filled `.z64` and asserts the refusal is "failed to
  load ROM" and not an OpenGL complaint — content-free, and it fails on the
  build 49 configuration.

**Verification performed.** `swift test --package-path Packages/Channel3Shared`:
38 tests, 0 failures. `bash Scripts/build-libretro-cores.sh mupen64plus_next`:
PASS (device and simulator). tvOS simulator `BundledCoreSmokeTests`: 18 tests,
0 failures, including the new N64 test. `test-release-readiness.py` OK (3),
`test-core-dsym-pipeline.sh` PASS, `git diff --check` clean. **Still not run:**
a real N64 game through the core; the maintainer's build 50 session is that
test.

## Build 49 archive gates and internal TestFlight upload (September 17, 2026)

Archived commit `db528d0` (`main`) for `generic/platform=tvOS` with automatic
signing, archive and derived data under the session scratch directory outside
the iCloud-synced tree. `Scripts/bump-build-number.sh --check`: version 1.0,
build 49. `Scripts/verify-core-dsyms.sh --archive`: PASS, 25 matching core
dSYMs plus the app (26 total). `Scripts/archive-inventory.py`: 25 frameworks,
signature check clean, inventory kept with the release artifacts. Exported with
`.build/ExportOptions.plist` (`app-store-connect`, `destination=upload`,
automatic signing, `manageAppVersionAndBuildNumber=false`,
**`testFlightInternalTestingOnly=true`** at the maintainer's request: internal
testers only). Xcode reported "Upload succeeded" with no missing-dSYM or
"Upload Symbols Failed" warning. Simulator `BundledCoreSmokeTests` on the
uploaded revision: 17 tests, 0 failures.

App Store Connect (7:33 PM upload, processed within ten minutes): build 49
shows **Testing**, attached to the **Channel 3 Internal** group only; "What to
Test" notes describe the N64 preview, the controller layout, and the four
things to try. Not submitted to External Testers.

What internal testers get: Nintendo 64 titles launch through Mupen64Plus-Next's
Angrylion software renderer on the cached interpreter — a slow preview that
has not been run against a real game before upload (see the entry below).

## Nintendo 64 Phase 0: Mupen64Plus-Next bundled for qualification — build 49 (September 17, 2026)

Maintainer request: "let's figure out what we need to do to add n64 support and
document a plan so we can do it", then "continue with our plan". The plan is
[`n64-support-plan.md`](n64-support-plan.md); this build is its Phase 0.

- **Mupen64Plus-Next is now the twenty-fifth bundled core**, pinned at
  `6752836de8b224febfd5708444755b77712ac939` in `Vendor/Mupen64PlusNext` and
  built by the table-driven script with the ParaLLEl RDP (Vulkan) and RSP
  (GNU lightning JIT) plugins compiled out. Build quirks (bundled zlib
  `fdopen`, bundled libpng's `TARGET_OS_MAC` check, flags reaching the
  assembler, the make-argument column now split on whitespace) are in
  `core-build-learnings.md`. `nm` on the device slice shows no `parallel_rdp`,
  `jit_`, or `vk*` symbols; it links `OpenGLES.framework` for GLideN64 and
  `AudioToolbox`.
- **Not playable yet, on purpose.** `BundledLibretroCore.requiresHardwareRenderer`
  (Mupen64Plus-Next, ParaLLEl N64, PPSSPP) keeps `platformSupport` at
  `.coreNotBundled` even though the framework is present, with a new
  explanation ("its renderer needs graphics support Channel 3 does not have
  on Apple TV yet"). The core's shipping renderer, GLideN64, needs an OpenGL
  ES 3 context the host does not provide; the app pins the Angrylion
  software RDP (`launchCoreOptions`) so the core can be exercised now.
- **Host: core options can be pinned by the app.**
  `channel3_libretro_create_with_options` records overrides before
  `retro_set_environment`/`retro_init`; `channel3_libretro_set_option`
  changes one on a live session and `GET_VARIABLE_UPDATE` reports it once.
  `LibretroSession.init(core:…coreOptions:)` merges the core's
  `launchCoreOptions` with per-call overrides. The first draft applied
  overrides after creation; the fixture core (which reads options in
  `retro_init`) caught that, so they moved into creation.
- **Host: analog input.** `Channel3LibretroInput` gains four stick axes and
  L2/R2; `input_state` answers `RETRO_DEVICE_ANALOG` (left/right index, X/Y)
  and joypad ids 12/13. `GameInput` carries −1…1 axes with Game Controller
  framework orientation; `libretroAxis` scales to ±0x7FFF and flips Y.
  `ControllerInputProvider` fills them from both thumbsticks and the
  triggers; the stick-to-d-pad synthesis for digital cores is unchanged.
- **Release gates and provenance.** `git submodule status --recursive` aborts
  on a stale gitlink in the pinned tree (`mupen64plus-rsp-paraLLEl/lightning/gnulib`,
  no `.gitmodules` mapping); `core_submodule_status_recursive` (bash) and
  `submodule_status_recursive` (Python) walk the tree instead and name the
  unmapped gitlink. `embed-license-notices.sh` now sources the shared helpers,
  embeds the Mupen64Plus-Next tree's notices plus the header-only xxHash,
  libretro-common, zlib, and libpng texts, and GlideHQ's `gpl-2.0.txt`. The
  24-core counts in `verify-core-dsyms.sh`, `archive-inventory.py`,
  `test-core-dsym-pipeline.sh`, and `test-release-readiness.py` are 25 (26
  dSYMs).
- **Licensing.** `license.md` § Nintendo 64 core admission, with a filled
  admission record, `LibretroCores/NOTICE.md`, `THIRD_PARTY_NOTICES.md`, and
  gap register **G22** (Angrylion subtree has no license text; upstream is
  MIT) and **G23** (GLideN64 declares GPLv2 but carries gles2n64 under GPLv3
  text). Both must close before a build with this core reaches external
  testers.

**Amendment before upload (same day).** The maintainer asked for the build so
he could try it, so `requiresHardwareRenderer` now lists only ParaLLEl N64 and
PPSSPP: Mupen64Plus-Next **is offered for play** in build 49, through the
Angrylion software RDP on the cached interpreter. It is a slow preview, not
the shipping renderer, and it went to internal TestFlight **without** a real
game having been run against it; `platform-support.md` carries the row as
Tier 2 with that caveat. `n64`/`ique-player` moved from the
"deliberately unsupported" smoke test to the playable list.

**Verification performed.** `swift test --package-path Packages/Channel3Shared`:
37 tests, 0 failures, including the new `AnalogInputTests` (axis range, Y
inversion, L2/R2 per port, idle input identical to the pre-analog contract)
and `hostOverridesWinOverDeclaredDefaults`. `bash Scripts/build-libretro-cores.sh
mupen64plus_next`: PASS for the device and simulator slices. tvOS simulator
(Apple TV 4K 3rd generation, tvOS 26.5) `BundledCoreSmokeTests`: 17 tests, 0
failures, `testEveryBundledCoreLoadsAndInitializes` covering all 25 cores and
`testDeliberatelyUnsupportedPlatformsNameTheirCore` confirming `n64` still
reads as not in the build. `Scripts/test-core-dsym-pipeline.sh` PASS.
`Scripts/test-release-readiness.py`: the legal-payload test passes; the
manifest-versus-`HEAD` pin test passes once this commit lands (it reads
`git ls-tree HEAD:Vendor`). **Not yet run:** `ServerRomGameplayTests` with a
real N64 ROM on the simulator and the paired Apple TV (needs `ROMM_ORIGIN` and
`ROMM_TOKEN`); that is Phase 0's exit criterion and the next step.

## 1.1: auto save & resume, save slots, readable Legal screen — build 48 (September 17, 2026)

Maintainer request after build 47: "rethink the save resume flow — a toggle
to auto save/resume that is on by default, and present save slots somehow
that is clean", plus "it is hard to read the menu items in settings".

- **Auto save & resume** (`StorageKey.autoSaveResume`, on by default), on the
  Settings page under a new *Gameplay* heading together with the bezel and
  video-preview toggles moved out of Controller Settings. On: leaving a game
  (Exit, or the app going to the background) serialises a state, writes the
  local save point, and sends it to RomM as the game's `[Auto]` slot — one
  state per game and emulator, overwritten in place through
  `PUT /api/states/{id}` (`RomMStateSyncing.updateState`, new) rather than a
  new record per exit. Launch resumes from the newest of the local save
  point and RomM's states without asking; the "Resume Game?" prompt is gone.
  Off: every launch starts fresh and nothing is written on exit; slots are
  used by hand.
- **Save slots** are RomM's states for the game, shown as cards
  (`SaveSlotCard`): the screenshot RomM keeps with the state, when it was
  written, the emulator tag, and an *Auto* badge. `RomMState` now decodes
  `screenshot.download_path`. `SaveStateSlots` (package) names the auto
  slot and orders slots this-emulator-first, newest-first.
  - **Pause menu** *Save* opens the picker with *New slot* first and every
    existing slot after it; choosing an existing slot overwrites it. *Load*
    opens the picker with the unsynced local save point first when it is
    newer than anything on RomM, then RomM's slots; loading downloads the
    state and resumes.
  - **Detail screen** "Resume from" shows the same cards: *Continue* (auto on)
    or *Start fresh* (auto off) first, then the slots, any of which pins the
    launch to that state.
- **Privacy & Legal** no longer uses a stock tvOS `List`: brand background,
  card rows with the library focus style, white section titles. The stock
  list rendered headers and the title dark grey on dark grey.
- **Toggles**: a tinted tvOS `Toggle` paints its "on" state solid colour and
  its label in the same colour, so the Gameplay and privacy toggles lost
  their text on the first try. They are untinted now, with no extra plate
  around the toggle's own.

**Verification.** Package: `updateState` request shape and `SaveStateSlots`
naming and ordering (93 tests). App unit and UI tests pass, including the
legal-screen UI test against the restyled screen. Simulator: the Settings
Gameplay group and the Legal screen were screenshot-checked. **Not
observable in the simulator:** the pause menu, the slot picker, auto-save on
exit and on backgrounding, and auto-resume — none can be opened without a
controller and the review server holds no states. These need the Apple TV:
play, exit, relaunch and expect to land where you left off with a
"Resumed from…" toast; pause → Save → New slot; pause → Load and pick it;
send the app to the Home screen mid-game and check RomM gained or updated
the `[Auto]` state.

**Release.** Build 48 (commit `ef34ae5`) was archived for `generic/platform=tvOS`
under `/tmp`, passed `verify-core-dsyms.sh` against the archive (24 cores plus
the app), and `archive-inventory.py` (bundle `games.channel3.atv` 1.0 (48), 24
core frameworks, provenance pinned to the commit). Exported with
`.build/ExportOptions.plist` at 17:09 EDT on September 17, 2026: "Upload
succeeded", `EXPORT SUCCEEDED`, no missing-dSYM or `Upload Symbols Failed`
warning. Logs and the inventory are under `.build/releases/build-48/`. Apple
processing and TestFlight group assignment not yet confirmed for builds 45–48.

## 1.1 Track 3: browse paging, sort and filter, index shelves, save-state picker — build 47 (September 17, 2026)

Third 1.1 build (`release-1.1-plan.md`, Track 3). Library data flow and
detail-screen additions; no emulation or save format changed.

- **Browse paging.** Platform and collection grids were capped at 80 games
  with no way past. `browse(...)` now asks for 60 at a time and keeps the
  query; `loadMoreBrowseResults()` appends the next page when a card within
  twelve of the end appears (`BrowsePaging.shouldPrefetch`), and stops on a
  short page or a reached total (`BrowsePaging.hasMore`). A page that lands
  after the user has opened a different browse is dropped. The "Loading
  more…" row under the grid is reserved and toggled by opacity so the last
  row never moves under focus.
- **Sort and filter chips** above each platform or collection grid: A–Z,
  Newest (`order_by=id desc`), Last Played, and All / Favorites / Played /
  With Saves. Only filters RomM's ROM endpoint answers server-side are
  offered, so paging and filtering never disagree; RomM has no "unplayed"
  filter, so that one from the plan is not there. `RomMGameQuery` gained
  `hasStates` (`has_states`). Choices reset when a new browse opens.
- **Now Playing and Backlog shelves** on Home. RomM's ROM endpoint has no
  filter for these per-user flags (checked against the review server's
  OpenAPI), so the shelves are derived from the library index the search
  screen already pulls down, and refresh with it — which `updateProperties`
  already triggers after a flag changes.
- **Save-state picker** on the detail screen. When RomM holds more than one
  state for a game, a "Resume from" row offers Newest (the existing prompt)
  or any state by age and emulator tag. A chosen state is downloaded at
  launch and applied without the prompt; if the download fails the launch
  falls back to the usual path with a toast.
- **Not in this build: Top Shelf.** It needs a new extension target, an App
  Group entitlement on an App ID that so far has none, and changes to the
  dSYM and inventory gates that expect exactly the app plus 24 cores. That is
  a build of its own, not a rider on this one.

**Verification.** `LibraryPresentationTests` gained paging, prefetch, sort
mapping, and state-label tests (9 tests in the class); the shared package
gained a query-encoding test for `has_states` and `offset` (91 tests). App
unit and UI tests pass on the second simulator. Simulator against the review
server: the chip row renders and takes focus from the hero, choosing Newest
re-sorts the Atari 2600 grid, and Played narrows it. **Not observable on the
review server:** paging (no platform there exceeds 60 games), the Now
Playing / Backlog shelves (no title carries either flag), and the state
picker (no title has two states) — all three exercise code paths whose pure
parts are unit-tested, and want a real library to confirm. **Two traps this
session:** a concurrent `xcodebuild test` on the second simulator rebuilt the
shared product directory while the paired simulator was being installed
from it, so the first screenshots were of the previous build (check the
installed binary, not the built one); and the chip labels truncated at
1080p until shortened.

**Release.** Build 47 (commit `7702bab`) was archived for `generic/platform=tvOS`
under `/tmp`, passed `verify-core-dsyms.sh` against the archive (24 cores plus
the app), and `archive-inventory.py` (bundle `games.channel3.atv` 1.0 (47), 24
core frameworks, provenance pinned to the commit). Exported with
`.build/ExportOptions.plist` at 16:24 EDT on September 17, 2026: "Upload
succeeded", `EXPORT SUCCEEDED`, no missing-dSYM or `Upload Symbols Failed`
warning. Logs and the inventory are under `.build/releases/build-47/`. Apple
processing and TestFlight group assignment not yet confirmed for builds 45–47.

## 1.1 Track 2: pairing screen, video backdrop, pause-menu save points — build 46 (September 17, 2026)

Second 1.1 build (`release-1.1-plan.md`, Track 2). Presentation and one
gameplay-menu addition; no networking, emulation, or save format changed.

- **Pairing is its own screen.** While a code is live, `ServerConnectionView`
  replaces the form with a centred layout: a 360 pt QR in a white card, the
  code at 84 pt, the `/pair/device` URL, the countdown, and Cancel / New Code
  underneath. Cancel takes focus once the code appears. This closes the
  "QR code not centred" bug from a different direction than the scroll fix
  it replaces: the old `scrollTo` lost to the focus engine because Start
  Pairing vanished under the remote and focus fell back to the top of the
  form. The `.starting` state shows the same screen with a spinner so the
  layout does not flip twice.
- **The detail clip drives its backdrop.** `ClipPlayback` owns one muted,
  looping `AVQueuePlayer`; two `PlayerLayerView`s show it, crisp and fitted
  in the panel and filled, blurred, and dimmed behind the cover and title.
  The clip is fetched and decoded once. The backdrop fades in over the cover
  wash on the layer's first-frame signal, and titles without a clip keep the
  wash. The maintainer asked whether the clip should fill the whole banner;
  the answer was no (clips are 4:3 and 240–480 lines, so full-bleed means
  either a cropped slice or a five-times upscale under text), and the
  blurred backdrop is the compromise.
- **Detail chips and background.** The title block carries capsules for
  last played, RomM rating, status, Now Playing, and Backlog. The screen sits
  on `BrandPageBackground` (the library gradient) instead of flat black.
- **Pause menu.** Shows the cover beside the actions and gains *Save Point*
  and *Load Save Point*, which until now existed only as controller
  shortcuts and were unreachable from a Siri Remote. Load is disabled when
  no local save point exists (checked when the menu opens). Both resume
  gameplay after acting so the status toast is seen over the running game.
- **Sidebar connection pill** shows the hostname on two lines instead of
  truncating it.

**Verification.** The pairing UI test (`testDevicePairingPresentsQRCodeAndShortCode`)
now also asserts that Cancel holds focus once the code appears and that the
form's Test Connection button is gone. Simulator checks against the review
server: the Elite detail with the clip playing in the panel and blurred
behind the title, Home with the two-line hostname, and the stubbed pairing
flow (start → centred QR, code `ABCD1234`, Cancel focused). **Not checked in
the simulator:** the pause menu (no keyboard path opens it — see
`tvos-ui-learnings.md`) and the save-point buttons; these need the Apple TV
with a controller. **One trap found:** an `accessibilityIdentifier` on a
SwiftUI stack propagates to every child and overrode the code label's own
identifier; the first test run failed on that and the container identifier
was removed.

**Release.** Build 46 (commit `3317422`) was archived for `generic/platform=tvOS`
under `/tmp`, passed `verify-core-dsyms.sh` against the archive (24 cores plus
the app), and `archive-inventory.py` (bundle `games.channel3.atv` 1.0 (46), 24
core frameworks, provenance pinned to the commit). Exported with
`.build/ExportOptions.plist` at 15:06 EDT on September 17, 2026: "Upload
succeeded", `EXPORT SUCCEEDED`, no missing-dSYM or `Upload Symbols Failed`
warning. Logs and the inventory are under `.build/releases/build-46/`. Apple
processing and TestFlight group assignment not yet confirmed.

## 1.1 Track 1: card focus system, placeholder covers, hero backdrop — build 45 (September 17, 2026)

First build of the 1.1 polish release (`release-1.1-plan.md`). Everything in
this build is presentation; no networking, emulation, or save path changed.

- **One focus style for every card.** `Channel3/App/LibraryCardStyle.swift`
  adds `CardFocusStyle`, a `ButtonStyle` that grows the focused card, casts a
  shadow and a brand glow, and draws nothing over the artwork. It replaces
  `.buttonStyle(.plain)` on the game, platform, and collection cards, the
  featured hero, Surprise Me, the onboarding hero, and the settings rows. The
  plain style's white plate was washing out cover art on every focused card.
- **The focused card is on top.** `.raisedWhenFocused()` watches the
  button's focus with a `@FocusState` and sets `zIndex(1)` while focused, so
  the grown card is no longer painted over by the next sibling in a
  `LazyHStack` or `LazyVGrid` (the "selected game not on the top layer" bug).
  `.focusRing(cornerRadius:)` adds a thin highlight ring on the artwork.
- **Generated placeholder covers.** A game RomM has no art for now shows its
  title and platform on a gradient tinted per platform slug
  (`GeneratedCover`, `PlaceholderTint.hue(for:)`, an FNV-1a hash so the colour
  is stable across launches) instead of a flat rectangle with a controller
  glyph. `RomMArtwork` only shows it once the load has answered, so a cover
  that is arriving is not flashed under the placeholder first.
- **Hero backdrop.** The featured hero no longer stretches a portrait cover
  into a 360 pt banner. The cover sits inset at its own shape over a blurred
  wash of itself. A blurred title screen was tried first and dropped: most
  8-bit title screens are black, and the banner went with them.
- **Platform cards** use one 26 pt two-line title instead of shrinking long
  names to 30 %, and every count goes through `gameCountLabel` ("1 game").
- **ROM detail showcase** (maintainer request, same day). The detail screen
  opens on a 440 pt panel: the cover, the title block, and — when RomM has
  it — the gameplay clip playing at once (`FocusVideoPreview` gained
  `autoplay` and a `gravity`; the clip is fitted, not cropped, over the title
  screen as its poster) or, failing a clip, the title screen or first
  screenshot. With no media the text takes the panel. About and the remaining
  screens sit in a column beside Play rather than below it: tvOS scrolls the
  focused control toward the centre, so a page taller than the screen slid the
  showcase off the top as soon as Play took focus. `RomMArtwork` gained a
  `contentMode` so a still can be letterboxed.

**Verification.** `LibraryPresentationTests` (4 tests: pluralisation, hue
stability and casing, hue range, and that the twelve bundled-platform slugs
spread over at least 8 of 12 hue buckets) pass on the tvOS simulator.
`GameplayFullscreenUITests/testCardStyledHeroTakesFocusAndActivates` pins that
a card with the custom style still takes remote focus and fires on Select,
which is the classic way a custom `ButtonStyle` breaks tvOS. Driven by hand on
the Apple TV 4K (3rd generation) simulator against the review server: the
focused shelf card sits above its right-hand neighbour with the video preview
playing, the grid card is raised with its ring intact, placeholder covers
render in shelves and grids, the Platforms grid shows uniform titles and
"1 game" for DOS, and the detail screen was checked for all three media
cases (Elite: clip playing beside the title with About and a screenshot to
the right; a still-only title; Draconian: cover and text only) without the
page scrolling. **Not yet checked on the real Apple TV:** the lift animation
under a Siri Remote swipe and the shadow's cost on a full shelf
(`tvos-ui-learnings.md` §6).

**Release.** Build 45 (commit `ca50084`) was archived for `generic/platform=tvOS`
under `/tmp`, passed `test-core-dsym-pipeline.sh`, `verify-core-dsyms.sh` against
`.build/cores` (24) and against the archive (24 cores plus the app), and
`archive-inventory.py` (bundle `games.channel3.atv` 1.0 (45), 24 signed core
frameworks, provenance pinned to the commit). Exported with
`.build/ExportOptions.plist` at 14:29 EDT on September 17, 2026: "Upload
succeeded", `EXPORT SUCCEEDED`, no missing-dSYM or `Upload Symbols Failed`
warning. Logs and the inventory are under `.build/releases/build-45/` (ignored
by Git). Apple processing and TestFlight group assignment not yet confirmed;
the export plist carries no `testFlightInternalTestingOnly`, so the build is
eligible for external groups once processed.

## App Store submission staged and build 44 sent to external testers (September 16, 2026)

At the maintainer's direction (legal gates set aside for now; see
`legal/compliance-gap-register.md`), App Store Connect app `6812823444` was
completed for a 1.0 submission and build 44 was pushed toward external testers:

- **TestFlight.** Build 38 was removed from Beta App Review (it had sat at
  "Waiting for Review" since the morning) and build 44 was added to both
  `Channel 3 Internal` and `External Testers` with "What to Test" notes, then
  submitted to Beta App Review. Only one build per version may be in Beta App
  Review at a time, which is why 38 had to be withdrawn first. Testers get 44
  as soon as Apple approves it; the public link stays
  `https://testflight.apple.com/join/BJQVZdAJ`.
- **Version 1.0 (tvOS).** Build 44 attached (the layered App Store icon and
  Home Screen icon now show in the record header). App Review contact set to
  the maintainer (`brandon@price.consulting` and phone number), "Sign-in
  required" left **unchecked** for now, review notes entered from
  `legal/app-store-submission-pack.md` §10 with a placeholder REVIEW ACCESS
  section, and release set to **automatic after approval**.
- **Pricing and availability.** Base price **US $9.99** (tier applied to all
  175 storefronts), available in all countries or regions on release, no
  pre-order. The July 31 `$14.99` decision covered a universal iOS + tvOS app;
  the iOS target was dropped on September 14, so the tvOS-only client took the
  tier `pricing-and-marketing.md` originally researched.
- **App Privacy.** Published: data collected = Product Interaction and Other
  Diagnostic Data, purpose Analytics only, not linked to identity, not used
  for tracking. Matches `PrivacyInfo.xcprivacy` and `analytics.md`.
- **App Information.** Content rights: "contains, shows, or accesses
  third-party content and I have the necessary rights." License agreement:
  Apple's standard EULA. Age rating questionnaire answered "none/no"
  throughout (the app ships no content, no web access, no UGC, no social,
  no chat, no ads, no gambling), calculated 4+, then **overridden to 13+**
  (12+ in Vietnam and Korea, A14 in Brazil) because user libraries can hold
  mature titles.
- **Submission.** **Submitted to App Review on September 16, 2026 at about
  9:30 PM EDT** (App Store Connect: "1 Item Submitted. It can take up to 48
  hours to be reviewed"). Before the click, the reviewer access from
  `APPLE-TESTING.md` went in: "Sign-in required" checked with the temporary
  `appreview` account for the dedicated review server
  `channel3-review.longhair-tet.ts.net` (RomM 5.2.0, heartbeat and
  `/pair/device` verified over public TLS), and the notes gained the pairing
  steps plus a NETWORK SPEED paragraph stating that Channel 3 is built for a
  LAN-local RomM server and the internet-exposed review server exists only for
  this review. Notes are 3,990 of 4,000 characters. The end-to-end pairing
  check on a real Apple TV that `APPLE-TESTING.md` asked for was **not** done
  before submitting; the maintainer chose to submit. Remove the `appreview`
  account and the review server once Apple finishes.

Not done: G20 counsel clearance of the name, the public source release URL
(the description says notices are in the app), and the DSA trader
verification, which Apple is still processing.

## BIOS platforms play when the firmware is in RomM — build 44 (September 16, 2026)

The maintainer's rule for Sega Saturn, PC-FX, and ColecoVision: if the system
works in RomM, the user has already uploaded its BIOS there, so Channel 3
should use it rather than refuse. RomM's platform payload already lists the
uploaded firmware, and its web player reads the files from
`GET /api/firmware/{id}/content/{file_name}`.

**What changed.** `RomMPlatform` decodes `firmware` (`RomMFirmware`: id,
platform, file name, size, missing-from-disk flag) and answers
`firmware(matching:)` for a core's `requiredBIOSFileNames`, case-insensitively
and ignoring rows RomM has lost from disk. `platformSupport(for:)` upgrades
`.requiresBIOS` to `.supported` when a match exists, and a new
`platformSupport(forGame:platforms:)` lets games — which carry only a slug —
be judged with the platform list; every card, hero, shelf, and the detail
screen use it. At launch, `stagedFirmwareDirectory(for:game:)` downloads each
matching file into `Caches/Firmware/<platform id>/` (skipping files already
present at RomM's reported size) and hands that directory to the core as its
system directory. Pairing now requests `firmware.read`; a device paired before
build 44 gets a 403 on the download and is told to pair again. Without an
upload the platform stays hidden, as build 43 decided.

Firmware is never bundled, never sideloaded, and never treated as a ROM: it is
fetched from the user's own server exactly as the ROM is. FDS, TurboGrafx-CD,
Amiga CD32, and DSi stay unmapped — their firmware need is per platform, not
per core, which this change does not model yet.

**Verification** — see the build 44 entry under "Verification performed".

**Shipped:** build `1.0 (44)`, commit `6935eb8`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 at 20:13 EDT with
`-exportArchive -allowProvisioningUpdates`: "Upload succeeded",
`** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload warning.
`verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM, and
the archive inventory was preserved. It reaches the `Channel 3 Internal` group
automatically; external distribution still waits on the open release gates.
Testers must pair again to pick up the `firmware.read` scope.

## Unplayable systems are hidden, not shaded — build 43 (September 16, 2026)

Following the build 42 slug audit, the maintainer decided that a system Channel 3
cannot run should not appear on the Apple TV at all. Builds 32–42 listed every
platform the server reported and shaded the unplayable ones with a reason
(recorded in `coordination.md`, July 25, 2026); that decision is reversed.

**What changed.** `playablePlatforms(_:)` and `playableGames(_:)` in
`LibraryView.swift` keep only `PlatformSupport.supported`, and every library
list goes through them: the Platforms shelf and grid, the Continue Playing /
Recently Added / Favorites shelves, the featured hero, search results (and the
"N games" summary), and browse results with their hero. Support is resolved once
per distinct slug per pass, since the availability check is a file stat and a
browse page can hold hundreds of games from one platform. Surprise Me now passes
the playable platform IDs to RomM's random-game endpoint, so the dice cannot
land on a hidden system. The unplayable `PlatformSupport` cases and their
explanations remain for the ROM detail screen and launch guard. ScummVM stays
out of scope: RomM's catalogue has no core for it.

On the website audit (`channel3.games/#systems`): all 24 listed cores are built
into every archive (the build 42 archive inventory has exactly those 24
frameworks) and every one passes `testEveryBundledCoreLoadsAndInitializes` on
each test run. But three listed systems — Sega Saturn, PC-FX, and ColecoVision —
are firmware-blocked and cannot be played as shipped, so the site overstated
them; the website source drops those rows and says why (see the separate
`channel3-website` repository). Of the remaining 21, nine plus Commodore 64 and
PlayStation have rendered a real game on the Apple TV (Tier 1); the other ten
are init-only (Tier 2) because the paired server has no ROM for them.

**Verification** — see the build 43 entry under "Verification performed".

**Shipped:** build `1.0 (43)`, commit `c539b94`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 at 19:31 EDT with
`-exportArchive -allowProvisioningUpdates`: "Upload succeeded",
`** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload warning.
`verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM, and
the archive inventory was preserved. It reaches the `Channel 3 Internal` group
automatically; external distribution still waits on the open release gates.

## Five bundled cores were hidden behind "No bundled core" — build 42 (September 16, 2026)

Asked why Atari 7800, ScummVM, and Sega 32X games could not be played, the
answers turned out to be three different things, and only one was licensing.
**Atari 7800** was a slug bug: ProSystem is built, licensed (GPL-2.0-only),
and in the bundle, but `bundledCore(forRomMPlatformSlug:)` only matched
`atari-7800` while RomM's slug is `atari7800`. Build 27 had fixed the same
mismatch for `atari2600`/`gamegear`/`sms` without checking the rest of the
table. Re-deriving the resolver from RomM's EmulatorJS catalogue
(`_EJS_CORES_MAP`) found five bundled cores hidden the same way: Atari 7800
(`atari7800`), Atari 5200 (`atari5200`), Jaguar (`jaguar`), Lynx (`lynx`), and
Virtual Boy (`virtualboy`). **Sega 32X** is licensing: PicoDrive's
non-commercial terms, dropped July 16, 2026. **ScummVM** is neither: RomM's
catalogue has no core for it, so it was never in scope.

**What changed.** The resolver now carries every slug in RomM's catalogue whose
core Channel 3 ships, including the hardware-revision variants (`sfam`,
`game-boy-pocket`, `sega-nomad`, `swancrystal`, …), with the older hyphenated
spellings kept as `fs_slug` aliases. Deliberately unbundled cores stay mapped
under RomM's real slugs (`sega32`, `segacd`, `3do`, `arcade`, `neogeoaes`,
`n64`, `psp`) so the card says "Core not in this build" and names the core
instead of the generic caption. `fds`, `turbografx-cd`, `amiga-cd32`, and the
DSi slugs are left unmapped on purpose: their core ships but would need
firmware Channel 3 does not, and the BIOS gate is per core.
`testCurrentRomMShortPlatformSlugsMapToBundledCores` now pins the whole
catalogue, and three new tests pin the playable, named-but-unbundled, and
unmapped groups. The full matrix, with the reason behind every unsupported
platform, is the new [`platform-support.md`](platform-support.md).

**Verification** — see the build 42 entry under "Verification performed".

**Shipped:** build `1.0 (42)`, commit `6657996`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 at 19:16 EDT with
`-exportArchive -allowProvisioningUpdates`: "Upload succeeded",
`** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload warning.
`verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM, and
the archive inventory was preserved. It reaches the `Channel 3 Internal` group
automatically; external distribution still waits on the open release gates.

## TurboGrafx-16 fills its bezel window too — build 41 (September 16, 2026)

Capturing one title per platform for the build 40 demo showed *1943 Kai*
(TurboGrafx-16, Beetle PCE Fast) letterboxed inside its bezel with ~65 px of
black on each side. Beetle PCE Fast declares `6/5 × 243/height` — Mednafen's
pixel-aspect answer for the PC Engine's 256-wide mode, 1.215 for a 240-line
frame — which is 10% narrower than the 4:3 CRT window and so outside the 8%
rule, while its 256×240 pixels are 17% off. Every other bundled core's
declaration or pixels already lands inside the default.

**What changed.** `BezelWindow.pictureRect` takes a `tolerance` parameter
(default `stretchTolerance`, still 8%), and `LibraryGameView` passes a per-core
value: 12% for `mednafenPceFast`, the default for every other core. The rule
is widened for that one core only, on the maintainer's call, rather than for
everyone. `BezelWindowTests` pins both outcomes for the PCE declaration.

**Verification** — see the build 41 entry under "Verification performed".

**Shipped:** build `1.0 (41)`, commit `e34ad1f`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 at 18:55 EDT with
`-exportArchive -allowProvisioningUpdates`: "Upload succeeded",
`** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload warning.
`verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM, and
the archive inventory was preserved. It reaches the `Channel 3 Internal` group
automatically; external distribution still waits on the open release gates.

## The picture fills the bezel's CRT window — build 40 (September 16, 2026)

Build 39 drew the ScreenScraper bezel over a game frame fitted to the screen's
full height, on the assumption that the bezel's window was cut for that. It is
not: every console bezel on the server cuts the same 4:3 window with ~100 px
rounded corners and barrelled sides (measured, see
[`romm-scraped-media.md`](romm-scraped-media.md) §3), while the frames are
narrower (NES 1.067, SNES 1.143) or wider (Genesis 1.429). So an NES title played
as a hard rectangle floating inside a curved window with ~140 px of black each
side, and a Genesis title lost ~55 px of game under each pillar.

**What changed.**

- `BezelWindow` (`Channel3Domain`) finds the transparent window in the decoded
  bezel's own alpha, so there is no per-platform table, and lays the picture out
  to it: stretched to the window's exact bounds when the window is within 8% of
  either the core's declared display aspect or the frame's pixel aspect (the
  window was cut for this picture and a television stretched it the same way),
  otherwise fitted and centred inside the window at its own aspect. The bezel's
  opaque corners then round the picture off — the CRT look the bezel was drawn
  for, with every game pixel visible.
- `LibretroSession.displayAspectRatio` exposes `retro_game_geometry.aspect_ratio`
  from the host (`channel3_libretro_display_aspect_ratio`), which now also
  records a core's later `RETRO_ENVIRONMENT_SET_GEOMETRY`. The fixture core
  declares 4:3 for its 1×1 frame so the test can tell the two apart.
- `LibraryGameView` scans the window off the main actor after the bezel decodes,
  and only uses the new layout when a bezel *and* a window exist. No bezel,
  bezels off in Settings, or an undetectable window (no alpha, all window, or
  none) leaves the full-height fit exactly as it was.

**Verification** — see the build 40 entry under "Verification performed".

**Shipped:** build `1.0 (40)`, commit `8ac9864`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 at 18:02 EDT with
`-exportArchive -allowProvisioningUpdates`: "Upload succeeded",
`** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload warning.
`verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM, and
the archive inventory was preserved. It reaches the `Channel 3 Internal` group
automatically; external distribution still waits on the open release gates.

## Scraped media: bezels, video previews, and screens — build 39 (September 16, 2026)

RomM 5.2's `scan.media` config can fetch more than the cover — this server's
config now lists `box2d`, `screenshot`, `manual`, `bezel`, `video`, `box3d`, and
`title_screen`. The app decoded none of it. It now uses the pieces that suit a
ten-foot UI, and every one of them is optional: a title RomM has no extra media
for looks exactly as it did before.

**Where the data lives.** Verified against `https://romm.dacrib.net` (RomM 5.2.0,
ScreenScraper as the only artwork source) with ROM 65, *Golden Axe* (Genesis):

- Top-level `path_video` (`roms/3/65/video/video.mp4`) and `merged_screenshots`
  (already origin-rooted, `/assets/romm/resources/roms/3/65/screenshots/0.jpg`).
- `ss_metadata.{bezel_path, box3d_path, title_screen_path, video_path}`, all
  **relative to the resources tree**, unlike the cover paths which arrive rooted at
  `/assets/romm/resources/`. RomM's own frontend prefixes them the same way
  (`frontend/src/v2/utils/playerBezel.ts`, issue #3939). `gamelist_metadata` can
  carry `box3d_path`, `title_screen_path`, and `video_path` too and is used as a
  fallback.
- The resources tree is served **without authentication** (`curl -I` with no
  cookie or token returns 200), with `Accept-Ranges: bytes`. The bezel is a
  1920×1080 PNG (259 KB), the title screen 320×224, the 3D box 325×600, and the
  clip a 9.5 MB MP4.

**What changed.**

- `RomMGame.media` (`RomMGameMedia` in `Channel3API`): `videoPath`, `bezelPath`,
  `titleScreenPath`, `box3DPath`, `screenshotPaths`, each normalised to the
  origin-rooted form the cover already uses so the existing artwork loader serves
  all of them. A provider blob of unexpected shape, a null blob, or blank paths
  decode as `.none` rather than failing the ROM. `RomMGameMediaTests` covers the
  live shapes above, absence, nulls, blanks, the gamelist fallback, and a
  malformed blob.
- **Bezel during play.** `LibraryGameView` fetches `bezelPath` beside the ROM
  (never ahead of it — a slow bezel cannot delay the first frame), decodes it at
  1920 px, and draws it edge to edge over the game frame, below the pause and
  resume overlays. ScreenScraper's `bezel-16-9` art has its window cut for a
  full-height, centred 4:3 picture, which is exactly how the frame is already
  fitted, so no geometry changes were needed. The save-state screenshot is taken
  from the raw frame and never includes the bezel.
- **Video preview on focus.** `FocusVideoPreview` sits over the cover on every
  shelf/grid `GameCard` and the featured hero. Once a card has held focus for
  one second it streams the clip muted and looping through a bare
  `AVPlayerLayer`, fading in on `readyToPlay`; losing focus releases the player.
  Only the focused card can be playing, so there is at most one player alive.
  Reduce Motion disables it. The rules are written up as
  [`tvos-ui-learnings.md`](tvos-ui-learnings.md) §7.
- **Screens on the detail screen.** Up to three 4:3 stills — the title screen
  first, then screenshots — sit under the summary. Decorative, unfocusable, and
  absent for a title without any.
- **Two Settings toggles** under a new "Artwork" section: *Show bezels during
  play* and *Play video previews*, both default on, stored under
  `channel3.artwork.game-frames` (the naming test forbids the former product name "Bezel" in a key) and `channel3.artwork.video-previews` (added to
  `StorageKey.all`, so the naming tests pin them).
- The gameplay clip streams straight from its resource URL. Because RomM serves
  that tree without a token, `ServerConnectionCoordinator.resourceURL(path:)` only
  needs the origin — the bearer token still never reaches a view.
- **Cover clipping fixed in `RomMArtwork`** (pre-existing, found while checking the
  detail screen): the filled image lived inside the `ZStack`, so a wide cover scan
  (Contra III's front-and-back sheet) grew the stack to its own scaled width and
  was clipped only at that size — the 360pt detail cover spilled 146pt past each
  edge and under the title. The image is now an overlay on the gradient, which
  takes exactly the proposed size, so the clip is the caller's frame.

**Not done, deliberately.** The 3D box (`box3DPath`) is decoded but not drawn:
it needs a card layout with a different aspect ratio and transparent background
rather than a path swap. Manuals are PDFs, which tvOS has no viewer for.

**Verification** — see the build 39 entry under "Verification performed".

**Shipped:** build `1.0 (39)`, commit `d4fc5f0`, archived for `generic/platform=tvOS`
and uploaded on September 16, 2026 with `-exportArchive -allowProvisioningUpdates`:
"Upload succeeded", `** EXPORT SUCCEEDED **`, no missing-dSYM or symbol-upload
warning. `verify-core-dsyms.sh --archive` reported 24 core dSYMs plus the app dSYM,
and the archive inventory carries the commit and all 25 submodule SHAs. It reaches
the `Channel 3 Internal` group automatically; the external group still waits on the
build 38 Beta App Review and the open release gates.

## Renamed to Channel 3 — September 14, 2026

The project was renamed **twice** on September 14, 2026: first from `romm5` to
**Bezel**, then — the same day — from Bezel to **Channel 3** (website
`channel3.games`). Bezel was abandoned within hours of adoption when the
trademark clearance search that should have preceded it found
[retrobezel.com](https://retrobezel.com) already shipping an identically-named
retro game launcher, and found "bezel" to be near-generic in emulation. The full
evidence for both searches is in [`legal/trademark.md`](legal/trademark.md) §3.1.
The iOS/iPadOS shell target was dropped in the same work. Apple TV is now the
only supported platform.

The table below maps the original `romm5` identifiers straight to the final
Channel 3 ones; the Bezel names it passed through in between are of no ongoing
interest except as commit history.

| Was | Now |
| --- | --- |
| `github.com/brandon-dacrib/romm5` | `github.com/brandon-dacrib/channel3` |
| `Romm5TV.xcodeproj`, scheme/target `Romm5TV` | `Channel3.xcodeproj`, scheme/target `Channel3` (display name `Channel 3`) |
| `Romm5TV/`, `Romm5TVTests/`, `Romm5TVUITests/` | `Channel3/`, `Channel3Tests/`, `Channel3UITests/` |
| `Packages/Romm5Shared` — `Romm5Domain`, `Romm5API` | `Packages/Channel3Shared` — `Channel3Domain`, `Channel3API` (`EmulatorKit` unchanged) |
| `games.romm.romm5` (+ `.tests`, `.uitests`, `.coretest`) | `games.channel3.atv` (+ `.tests`, `.uitests`, `.coretest`) |
| Keychain service `net.dacrib.romm5` | `games.channel3.atv` |
| C symbol prefix `romm5_libretro_*`, `romm5_copy_dns_search_domain` | `channel3_libretro_*`, `channel3_copy_dns_search_domain` |
| Env var prefix `ROMM5_*` (UI-test hooks, `ROMM5_RUN_LIVE_SERVER_TEST`) | `CHANNEL3_*` |
| UserDefaults/Keychain keys `romm.server.origin`, `romm.install.identifier`, `romm.device.credentials`, `romm.play-sessions.pending` | `channel3.*` equivalents, collected in `StorageKey` (renamed September 15, 2026) |
| SwiftUI accessibility identifiers `romm-*` | `channel3-*` |
| `romm.games` | `channel3.games` |
| `Romm5iOS/`, `Romm5iOS.xcodeproj`, `project-ios.yml` | removed |

Removed with the iOS target: `Scripts/embed-ios-libretro-cores.sh` (referenced only
by the deleted iOS project), the two iOS `xcodebuild` invocations in
`Scripts/ci-build.sh`, the iOS path filters in `.github/workflows/tvos.yml`, and all
iOS spec handling in `Scripts/bump-build-number.sh` (including its now-meaningless
`--no-generate` flag) and `Scripts/test-bump-build-number.sh`.

**Verified on September 14, 2026** on this machine with Xcode 26.6 (17F113):

- `swift test --package-path Packages/Channel3Shared` — all XCTest suites plus 21 Swift
  Testing tests pass.
- tvOS simulator Debug `test` (Apple TV 4K 3rd gen, signed — not
  `CODE_SIGNING_ALLOWED=NO`, which breaks the Keychain): `** TEST SUCCEEDED **`.
  `Channel3Tests` and `Channel3UITests` both pass, including
  `GameplayFullscreenUITests`, which asserts the on-screen "Channel 3 privacy
  information" label and so proves the renamed user-facing strings are consistent
  end to end.
- tvOS Release generic-device build: `** BUILD SUCCEEDED **`.
- `Scripts/test-bump-build-number.sh` and `Scripts/test-release-readiness.py` pass.

## Original brand art — September 14, 2026

### Application palette follow-through — September 15, 2026

The tvOS interface now uses `BrandPalette`, sourced from the controller art:
blue `#4C8BF5` / `#1E4FB8`, highlight `#BFE4FF`, navy `#121A2B` / `#04060B`,
and glow `#2B7CF0`. Library and controller backgrounds, sidebar selection,
onboarding artwork, pairing panels, settings accents, and missing-artwork
placeholders use these shared colors. Privacy toggles use the same blue tint;
system button styles keep their legible default labels. Success, warning, and destructive-action colors retain their
semantic meanings. `BrandIdentityTests` pins the palette to the artwork values.

The website uses the same palette and refreshed simulator captures. Build 38
is retained as instructed by `docs/release-workflow.md`; internal TestFlight
still requires the new signing setup and App Store Connect record.

Verified with a signed Debug simulator build and the `BrandIdentityTests`
suite on Apple TV 4K (3rd generation), tvOS 26.5. All six identity/palette tests
pass. Website CSS builds, theme-cycle checks, and all 13 redirect cases pass.

RomM's isotipo and everything derived from it were removed and replaced with
original Channel 3 art. `Channel3/Assets.xcassets/RommIsotipo.imageset` is deleted;
`Channel3Mark.imageset` replaces it, and `LibraryView.swift` and
`ServerConnectionView.swift` now render `Image("Channel3Mark")`. All ten layered
app-icon and top-shelf images were regenerated at their exact existing
dimensions.

**The mark** is a game controller — a d-pad, Select and Start, and two face
buttons. That layout is unmistakably 8/16-bit, so the retro reference lives in
the *form*, while the rendering follows Apple's current icon language: one simple
subject, soft dimensional lighting, a rich gradient ground, no outline strokes,
and real negative space so the parallax layers have room to move.

Two earlier attempts were rejected and are worth recording, because each failed
for a reason that constrains the next one:

- A **toy television with a big numeral 3**, answering a brief of "an icon a
  four-year-old would remember". Legible, but it read as a children's app rather
  than a $14.99 enthusiast tool.
- **Literal pixel art** — a 54×26 sprite with 1px black outlines, nearest-neighbour
  upscaled. It was genuinely retro, but at the 400×240 small-icon size blocky
  edges read as damage rather than as style, and heavy outlines are the opposite
  of Apple's current icon language. The only pixel reference that survived is the
  graph-paper grid on the ground.

Palette is blue, and deliberately neither RomM's purple nor the graphite-and-amber
of the short-lived Bezel mark: ground `#121A2B` → `#04060B` with a `#2B7CF0` lift,
shell `#4C8BF5` → `#1E4FB8`, d-pad `#FFFFFF` → `#F2F7FF`, Select/Start `#123A86`,
face buttons `#BFE4FF` and `#8FD8FF`.

**The wordmark is a bitmap face**, used on the top shelf banner. romm.app does
the same, and it is the right place for the retro signal: pixels in the type read
as genre, where pixels in the app icon read as damage at 400×240 and fight
Apple's icon language. The glyphs are defined in `Scripts/make-brand-art.swift`
rather than taken from a font, so the wordmark is original work with no
font-licensing question attached to a shipped asset. `swift Scripts/make-brand-art.swift <dir> avenir`
renders the earlier proportional version for comparison.

**The in-app mark is a rounded tile**, not a bare controller. At 2.30:1 the
controller on a square canvas would render as a thin strip; the tile keeps it
legible at the 58pt and 86pt sizes `LibraryView` and `ServerConnectionView`
actually use.

**The app icon is a three-layer parallax stack**, which is the tvOS-native part
of the design and the reason the mark is drawn in separable passes:

| Layer | Contents | Notes |
| --- | --- | --- |
| `Controls.imagestacklayer` (front) | d-pad, Select/Start, face buttons | Travels furthest on focus, so the controls lift off the face |
| `Shell.imagestacklayer` (middle) | the controller body, bevel, grain, sheen | Travels less |
| `Background.imagestacklayer` (back) | gradient, graph-paper grid, grain, vignette | Static, fully opaque as tvOS requires |

Each stack's `Contents.json` lists layers **front-to-back**, which is the order
above. Verified in the built app: the compiled `Assets.car` reports
`App Icon - Small/Background/Background`, `App Icon - Small/Shell/Shell` and
`App Icon - Small/Controls/Controls`, so all three are being consumed rather than
silently dropped. The previous single `Logo.imagestacklayer` is removed.

The top shelf banner and the in-app mark are not layered, so they composite shell
and controls together via `drawController`.

**A vector master lives at [`../Design/channel3-mark.svg`](../Design/channel3-mark.svg).**
tvOS layered app icons and the tvOS App Store icon are **PNG-only** — Apple accepts
no SVG or PDF for either, and every layer must be supplied at its exact pixel size —
so the shipped icon cannot be vector. The SVG is the scalable master for the website,
store marketing, and press, and it is emitted from the same geometry constants the
rasters use, so the two cannot drift. Its grain is an `feTurbulence` filter rather
than baked specks, keeping it resolution-independent.

**Provenance.** Every pixel is emitted from primitives by
[`Scripts/make-brand-art.swift`](../Scripts/make-brand-art.swift), which is
committed for exactly that reason: the art is regenerable and its originality is
demonstrable rather than asserted. Re-running the script reproduces the
installed PNGs byte-for-byte (verified). It takes an output directory and writes
the asset-catalogue tree:

```bash
swift Scripts/make-brand-art.swift /tmp/channel3-art
```

The ledger row in [`license.md`](license.md), the notice in
`THIRD_PARTY_NOTICES.md`, and gap **G19** were all updated in the same change, as
the licensing-ledger rule requires. G8 (the reported RomM Discord permission)
drops to record-keeping: nothing in the product depends on it any more.

## Release path validated for build 38 — September 15, 2026

Everything short of signing and upload is verified against the renamed project:

- **Unsigned Release archive succeeds** and reports `games.channel3.atv`, `1.0 (38)`,
  with 24 core frameworks embedded, the `Legal/`, `LICENSE`,
  `THIRD_PARTY_NOTICES.md` and `PrivacyInfo.xcprivacy` payload present, and 25 dSYMs.
- **Both pre-archive gates pass:** `Scripts/verify-core-dsyms.sh --artifacts .build/cores`
  reports 24 matching core dSYMs, and `Scripts/test-core-dsym-pipeline.sh` confirms
  optimized code is unchanged and each dSYM matches its final binary.
- **Store metadata is drafted with verified character counts** — app name 9/30,
  subtitle 29/30, promotional text 135/170, keywords 90/100 — in
  [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §1–2.
  The subtitle has one character of headroom.
- **`.build/ExportOptions.plist` needs no change**: it names no bundle identifier and
  signs automatically against team `CSDN779BKK`.

**The USPTO record for `CHANNEL 3` was verified** the same day and is largely
favourable — no live registration covers this product's classes. Details and TSDR
links in [`legal/trademark.md`](legal/trademark.md) §3.1; the open question is
another game studio's common-law use, tracked as G20 (now S2).

**Not done, and deliberately out of this change:**

- ~~The app still uses RomM's isotipo as its logo.~~ **Done the same day** — see
  "Original brand art" below. G19 is closed and no RomM-derived visual material
  remains.
- **A new App Store Connect record is required, and the upload is blocked on
  credentials.** `games.channel3.atv` cannot be applied to the existing
  `games.romm.romm5` record, so build 37 and its TestFlight history stay behind and
  current testers must re-pair. Beyond the record itself, this Mac now has **only an
  Apple Development identity and no provisioning profiles** (checked September 15,
  2026), so `-exportArchive` cannot sign for the App Store until the team
  `CSDN779BKK` Apple ID signs in to Xcode and mints a distribution certificate. The
  ordered runbook is at the top of [`release-workflow.md`](release-workflow.md).
- **`channel3.games` is not registered yet** (expected September 15, 2026), so every
  `support@channel3.games` and `https://channel3.games/...` reference in the docs is currently dead —
  tracked as **G21**.
- **"Channel 3" has not been trademark-cleared** — tracked as **G20**.
- **The iOS core slices are still built.** `Scripts/build-{gambatte,fceumm,blastem}-core.sh`
  and `Scripts/build-libretro-cores.sh` still build and verify `iphoneos`/`iphonesimulator`
  dylibs that nothing consumes now. Removing them halves core build time but is core-build
  surgery ([`core-build-learnings.md`](core-build-learnings.md)) and was kept separate from
  the rename so the rename could be verified on its own.

## Website moved to channel3.games, and the last old-name identifiers — September 15, 2026

The rename reached the website and the app's persisted storage. Neither was
covered by the September 14 work.

**The website** lives in a separate repository (`brandon-dacrib/channel3-website`,
renamed the same day from `romm5-website`) and is deployed as Cloudflare Workers
static assets. All copy, titles, meta/Open Graph tags and canonical URLs now read
Channel 3 and `channel3.games`, and the contact address is **support@channel3.games**
— the address the legal package already commits to. References to *RomM itself*
were deliberately left alone: RomM is the upstream server this app is a client
for, so the requirement banner, the romm.app links, the `romm_link_click`
analytics event and the mock server keep their names.

**The site was still serving the RomM isotipo.** `public/img/app-icon-1024.png`
was byte-identical to the asset recorded in [`legal/trademark.md`](legal/trademark.md) §1
(SHA-256 `4de10bdf…`), with the other three icons resizes of it, so the site was
publishing RomM's logo as its own mark and as its `og:image` months after the app
deleted it. The site's icon generator is now a port of `Scripts/make-brand-art.swift`
and draws the Channel 3 television mark from the same primitives.

**`romm.games` had to be redirected, not just abandoned.** Renaming the Worker in
`wrangler.jsonc` creates a *new* Worker and leaves the old one running on its
custom domains, so the entire pre-rename site — isotipo included — stayed live
after the new site deployed. A redirect-only Worker now deploys under the original
`romm5-website` name, replacing the old one in place and inheriting its domains;
every `romm.games` and `www.romm.games` URL 301s to the same path on
`channel3.games`. Redirecting rather than deleting keeps the support and privacy
URLs in existing App Store and TestFlight metadata working.

**Persisted storage keys.** `romm.server.origin`, `romm.install.identifier`,
`romm.device.credentials` and `romm.play-sessions.pending` are now `channel3.*`
and collected in a `StorageKey` enum in `Channel3/App/ServerConnectionCoordinator.swift`.
These are storage addresses, not cosmetic strings, so renaming them orphans
whatever is stored under the old name — it was free here **only** because the
bundle identifier change had already given every install a fresh container and a
fresh Keychain service (`games.channel3.atv`), so nothing was stored under the old
keys for anyone. The maintainer confirmed on September 15, 2026 that losing a
saved server address is acceptable for the move to the new app. There is no second
free rename: `BrandIdentityTests` now pins the keys, asserts they are distinct,
and fails if any drifts back to a former name. The twelve `romm-*` SwiftUI
accessibility identifiers were renamed to `channel3-*` in lockstep with the UI
tests that query them.

`tools/make_screenshots.sh` in the website repo seeds the saved server address
through this key, and was updated with it.

**Verified September 15, 2026:** `channel3.games` serves `/`, `/support/` and
`/privacy/` (200) with a working 404 and no occurrence of the old name or domain
in any page; `www.channel3.games` 301s to the apex preserving path and query;
`romm.games`, `www.romm.games` and `romm.games/img/*` 301 to `channel3.games`
with the icon path returning an empty body rather than the isotipo; and the
13 Worker unit tests pass.

**Still open:** Email Routing for `support@channel3.games` is not configured in
the zone, so the address the site and the legal package both advertise does not
yet deliver. The Aptabase app is still named `romm5-web` in that dashboard (the
key `A-US-1027083655` is unchanged and working). `channel3.games/source` and
`channel3.games/legal/report`, which the legal package commits to, do not exist —
both drafts are marked not-yet-published pending counsel and an undecided AGPL
source-delivery route.

## Where the prototype is today

### Distribution preparation — build 37

Version **1.0 (37)** uploaded successfully to TestFlight on September 14, 2026 at
20:24 EDT, from committed revision
`dd819f16b082456b85092be4c79e672225804f37`. Xcode reported `Upload succeeded` and
`EXPORT SUCCEEDED`, with no missing-dSYM, `Upload Symbols Failed`, or other
warnings in the export log. Apple processing had begun; tester availability has
not been independently confirmed.

The archive passed both dSYM gates — `Scripts/test-core-dsym-pipeline.sh`, and
`Scripts/verify-core-dsyms.sh` against `.build/cores` (24 cores) and against the
archive (24 cores plus the app). `Scripts/archive-inventory.py` reported bundle
`games.channel3.atv` 1.0 (37), 24 validly signed core frameworks matching the
allowlist exactly, the five removed cores absent, and source provenance pinned to
the release commit. Archive and export logs plus the inventory are retained under
`.build/releases/build-37/` (ignored by Git); the archive itself is at
`/tmp/channel3-archive/Channel3.xcarchive`.

Build 37 carries this release's typed-address fix **and** the build-36 RomM 5.2
capability work, which was prepared and committed but never uploaded.

`.build/ExportOptions.plist` does **not** set `testFlightInternalTestingOnly`, so
this upload is not restricted to internal testers. That is the maintainer's
standing decision; the external gates in
[`app-store-release-gates.md`](app-store-release-gates.md) and
[`app-store-license-review.md`](app-store-license-review.md) are otherwise
unchanged and still open.

### Distribution preparation — build 35

Owner follow-up: retain private repository visibility pending history review;
use support@channel3.games for support, privacy, and security. The maintainer reports
RomM permission on Discord; the message and scope are still to be retained.
Aptabase's published policy states up to five years of retention, so the reported
six-month account setting remains unverified and the disclosure uses the provider's
published terms.

Version **1.0 (35)** uploaded successfully to **internal TestFlight only** on
September 13, 2026 at 13:04 EDT, from committed revision
`e99828c4b49a3e04f9330914097087b6f0a347d5`. Xcode reported `Upload succeeded` and
`EXPORT SUCCEEDED`, with no missing-dSYM or upload warnings. Apple processing
had begun; tester availability has not been independently confirmed.
`testFlightInternalTestingOnly=true` prevents external/App Store use of this upload.
The archive passed all 25 dSYM checks, code-signature verification, the exact
24-framework allowlist, and legal hashes. The sole archive warning was skipped
AppIntents metadata because the app does not depend on AppIntents.framework.

Release evidence:

- [Private draft source release](https://github.com/brandon-dacrib/channel3/releases)
  stages tag `tvos-1.0-build.35`; it is not public or published.
- Source archive: `channel3-source-tvos-1.0-build.35-e99828c.tar.gz`;
  SHA-256 `5d9917d3a5fc3358b6db1a2482695ef3fb290c623087859c6b9fbb7ce9ccd932`.
  Extraction verified the root commit, all 25 recursive submodules, clean state,
  three release tests, and the symbol-pipeline regression.
- Source, manifest, signed-app inventory, and logs are retained locally under
  `.build/releases/build-35/` (ignored by Git). The signed archive is retained in
  `~/Library/Developer/Xcode/Archives/2026-09-13/Channel3-1.0-35-e99828c.xcarchive`.
- [Targeted Xcode 16.4 DOSBox CI](https://github.com/brandon-dacrib/channel3/actions/runs/34770084932)
  passed. The [full clean CI run](https://github.com/brandon-dacrib/channel3/actions/runs/34770084927)
  is still running at this release record; fresh-clone qualification is not yet claimed.

Privacy & Legal is now reachable from Settings and server setup, with offline
license/provenance/manifest browsing and a visible analytics switch. Analytics
requires explicit consent, including on upgrade from the former default-on key;
unknown platform metadata is reduced to `other`. The bundled disclosure accurately
distinguishes new-event suppression from already queued events and Keychain removal
from app deletion. The public policy URL and account-specific retention verification
are still pending; the support/privacy address is support@channel3.games.

All 24 core manifests now ship, including FCEUmm. The bundle gains Aptabase's full
MIT terms and miniz notices for Gearsystem/Gearcoleco; checksum paths are portable.
Contributor/security guidance and release-payload CI checks prepare the repository
for publication. Root history secret scanning passed after excluding one confirmed
synthetic test constant. Shared tests (58 XCTest + 21 Swift Testing), build-number
regressions, three legal-payload/export tests, and all 24 device dSYM pairs passed.
Anonymous retrieval checks passed for all 26 core/nested/SDK source revisions.
Source export now includes Aptabase and shallow Git snapshots so pinned-revision
build checks work after extraction, without copying local Git configuration.
The signed tvOS simulator suite passed 65 tests (one opt-in live test skipped);
the final seven privacy/legal tests and the Siri Remote pre-pairing legal-reader
UI test passed separately after encoding and accessibility fixes. Existing
ROMPreparationTests actor-isolation warnings and the no-AppIntents metadata
warning remain; no new app compilation warnings were introduced.
The first remote CI run confirmed an inherited missing-ripgrep failure from
build 34. CI now installs ripgrep and checks script prerequisites before building.
The next CI failure isolated invalid DOSBox `Serialize<anonymous struct>` symbol
index entries on Xcode 16.4, despite matching UUIDs. DOSBox dSYM generation now
disables debug-type uniquing (`dsymutil --no-odr`); executable code and full DWARF
verification are unchanged. The targeted CI run passed; full clean-run qualification
remains pending as recorded above.

See [`distribution-readiness.md`](distribution-readiness.md) for publication and
distribution blockers, including exact-source publication and final rebuild, branding,
licensing, public privacy details, and physical hardware qualification. Build 35
is uploaded for internal TestFlight qualification only. The repository remains
private, and no public release or external distribution gate has been cleared.

The repository contains runnable Apple TV and iOS/iPadOS SwiftUI targets plus a shared
Swift package (`Packages/Channel3Shared`) for domain and emulator code. The prototype has
proved the basic on-device path for source-built libretro cores: RomM-provided content,
video frames, controller input, and audio submission.

### Optional RomM 5.2 capabilities (September 13, 2026)

RomM 5.2 added endpoints this app can use, and RomM publishes no API version to
route on — [rommapp/romm#4169](https://github.com/rommapp/romm/issues/4169) is open
and unassigned. The heartbeat's `SYSTEM.VERSION` release string is therefore the
whole signal, and the app now reads it properly instead of discarding everything
but the major component.

`RomMServerVersion` parses that string, `RomMServerCapability` names the first
release that shipped each feature, and `RomMHeartbeat.supports(_:)` is the only
gate. Nothing gated is required: every path keeps its pre-5.2 behaviour as the
fallback, and a version the app cannot read (`latest`, an empty string) supports
nothing rather than being probed.

Probing instead of gating was tested and rejected. RomM 5.1 answers
`GET /roms/random` with **422, not 404**, because `random` falls through to
`/roms/{rom_id}` and fails integer validation — a status that says nothing about
whether the route exists. An `api_version` accepted upstream would also first
appear in 5.3 or later, so a 5.2 server would never report one; detecting 5.2
will always mean reading the release string.

Two capabilities are wired:

- **Surprise Me** (`GET /roms/random`). A Home row that picks one game at random
  from the whole library. The endpoint has no `with_files` parameter and answers
  with RomM's light schema, so the pick arrives with no file records and cannot be
  launched as-is; the chosen id is re-read through `GET /roms/{id}`, whose detailed
  schema carries them. An empty library answers HTTP 200 with a literal `null`,
  which is a result rather than an error. The row is absent entirely on 5.1.
- **Skipping the match count** (`GET /roms?with_total=false`). The background
  search-index crawl walks the whole library, so the COUNT query behind every page
  is pure overhead; the loop has always terminated on a short page. `with_total` is
  sent only when skipping the count, so a pre-5.2 server is never handed a
  parameter it does not know.

`RomMGamePage.total` is now `Int?`, matching the nullable `total` RomM 5.2
introduced. It was previously a non-optional `Int`, which would have failed to
decode any response with the count skipped — latent today only because the app
never asked for one.

**Not verified against a 5.2 server.** The paired test server runs 5.1.0, so the
5.2 request/response contract here was read from the RomM 5.2.0 sources rather
than exercised. What is verified is the gate: on 5.1 the app sends exactly the
requests it sent before, and shows no Surprise Me row.

### Server addresses typed without a scheme (September 14, 2026)

A server entered as `192.168.7.243:8090` used to be assumed to be HTTPS and
failed with "Could not reach the server: A TLS error caused the secure
connection to fail" — a message that named neither the address nor the one
change that would fix it. Plain HTTP was always supported; it just had to be
typed.

`ServerOrigin.candidates(for:)` now turns a typed address into an ordered list
of origins, and **Test Connection** probes them concurrently, keeping the
highest-priority one that answers:

- An explicit `http://` or `https://` is honoured exactly. The app never
  silently upgrades or downgrades a scheme the user chose.
- Without a scheme, both are tried. Plain HTTP comes first for an address that
  looks like it is on the local network — an IP literal, `localhost`, a
  single-label host, or a `.local`/`.lan`/`.home`/`.internal`/`.home.arpa`
  name — and HTTPS first for anything that looks like a public name, which
  keeps a bearer token off plaintext for a server that has real TLS.
- A bare local host with no port also probes `:8080`, the port RomM's own
  container publishes.
- The scheme that answered is what gets persisted and shown in the field, so
  the resolution happens once rather than on every launch.

Connection failures are now classified rather than passed through from
`URLError`. Each message names the address back and says what to change: a TLS
failure on an HTTPS attempt suggests entering the address as `http://…`, a
refused connection points at the port, an unresolved name points at the
spelling, and an ATS-blocked plaintext attempt says so instead of reporting a
generic network error. When both schemes were probed, the TLS message drops the
"enter it as http://" advice, because http was already tried. Among failed
candidates the app reports the most informative one: a host that answered but
is not RomM, or is RomM 4, outranks a connection that never opened.

**Verified:** 83 shared package tests (11 `ServerOriginTests`, 43
`RomMServerClientTests`) including candidate ordering for local, public, and
explicitly-schemed addresses and the exact text of each connection-failure
message; a tvOS simulator UI test that seeds `192.168.7.243:8090` against a
plaintext-only stub server, presses Test Connection, and asserts the screen
reaches "Connected to RomM 5.0.0" with the field rewritten to
`http://192.168.7.243:8090`; the existing empty-address and automatic-discovery
UI tests still pass, confirming the new hint line under the address field did
not disturb focus order. Not exercised against a real HTTP-only RomM install on
hardware.

### Implemented

- Focusable tvOS library prototype that launches RomM library content through bundled
  libretro cores.
- Layered tvOS app icon using the established RomM mark, with small and large Apple TV
  icon stacks verified on the simulator Home screen and under focus.
- RomM server setup screen with persistent normalized origins, scheme-probing URL
  handling (an address typed without `http://` or `https://` tries both, local-looking
  addresses plaintext-first), local-network permission text, and connection errors that
  name the address and the fix.
- Automatic local discovery when no server is saved. The app probes `romm.local` and
  the local-DNS hostname `romm` over HTTPS, HTTP, and port 8080 with short bounded
  requests, then retains manual entry and a Find Automatically retry action.
- Discovery reads the current system DNS search-domain list supplied by DHCP and
  expands the single-label host `romm` into fully qualified candidates before trying
  the generic fallbacks. On the current LAN this yields `romm.dacrib.net`, preserving
  correct TLS hostname validation without embedding that domain in the app.
  See [`server-discovery.md`](server-discovery.md) for the complete algorithm, observed
  reverse-proxy/TLS behavior, verification procedure, and troubleshooting guidance.
- Open RomM 5 `/api/heartbeat` validation with tolerant response decoding. Only a
  successfully verified RomM 5.x origin is saved before pairing can begin. The
  reported release is also parsed into `RomMServerVersion` and used to gate optional
  RomM 5.2 capabilities, which always degrade to the pre-5.2 path.
- A Home "Surprise Me" row against RomM 5.2 and newer, picking one game at random
  from the library and opening its detail screen. Absent on older servers.
- RomM 5 device authorization using `/api/auth/device/init` and `/api/auth/device/token`,
  including a tvOS QR/short-code screen, server-controlled polling cadence, expiry,
  pending/slow-down/denied handling, restart/cancel actions, and automatic transition
  into the library after approval.
- A stable client install identifier and approved device credentials stored in Keychain.
  Feature views receive only session/capability state and never receive the bearer token.
- A native ten-foot library interface with a focus-driven Home, Platforms, Collections,
  Search, and Settings sidebar. Home loads Continue Playing, Recently Added, Favorites,
  Platforms, and Collections independently; platform and collection tiles open bounded
  game grids.
- Search answers keystrokes from an on-device index of the library's metadata, built
  in the background after the library loads (paged at 500 rows, capped at 6,000 games,
  case-folded off the main actor). Matches rank title-prefix above word-start above
  substring above file-name-only, so the title being typed surfaces first. Until the
  index is ready — and for libraries past the cap — the screen falls back to RomM's
  `search_term` query, which now answers repeated terms from an LRU cache with no
  request at all and shows the closest cached prefix narrowed locally while the
  request is in flight (180 ms debounce, immediate on submit, stale responses
  discarded by term). The index and cache are dropped on library refresh and unpair.
- The search field sits outside the scrolling results deliberately. It previously
  shared a `LazyVStack` with them, so each arriving result relaid out and
  re-identified the field underneath the tvOS keyboard, dropping focus and dismissing
  the keyboard after a letter or two — search was effectively unusable on device.
  The results area also no longer blanks between keystrokes, and never reads
  "no results" while a request is still outstanding.
- Cover art is decoded at the size it is drawn (440 px for grid and shelf cards,
  720 px for detail art), decoded off the main actor, and de-duplicated across
  concurrent requests for the same image, so a full page of search results no longer
  decodes at detail resolution on the thread driving focus or evicts itself from the
  cache mid-scroll.
- Home features the most recently played game; when no play history exists, it falls
  back to the newest game by descending RomM game ID. Hero lettering is explicitly
  white over its dark artwork gradient for reliable contrast. A successful emulator
  launch updates RomM's per-user `last_played` property and immediately promotes that
  game on Apple TV; each selected platform also features its own most recently played
  game above the complete platform grid.
- Gameplay exit queues a complete RomM play session with wall-clock start/end and
  active-play duration. Background time and the save-state resume prompt are excluded;
  offline sessions remain in local preferences and retry after reconnecting.
- Battery SRAM uses RomM's device-wide `/api/sync/negotiate` workflow and a stable
  `autosave` slot. The client inventories every local autosave, hashes its contents,
  confirms downloads, completes sync sessions, and keeps both an on-device conflict
  backup and a server-side archival copy before resolving simultaneous changes.
- Battery saves and manual save states include a compressed gameplay-frame screenshot
  when one is available, giving RomM visual resume artwork without sending anything
  outside the user's own server.
- Long-pressing a game exposes explicit user actions for the collection-backed
  Favorites list, Now Playing, Backlog, RomM completion status, and removing a title
  from Continue Playing. No completion state is inferred from play time.
- Authenticated RomM cover-art loading with an in-memory image cache and permission-aware
  empty/error states. Pairing requests the narrow read/write scopes required for library
  browsing, play history, and save/state synchronization.
- Platform tiles use RomM's built-in `/assets/platforms` catalogue, resolving
  `fs_slug` before `slug` and falling back to `url_logo` or RomM's default icon.
  The transparent system/controller artwork is aspect-fit in a vertical card, and
  every platform display name is constrained to one line.
- Zipped library files are expanded before launch. RomM serves whatever was uploaded,
  and libretro cores have no unarchiver, so a `.zip` previously reached the core as raw
  archive bytes and failed with "the bundled core rejected this ROM". The app now
  detects the archive by magic bytes and expands the playable entry with a bounded,
  streaming ZIP reader in `Channel3Domain` (stored and DEFLATE entries, CRC-verified,
  path traversal/symlink/decompression-bomb defenses, no partial file published).
  The entry is chosen using the selected core's declared content extensions, and a
  `.cue`/`.m3u` descriptor brings its companion tracks with it. Cores whose content
  *is* an archive — MAME 2003/2003-Plus, FinalBurn Neo, DOSBox Pure — receive the zip
  untouched. 7-Zip and RAR files are reported as unsupported instead of failing
  cryptically.
- Shared `EmulatorKit` libretro host, including frame rendering, input polling, and
  audio-frame submission.
- Gambatte, bsnes, BlastEm, and Gearsystem source integrations, with their notices recorded in
  [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md).
- Source-built tvOS cores for the EmulatorJS platforms the software-rendered frontend
  can host (July 16, 2026 expansion, revised the same day): mGBA, PUAE, Stella 2014,
  Atari800, ProSystem, Virtual Jaguar, Handy, VICE x64sc, Gearcoleco, PrBoom,
  DOSBox Pure, melonDS, PCSX-ReARMed, and the Beetle
  NGP/PC-FX/PCE-Fast/Saturn/VB/WonderSwan cores, joining Gambatte, bsnes,
  BlastEm, Gearsystem, and FCEUmm (24 bundled cores total). Each comes from a pinned `Vendor/` submodule built
  by the table-driven `Scripts/build-libretro-cores.sh`, is embedded as an app
  framework, and is described by a `LibretroCores/*-core.json` manifest.
- Deliberately unsupported platforms (each shows the explicit missing-core message):
  Nintendo 64 and PSP, whose cores need OpenGL/Vulkan hardware rendering the
  CGImage-based frontend cannot host; and 3DO (Opera), Arcade (MAME 2003-Plus), and
  Sega CD/32X (PicoDrive), whose cores were built and qualified but then dropped over
  unresolved non-commercial license terms — see the evaluation record in
  [`license.md`](license.md). Snes9x and Genesis Plus GX were also removed from every
  build/embed/runtime path; bsnes, BlastEm, and Gearsystem replace their supported systems.
  The per-platform matrix, with RomM's slugs and the reason behind each unsupported
  platform, is [`platform-support.md`](platform-support.md).
- Platforms whose core needs firmware (ColecoVision, Sega Saturn, PC-FX) play when the
  user has uploaded the BIOS to RomM — the launch path stages it from the server
  (build 44) — and are hidden from the library otherwise (build 43).
  See the core verification tiers below for what each core actually needs, and note
  that bundling a core proves far less than the platform list implies.
- The libretro host now registers the single-sample audio callback (forwarding into
  the batch buffer) and advertises frame-dupe support, both required by several of
  the newly bundled cores.
- An app-hosted `Channel3Tests` smoke test that dynamically loads every bundled core
  in the Apple TV simulator, verifies the libretro API version, registers callbacks,
  and runs `retro_init`/`retro_deinit` per core.
- An iOS/iPadOS target that shares the domain/API/emulator packages with tvOS and embeds
  the iOS Gambatte framework. Its library and gameplay UI are intentionally still a
  small shell pending shared feature extraction from the tvOS prototype.
- RomM isotipo app asset with AGPL-3.0-only licensing and provenance recorded in the
  root license and third-party notice files.
- A ten-foot controller settings UI with connection status, an explained raw-input
  inspector, and a button-mapping section that assigns each emulator face/shoulder
  button (A, B, X, Y, L, R) to a physical control, with a reset-to-defaults action.
  Gameplay also supports adjustable two-button shortcuts for exit, creating a
  persistent save point, and loading that save point; shortcut buttons are suppressed
  from the core while their chord is held, following each button's current mapping.
- An in-gameplay pause overlay. The Apple TV remote's Menu button pauses a running
  game and shows Resume, Reset (with a destructive confirmation), and Exit; pressing
  Menu again resumes. While paused, emulation frames stop advancing and active-play
  time does not accumulate, and input is handed back to the focus engine so the overlay
  is navigable by the remote or a gamepad. The gamepad B button still never leaves the
  app — only Exit (or the exit chord) ends gameplay. Menu still backs out to the library
  during loading and the resume prompt, before the core is running.
- tvOS input ownership routing through a root `GCEventViewController`: gameplay uses
  direct Game Controller input, while library/settings use normal tvOS focus routing.
- The Apple TV remote remains the intended back/exit path during gameplay; gamepad B
  is routed to the emulator rather than used as app navigation. A configurable
  gamepad chord can also exit gameplay.
- Anonymous, privacy-first usage analytics (Aptabase, US region) in the tvOS app only.
  It reports which bundled cores/platforms run, launch outcomes, and the tvOS/app
  version — never library contents, game titles, server addresses, credentials, or
  identifiers. Sharing defaults on and can be turned off in Settings → Privacy. See
  [`analytics.md`](analytics.md).

### Controller debugging result

The original prototype created a separate `ControllerInputProvider` on several
screens. `GCExtendedGamepad.valueChangedHandler` is a single handler, so these screen
instances could overwrite one another and make the input inspector appear silent.

The app now owns one `ControllerInputProvider` for its full process lifetime and
injects it into library, settings, and game views. This is the correct ownership model
for both simulator and real Apple TV use.

The 8BitDo controller's Start control has been observed as the Game Controller `Menu`
element. Its Select/Share-side control does not reliably produce a raw callback in the
simulator, where macOS can consume it for screen recording. Start and Select both work
on a real Apple TV, so this is treated as simulator-only host behavior rather than a
hardware or app-level mapping defect.

## Core verification tiers

Bundling a core is not the same as qualifying it, and until now the two were
recorded as if they were. This table is the authority on what has actually been
proved; keep it current whenever a core is exercised or a submodule is bumped.

**Tier 1 — verified against real ROM content on the paired Apple TV 4K** (build 27,
July 22, 2026): BlastEm, bsnes, FCEUmm, Gambatte, Gearsystem, Beetle PCE Fast, mGBA,
Stella 2014. Each loaded a real game from the paired RomM server and rendered frames.

**Tier 2 — init-only.** Every remaining bundled core has passed
`testEveryBundledCoreLoadsAndInitializes` (dynamic load, symbol resolution, callback
registration, `retro_init`/`retro_deinit`) and nothing more. **This does not prove a
game renders.** VICE x64sc (Commodore 64), PUAE, Atari800, ProSystem, Virtual Jaguar,
Handy, PrBoom, DOSBox Pure, melonDS, PCSX-ReARMed, Beetle NGP/VB/WonderSwan sit here.

**Tier 3 — cannot work as shipped (firmware Channel 3 does not distribute).** These cores
build, load, and initialize, but cannot boot a game without console BIOS files that the
app neither ships nor lets the user supply. They are now blocked before launch by
`PlatformSupport.requiresBIOS`, sourced from `BundledLibretroCore.requiredBIOSFileNames`:

| Core | Platform | Files it looks for | Behaviour when missing |
| --- | --- | --- | --- |
| Gearcoleco | ColecoVision | `colecovision.rom`, `coleco.rom` | Logs "BIOS not found" and **keeps running** — reaches the user as a black screen |
| Beetle Saturn | Sega Saturn | `sega_101.bin`, `mpr-17933.bin` | Cannot boot |
| Beetle PC-FX | PC-FX | `pcfx.rom` | Cannot boot |

Cores with a built-in replacement stay playable and are deliberately *not* blocked:
PCSX-ReARMed uses its HLE BIOS, melonDS its bundled FreeBIOS, PUAE the embedded AROS
Kickstart, and VICE embeds the C64 KERNAL/BASIC/chargen (`USE_EMBEDDED` in the pinned
submodule). Their game compatibility is reduced, which belongs in user-facing copy
rather than a launch block.

## Verification performed

### Firmware from RomM, build 44 (September 16, 2026)

- `swift test --package-path Packages/Channel3Shared`: 90 XCTest and 32 Swift
  Testing tests pass, including the new
  `testDecodesUploadedFirmwareFromThePlatformPayload`,
  `testDownloadsFirmwareFromRomMsContentEndpoint` (escaped single path
  component, bearer header), and the `firmware.read` scope assertion.
- tvOS simulator Debug build succeeds; `Channel3Tests` `BundledCoreSmokeTests`,
  `ROMPreparationTests`, `ROMDetailSelectionTests`, `LibrarySearchTests`, and
  `AnalyticsPrivacyTests` pass, including the new
  `testBIOSPlatformIsPlayableWhenRomMHoldsTheFirmware` (Saturn, ColecoVision,
  PC-FX; a missing-from-disk row and an unrelated upload do not count) and
  `testGamesOnBIOSPlatformsAreShownOnceRomMHoldsTheFirmware`.
- **Not verified against real content.** The paired server holds no firmware
  and no Saturn, PC-FX, or ColecoVision ROM, so the download-and-boot path has
  not run end to end. Uploading a BIOS and one game to RomM, then launching on
  the Apple TV, is the qualification step. Existing test devices must re-pair
  to obtain `firmware.read`.

### Library hides unplayable systems, build 43 (September 16, 2026)

- tvOS simulator Debug build succeeds; `Channel3Tests` `BundledCoreSmokeTests`,
  `ROMPreparationTests`, `ROMDetailSelectionTests`, `LibrarySearchTests`,
  `BrandIdentityTests`, and `GameplayPauseStateTests` pass (61 tests), including the new
  `testLibraryHidesEveryPlatformThisBuildCannotPlay` (a mixed list of `gb`,
  `sega32`, `colecovision`, `scummvm`, `atari7800`, `n64` filters to `gb` and
  `atari7800` against the app bundle, and to nothing against the core-less test
  bundle) and `testLibraryHidesGamesFromPlatformsItCannotPlay`.
- Not verified on hardware: the filtered shelves on a real Apple TV against the
  live server, and Surprise Me with the platform-ID restriction (the paired
  server is RomM 5.2, which supports it).

### Platform-slug resolver re-derived from RomM, build 42 (September 16, 2026)

- RomM's `_EJS_CORES_MAP` (`frontend/src/utils/index.ts` on `master`,
  September 16, 2026) was diffed against `bundledCore(forRomMPlatformSlug:)`.
  Before the fix, 49 of RomM's 78 catalogue slugs resolved to nothing,
  including the five whose cores are bundled; after it, every slug whose core
  ships resolves to that core and the remainder are the documented decisions
  in `platform-support.md`.
- tvOS simulator Debug build succeeds; `Channel3Tests` `BundledCoreSmokeTests`
  and `ROMPreparationTests` pass, including the rewritten
  `testCurrentRomMShortPlatformSlugsMapToBundledCores` (57 slug rows) and the
  new `testPreviouslyHiddenBundledCoresArePlayableUnderRomMSlugs`,
  `testDeliberatelyUnsupportedPlatformsNameTheirCore`, and
  `testFirmwareVariantAndUncataloguedPlatformsStayUnmapped`.
- Not verified: no Atari 7800, 5200, Jaguar, Lynx, or Virtual Boy game exists
  on the paired server (see the coverage gap in `on-device-testing.md`), so
  these five stay Tier 2 — they now launch, but no real title has rendered.

### TurboGrafx-16 bezel tolerance, build 41 (September 16, 2026)

- `swift test --package-path Packages/Channel3Shared`: 88 XCTest and 32 Swift
  Testing tests pass, including the new
  `aCallerMayWidenTheToleranceForACoreThatDeclaresANarrowPicture`.
- tvOS simulator Debug build succeeds; `Channel3Tests` `BrandIdentityTests`,
  `LibrarySearchTests`, `GameplayPauseStateTests`, and `ROMPreparationTests`
  pass (32 tests).
- **On the Apple TV 4K (3rd generation) simulator, paired to the live server,**
  one title per platform with a scraped bezel: *Blinky Goes Up* (Atari 2600),
  *Into the Blue* (Game Boy, the straight 10:9 window), *Dr. Mario* (NES),
  *ActRaiser* (SNES), *Golden Axe II* (Genesis), *1943 Kai* (TurboGrafx-16,
  after this change), and *Resident Evil: Survivor* (PlayStation, after a
  six-minute disc download) all fill their windows edge to edge. That is every
  platform on the server with a scraped bezel.
- Pre-archive gates: `Scripts/verify-core-dsyms.sh --artifacts .build/cores`
  reports 24 matching core dSYMs; `Scripts/test-core-dsym-pipeline.sh` passes.

### Bezel window fit, build 40 (September 16, 2026)

- `swift test --package-path Packages/Channel3Shared`: 88 XCTest and 31 Swift
  Testing tests pass, including the eight new `BezelWindowTests` (detection on
  synthetic rounded-window bezels, the no-alpha / all-window / no-window
  refusals, the stretch-within-tolerance and fit-outside-tolerance rules, the
  BlastEm declared-versus-pixel case, and an off-centre bezel) and
  `sessionReportsTheCoresDeclaredDisplayAspectRatio` against the fixture core.
- tvOS simulator Debug build succeeds; `Channel3Tests` `BrandIdentityTests`,
  `LibrarySearchTests`, `GameplayPauseStateTests`, and `ROMPreparationTests`
  pass (32 tests).
- Real bezel geometry measured in a browser from the server's resources tree,
  one title per platform that had one (Atari 2600, Game Boy, NES, PlayStation,
  Genesis ×2, SNES, TurboGrafx-16): the table in
  [`romm-scraped-media.md`](romm-scraped-media.md) §3.
- **On the Apple TV 4K (3rd generation) simulator, paired to the live server:**
  *Dr. Mario* (NES, FCEUmm, declared 4:3) now fills the CRT window edge to edge
  with its corners rounded by the bezel, where build 39 showed a narrow rectangle
  with black either side; *Golden Axe II* (Genesis, BlastEm) fills the same window
  with its full 320 px width visible, where build 39 hid the edges under the
  pillars. Screenshots inspected at the corners: no black slivers between
  picture and frame.
- Pre-archive gates: `Scripts/verify-core-dsyms.sh --artifacts .build/cores`
  reports 24 matching core dSYMs; `Scripts/test-core-dsym-pipeline.sh` passes.

**Not verified:** a Game Boy bezel in play (the library's GB titles with bezels
were not launched; the 10:9 window is covered by the geometry tests only), and
the real Apple TV, where the bezel decode and scan share the device's memory
with the core — the scan is a 480×270 RGBA draw, so this is not expected to bite.

### Scraped media — bezels, video previews, screens, build 39 (September 16, 2026)

Verified on this machine with Xcode 26.6 against the live server
`https://romm.dacrib.net` (RomM 5.2.0), which had just been rescanned with the
widened `scan.media` list (335 of 400 titles carry a clip, 316 a bezel):

- `swift test --package-path Packages/Channel3Shared --filter Channel3APITests` —
  passes, including the five new `RomMGameMediaTests`.
- tvOS simulator Debug build succeeds; `Channel3Tests` `BrandIdentityTests`,
  `LibrarySearchTests`, `GameplayPauseStateTests`, and `ROMPreparationTests` pass
  (32 tests). The first run caught that the storage key `channel3.artwork.bezels`
  tripped the former-product-name check, which is why the key is
  `channel3.artwork.game-frames`.
- **On the Apple TV 4K (3rd generation) simulator, paired to the live server and
  driven by keyboard:**
  - Featured hero: focus rests on *Contra III: The Alien Wars*, and after the
    one-second delay its gameplay clip fades in over the cover, under the title
    gradient. Before the fix to the readiness signal nothing appeared: the first
    implementation watched the template `AVPlayerItem.status`, which the looper
    never plays, then `timeControlStatus`, which turns to `.playing` before the
    layer has a frame. `AVPlayerLayer.isReadyForDisplay` is what works.
  - Shelf card: *1943: The Battle of Midway* plays its clip aspect-filled inside
    the 3:4 card while focused; neighbouring cards stay on their covers. The
    unplayable *Palette-Tech* card next to it shows no preview.
  - Detail screen: title screen plus one screenshot render as a 4:3 strip under
    the summary.
  - Gameplay: Contra III boots in bsnes and the ScreenScraper bezel frames the
    picture edge to edge with the game exactly inside its window; the black
    pre-boot frame and the running game both sit correctly in it.
- Pre-archive gates: `Scripts/verify-core-dsyms.sh --artifacts .build/cores`
  reports 24 matching core dSYMs; `Scripts/test-core-dsym-pipeline.sh` passes.

**Not verified:** anything the simulator cannot prove
([`tvos-ui-learnings.md`](tvos-ui-learnings.md) §6) — that a fast Siri Remote
swipe across a shelf stays smooth with the one-second video debounce, and audio
session behaviour with a muted clip while the emulator's audio unit is idle.
Both need a living-room pass on the paired Apple TV.

### Optional RomM 5.2 capabilities, build 36 (September 13, 2026)

Automated, all passing:

- Shared package: **71 XCTest** (13 new in `RomMServerCapabilityTests`) and **21
  Swift Testing**. The new cases pin version parsing (`5.1.0`, `v5.2.0`, `5.2`,
  `5.2.0.dev0`, `5.2.0-rc.1`, and the non-numeric tags that must fail), component
  ordering (`5.2 < 5.10`, not the lexical answer), that every capability is
  withheld from 5.1 and from an unreadable version, that `with_total` is omitted
  by default and sent only when skipping the count, that a null `total` decodes,
  that an empty random scope reads as nil, and that the detailed record supplies
  the files a random pick lacks.
- tvOS simulator Debug build (Apple TV 4K 3rd generation): `** BUILD SUCCEEDED **`.
  The only warnings were the two already expected here — skipped AppIntents
  metadata (no AppIntents.framework dependency) and the `Embed Bundled Libretro
  Cores` dependency-analysis note.
- tvOS app suite: **41 tests, 0 failures** (`LibrarySearchTests`,
  `ROMPreparationTests`, `AnalyticsPrivacyTests`, `GameplayPauseStateTests`,
  `CueSheetSynthesisTests`).

Against the live paired server (`romm.dacrib.net`, RomM **5.1.0**):

- `/api/heartbeat` reports `SYSTEM.VERSION` `5.1.0`, and the 5.2-only
  `METADATA_SOURCES.SS_DEV_CREDENTIALS_SET` field is absent — so the gate closes,
  and a 5.1 server receives exactly the requests it received before.
- `GET /api/roms/random` answers **422**, not 404. This is the measurement that
  rules out probing as an alternative to version gating: `random` falls through to
  `/roms/{rom_id}` and fails integer validation, so the status code says nothing
  about whether the route exists.

Not verified, and both must happen before this is claimed to work:

- **The 5.2 request/response contract itself.** No 5.2 server has been reachable
  during this change, so the endpoint behaviour was read from the RomM 5.2.0
  sources rather than exercised. Specifically unconfirmed: that a random pick
  really does arrive without `files` (the reason the coordinator makes a second
  request), that an empty library answers 200 with a literal `null`, and that
  `with_total=false` yields a null `total` that still decodes.
- **Focus behaviour of the Surprise Me row.** Per
  [`tvos-ui-learnings.md`](tvos-ui-learnings.md), the simulator cannot prove focus
  movement or how the row behaves under the Siri Remote. The row reserves its
  spinner's space and its subtitle's second line so a pick in flight or a failure
  message cannot move a focused control, but that is a design precaution, not a
  measurement.

### Legal package assembled for counsel (July 31, 2026)

Documentation only — no app code, project settings, or build number changed, so no
archive or TestFlight upload accompanies this change.

`docs/legal/` is now the current authority on licensing, privacy, brand, and App Store
submission: a [counsel brief](legal/counsel-brief.md), a build-33
[gap register](legal/compliance-gap-register.md) superseding the build-11 gates, an
[App Store submission pack](legal/app-store-submission-pack.md) covering every App Store
Connect field, [trademark](legal/trademark.md) permission and rebrand branches, and draft
[privacy policy](legal/privacy-policy.md), [EULA](legal/eula.md),
[source/notices page](legal/source-and-licenses.md), and
[rights-holder process](legal/rights-holder-contact.md). The July 17 reviews are
preserved as build-11 evidence with supersession banners.

Four findings postdate every earlier legal document:

- **The copyleft source obligation is live.** Builds 27, 28, 29, and 33 reached external
  TestFlight testers while `brandon-dacrib/channel3` is private, with no published source,
  written offer, or in-app notices. Earlier documents framed this as a future App Store
  problem.
- **A custom EULA cannot cure the Apple/GPL conflict.** Apple's Minimum Terms (Exhibit D
  to Schedule 2) *require* a custom EULA to grant a "non-transferable license" — the
  exact restriction at issue — and the standard EULA's open-source carve-out reaches
  only its reverse-engineering/modification clause, not transfer and redistribution.
- **No in-app legal surface exists.** `Scripts/embed-license-notices.sh` populates
  `Legal/` in the bundle, but nothing displays it and tvOS users cannot open bundle
  files, leaving both the copyleft notice duty and Guideline 5.1.1(i)'s in-app privacy
  policy requirement unmet.
- **Analytics default on with no consent prompt**, against Guideline 5.1.1(ii)'s
  requirement of consent "even if such data is considered to be anonymous."

Also recorded: Guideline 4.7.4's index-and-universal-links requirement may be
structurally unsatisfiable for private-server libraries; FCEUmm lacks a
`LibretroCores/*-core.json` manifest (the other 23 cores have one); and the pricing
decision is now paid up front at $14.99.

Verified: all 24 submodule pins and the 23 manifests cross-checked against the core
table in `legal/source-and-licenses.md` (24/24 rows match); every relative link in the
new and edited documents resolves; the analytics event set checked against
`Channel3/App/Analytics.swift`, which surfaced a fifth `core_error` reason
(`requires_bios`) missing from `analytics.md` — now corrected there and in the privacy
labels. Apple sources were retrieved July 31, 2026.

### Build 34 — tvOS search fixed and answered on-device (August 17, 2026)

Search was unusable on an Apple TV. The text field shared a `LazyVStack` with the
results inside one `ScrollView`, so every arriving result relaid out and re-identified
the field underneath the tvOS keyboard, dropping focus and dismissing the keyboard after
a letter or two; `.searching` also rendered `EmptyView`, blanking the grid on each
keystroke. The field now sits in a fixed header outside the scrolling results, the
spinner holds a constant-width slot, and the results area neither blanks between
keystrokes nor reads "no results" while a request is outstanding. Speed comes from the
on-device index, LRU term cache, local prefix narrowing, and the right-sized
off-main-actor artwork decode described in the library section above.

Pre-archive gates: `Scripts/test-core-dsym-pipeline.sh` PASS, and
`Scripts/verify-core-dsyms.sh --artifacts .build/cores` verified 24 matching core
dSYMs. Tests: 15 new `LibrarySearchTests` green on the Apple TV 4K simulator, covering
the planner's cache/narrowing/eviction rules and the index's ranking and limits. The
wider suites were not re-run for this build — the change is confined to the tvOS app's
search screen, coordinator, and artwork path.

The Release archive passed the archive dSYM gate (24 core dSYMs plus the app dSYM) and
uploaded to App Store Connect with no missing-dSYM or `Upload Symbols Failed` warning.
Commit `16f1aab`, recorded in the archive's `SOURCE_PROVENANCE.txt` along with all 25
submodule SHAs.

**Not yet hardware-verified.** The keyboard-focus fix is the actual defect repair and a
simulator cannot demonstrate it; confirm on the paired Apple TV 4K that typing several
characters keeps the keyboard up and the results track the query. Internal distribution
only so far — no external tester assignment has been made for this build.

Build-environment note: `xcodebuild` could not open the project from `~/Documents` in
this session (it hung indefinitely; the same command runs normally from `/tmp`). The
archive was therefore built from a detached `git worktree` at `/tmp/channel3-wt` checked
out at `16f1aab`, with all 25 submodules populated from the local object stores and
verified SHA-identical to the main checkout, so the embedded notices and provenance
match a normal build.

### Build 33 — core verification, C64, ColecoVision/Saturn/PC-FX, PlayStation (July 31, 2026)

Ships the four user-facing fixes from the core-verification work, all detailed in the
sections below: the Commodore 64 black screen (host core-option plumbing), the
firmware-blocked platforms now refusing before launch instead of black-screening, and
the two PlayStation launch faults (missing cue sheet, and staging paths overflowing
PCSX-ReARMed's 256-byte buffer).

Pre-archive gates: `Scripts/test-core-dsym-pipeline.sh` PASS, and
`Scripts/verify-core-dsyms.sh --artifacts .build/cores` verified 24 matching core
dSYMs. Tests green — 58 shared-package (3 XCTest suites plus 2 Swift Testing suites),
48 tvOS app tests on the Apple TV 4K simulator, and 14/14 of the bundled-core smoke
suite on the paired Apple TV 4K hardware.

The Release archive passed the archive dSYM gate (24 core dSYMs plus the app dSYM) and
uploaded to App Store Connect with no missing-dSYM or `Upload Symbols Failed` warning.

**Distributed to both groups and live.** Build 33 is attached to `Channel 3 Internal`
(1 tester) and `external testers` (8 testers) with the tester notes above, and reports
STATUS **Testing** — it skipped Beta App Review, as a build sharing the already-approved
1.0 marketing version does. This is another external distribution crossing the
`docs/app-store-release-gates.md` STOP-SHIP gate at the maintainer's direction; the
three unresolved items behind that gate (the GPL/AGPL combined-work question, no durable
public exact-source URL, no written RomM trademark/isotipo grant) are unchanged.
`MARKETING_VERSION` stayed 1.0, which is exactly why the build went live immediately.

**Merged to `main` (July 31, 2026), after distribution rather than before.** The whole
build-33 release — the twelve commits on `core-verification-tiers` — shipped to internal
and external testers while `main` still pointed at build 32, and was fast-forwarded
(`6aa37be..2c2d89c`, 21 files, +1514/−47) only once the gap was noticed. Nothing was
lost, and the two older branches (`agent/expand-cores-and-fix-gameplay`,
`feat/hardware-rendered-cores`) were already fully contained in `main`. The process fix
is step 9 of `docs/release-workflow.md`: merging to `main` is now part of finishing a
release, not an afterthought.

### Core verification tiers and firmware gating (July 30, 2026)

A user report that Commodore 64 "black screens, with no core for it" turned out to be
half wrong and half a symptom of a real gap. The "no core" part is wrong: `vice_x64sc`
ships, RomM's slug is `c64`, and `bundledCore(forRomMPlatformSlug:)` maps it. But the
report exposed that only 8 of 24 cores had ever run real content, and that the
on-device suite **could not detect a black screen at all** — it asserted
`session.framesRendered > 0`, which a core rendering blank frames passes.

Changes:

- `ServerRomGameplayTests` now judges the *picture*, not the frame counter: it samples
  a grid from `LibretroSession.frame` and fails when every sample is identical.
- Frame budgets are per-core. A cartridge console is judged at 180 frames; machines
  that boot to a prompt and then autostart media (VICE, PUAE, Atari800, DOSBox Pure)
  get 1,200, because judging a C64 at 180 frames reports "blank" for a core that is
  still in KERNAL boot.
- A bundled, non-firmware-blocked core with **no matching ROM on the server is now a
  failure**, not a silent skip. That silence is exactly how VICE stayed unverified
  across five builds.
- `BundledLibretroCore.requiredBIOSFileNames`/`requiresExternalBIOS` and the new
  `PlatformSupport.requiresBIOS` case block ColecoVision, Saturn, and PC-FX before
  launch with "Needs BIOS files" instead of letting them black-screen. Each filename
  was read from the vendored core's own load path, and
  `testOnlyFirmwareBlockedCoresRequireExternalBIOS` fails if a submodule bump changes
  it. A `requires_bios` analytics category records the encounter.

Verified: `swift test --package-path Packages/Channel3Shared` passes (58 XCTest in 3
suites, 20 Swift Testing in 2 suites, 0 failures), and `BundledCoreSmokeTests` plus
`AnalyticsPrivacyTests` pass on the Apple TV 4K (3rd generation) simulator — 16 tests,
0 failures, including the three new firmware-gating tests.

**Outstanding:** the full-inventory on-device run against the paired RomM server has
not yet been performed with the new assertions, so tier 2 above is still unproved.

### PlayStation "the bundled core rejected this ROM": two causes, both fixed (July 31, 2026)

Reported from the app for Resident Evil - Survivor. Neither cause was a core defect,
and the obvious suspect — the core logging `No BIOS files found.` — was a red herring:
PCSX-ReARMed's HLE BIOS is fine, and PlayStation now runs with no firmware at all.

**1. A missing cue sheet.** A CD core is handed a *cue*, not a raw track: the cue
carries the track layout and sector mode. RomM serves whatever was uploaded, and this
title is stored as a lone `.bin` with no `.cue`, so the core had nothing it could
interpret. The launch path now reads the first sector, checks for the raw-sector sync
pattern (`00 FF*10 00`), takes the mode byte, and writes a single-track cue beside the
image. Verified against the reported disc: sync intact, mode byte `02` → `MODE2/2352`.
An existing cue always wins — it carries real track boundaries a synthesized sheet
cannot recover. Single-track only, so a multi-track rip that lost its cue plays its
data track without CD audio, which still beats refusing to launch.

**2. Paths longer than the core's buffer.** With the cue in place the core got as far
as reading the disc and then still failed. The cause was ours:

```
Could't open '/…/expanded-4590E4D2-B8F4-43C1-94C0-D' … No such file or directory
```

That path is truncated mid-UUID at exactly **255 characters**. PCSX-ReARMed defines
`MAXPATHLEN 256` and `strncpy`s into it, so a longer path is silently cut and the open
fails with file-not-found *for a file that exists*. libretro says nothing about path
length and cores disagree, so the app now budgets against the smallest known buffer
(`ServerConnectionCoordinator.maximumCorePathLength`): staging directories are short
(`<file-id>-x`, not `<file-id>-<full name>-expanded`), and a staged disc image whose
name would still overflow is shortened with a hash suffix to keep it unique. Only the
disposable staged copy is renamed; the library keeps the real name.

This class of bug is invisible to a smoke test and looks exactly like a bad ROM, so
`CueSheetSynthesisTests` covers both the mode detection and the path budget, including
the cue *and* the image it references.

Result: `pcsxRearmed` renders a real picture in 5 frames **on the simulator**, where the
whole run is otherwise clean — nine cores drawing real content and no core failures.

**PlayStation is not yet confirmed on hardware.** The Apple TV run dropped the disc
image mid-transfer (`pcsxRearmed: download failed (The network connection was lost.)`),
so eight cores were verified on device and PS1 was not. That is a network limitation,
not a core fault, and the per-core download handling added in the same change did its
job: the run recorded the failure against that core and carried on instead of losing
the other twenty cores' coverage. Re-run to confirm PS1 on device.

Verified on the Apple TV 4K this run: blastem (21 frames), bsnes (303), fceumm (18),
gambatte (3), gearsystem (22), mednafenPceFast (1), mgba (77), stella2014 (2), plus
14/14 of the bundled-core smoke suite. Twelve bundled cores still have no matching ROM
on the paired server, including VICE — so the Commodore 64 has still never run a real
game, only the synthesized blank-disk boot probe.

### Commodore 64 black screen: root cause found and fixed (July 30–31, 2026)

Reproduced with **no ROM, no server, and no hardware**.
`testCommodore64CoreDrawsAPictureFromAnEmptyDisk` boots VICE from a synthesized
empty D64 (683 blocks of zeroes, generated at runtime) on the simulator. A C64 needs
no media to draw — the embedded KERNAL/BASIC paint READY on power-on — so a blank
disk cleanly separates "the core cannot render here" from "this game is at fault".

The core is healthy: VIC-II initialises as MOS6569R3, the CPU resets, autostart
attaches the disk, and 384x272 frames arrive at the host. Every pixel is `#000000`.
The core's own log names why:

```
Set resource: VICIIColorSaturation => 0     (VICE factory default: 1000)
Set resource: VICIIColorContrast   => 0
Set resource: VICIIColorBrightness => 0
Set resource: VICIIColorGamma      => 0
```

Zeroed saturation/contrast/brightness collapse the computed palette to black.

The chain: `LibretroHost.c` answered `RETRO_ENVIRONMENT_GET_VARIABLE` with `false`
and never implemented `SET_VARIABLES`. vice-libretro's `GET_VAR` macro only assigns
when that call succeeds, so its `vice_opt` struct stayed zero-initialised and then
overwrote VICE's own factory defaults. **This was a host defect, not a VICE defect** —
the C64 core was fine, and the same missing plumbing meant *no* bundled core had ever
received a core option or its declared defaults.

**Fix.** The host now records the options a core declares through `SET_VARIABLES`,
parsing each `"Description; default|other"` value for its default (and handling the
bare, description-less form some cores emit), and answers `GET_VARIABLE` with that
default. An undeclared key is still declined rather than answered with an empty
string, because a successful call reads to a core as "the user chose this". Cores
that use the newer v2 option interfaces are unaffected by the missing v2 handlers:
`GET_CORE_OPTIONS_VERSION` still goes unanswered, so each core's own libretro-common
shim converts its v2 definitions down to legacy `retro_variable` entries and calls
`SET_VARIABLES` — which the host now honours.

Verified: `testCommodore64CoreDrawsAPictureFromAnEmptyDisk` flipped from failing to
passing on the same change (its strict `XCTExpectFailure` reported the unexpected
pass, and the expectation was then removed so it stands as the regression guard).
`CoreOptionTests` covers the host side directly against the fixture core — declared
default, bare-form default, and the declined unknown key.

**Consequence to qualify:** every bundled core now receives option values it has
never seen in this app. That is the intended behaviour and matches what RetroArch
does, but it changes 24 cores' startup at once.

**Qualified on hardware (July 31, 2026).** `Scripts/test-tvos-device-cores.sh` ran
on the paired Apple TV 4K: 14 tests, 0 failures. All 24 cores still load and
initialise with the new option plumbing, and
`testCommodore64CoreDrawsAPictureFromAnEmptyDisk` **passes on real hardware**, so
the C64 fix is confirmed on device rather than only in the simulator.
`ServerRomGameplayTests` skipped itself (no credentials supplied), so tier 2 —
real ROM content across the 16 never-verified cores — remains the outstanding gap.

### Build-number automation, and why the version stays 1.0, build 30 (July 24, 2026)

Step 3 of the release workflow was a hand edit of two `CURRENT_PROJECT_VERSION`
lines, and every build shipped as marketing version 1.0, so App Store Connect
listed 29 builds indistinguishable by version. Build 30 tried deriving the
marketing version from the build number — it shipped as 1.30 — and that
experiment was **reverted**: see "Cost that reverted the version scheme" below.
The build-number automation was kept.

`Scripts/bump-build-number.sh` owns `CURRENT_PROJECT_VERSION` and deliberately
never touches `MARKETING_VERSION`. It reads both settings from every
configuration in `Channel3.xcodeproj`, refuses to proceed unless the
configurations agree, increments the build (or takes `--set BUILD`), and writes
it to the tvOS project. `--check` verifies every configuration agrees and gates
an archive; `--dry-run` previews; reusing or lowering the build number is
refused because App Store Connect build numbers are never reused.
(Historical: it also maintained `project-ios.yml` and regenerated
`Channel3iOS.xcodeproj` until the iOS target was dropped in the September 14, 2026
rename to Channel3.)
`Channel3/Info.plist` already reads both values from the build settings, so no
plist change was needed.

Adding the version settings to `project-ios.yml` also required correcting spec
drift: commit `5fcb28b` hand-edited the generated iOS project to rename the
core-embed phase, mark it always-out-of-date, and add the FCEumm output path,
without updating the spec. Regenerating would have silently dropped the FCEumm
embed, so the spec described that phase (`basedOnDependencyAnalysis: false` plus
both core output paths) and regenerated byte-identically apart from the version
settings. This is historical: the iOS target and its spec were removed in the
September 14, 2026 rename to Channel3.

Verified: `Scripts/test-bump-build-number.sh` passes — it exercises the script
against copies of the real project files (increment, `--set`, `--dry-run` leaves
files untouched, both configurations rewritten rather than only the first match,
`MARKETING_VERSION` left untouched at both 1.0 and a non-1.0 value, `--check`,
refusal to reuse or lower the build, refusal on a stale iOS spec, and refusal
when configurations disagree); it now runs first in `Scripts/ci-build.sh`.
`swift test --package-path Packages/Channel3Shared` passes (20 tests, 2 suites).
The build-30 archive was produced while the derived-version scheme was still in
place, and a Debug simulator build of Channel 3 at that point reported
`CFBundleShortVersionString` 1.30 / `CFBundleVersion` 30. After the revert both
projects read version 1.0, build 30, and `--check` confirms agreement.

The Release archive passed both core-dSYM gates (24 core dSYMs plus the app
dSYM) and carries `CFBundleShortVersionString` 1.30 / `CFBundleVersion` 30 —
the first build whose App Store Connect version distinguishes it from its
predecessors. It was exported/uploaded to App Store Connect from pushed commit
`5cc8049`; the upload reported "Upload succeeded" with no missing-dSYM or
`Upload Symbols Failed` warning. This upload carries no behavior change beyond
the version string.

Build 30 appears in App Store Connect under its own "Version 1.30" heading —
the visible payoff, since builds 26–29 were all filed under one "Version 1.0".
It was attached to both the internal (`Channel 3 Internal`, 1 tester) and external
(`external testers`, 6 testers) groups at the maintainer's explicit direction,
knowingly overriding the STOP-SHIP external-distribution gate in
[`app-store-release-gates.md`](app-store-release-gates.md), whose exit evidence
remains unmet (no counsel opinion on the combined-work/"further restrictions"
questions, no durable public exact-source URL in metadata, no written RomM
trademark/isotipo grant). Public App Store release was not undertaken.

**Cost that reverted the version scheme:** build 30 landed at **"Waiting for
Review"** rather than going straight to "Testing". Builds 27–29 all reported
version 1.0, so each rode the existing Beta App Review approval for that version
and reached external testers within seconds; changing the marketing version made
Apple treat 1.30 as a new version needing a fresh Beta App Review (typically
24–48 h). Internal testers were unaffected — internal testing needs no review.

At the maintainer's direction, the derived-version scheme was therefore reverted
the same day: `MARKETING_VERSION` returns to 1.0 in both projects and stays
there until a full release, and the script was renamed
`Scripts/bump-build-number.sh` and reduced to owning the build number only. A
24–48 h review hold per build was not worth distinguishable TestFlight version
strings while builds ship this frequently. Build 30 remains in App Store Connect
as version 1.30 with both groups attached.

### ROM details, file selection, streamed downloads, and unplayable-platform shading, build 32 (July 25, 2026)

Four changes to the path between a library card and a running game.

**A native ROM detail screen.** Selecting a game used to call `launch(_:)` and go
straight to gameplay, so RomM metadata the client already decodes had nowhere to
appear — `RomMGame.summary` was parsed and dropped, referenced nowhere in the
view layer. `ROMDetailView` now sits between the card and gameplay: cover art,
title, platform, **which core will run it** ("Plays with Gambatte"), relative
last-played, the summary, favorite/status actions, and Play. Play is
`prefersDefaultFocus` inside a `focusScope`, so the common case is still one
press from the card, and the screen is reached with `navigationDestination(item:)`
so popping back restores the originating card's grid position and focus.

**File selection is no longer a coin flip.** The launch path took
`files.first(where: \.isTopLevel) ?? files.first` with no way to correct it, so a
multi-disc set booted whichever file RomM happened to list first and a ROM
uploaded beside its manual could boot the manual. `rankedLaunchFiles(_:core:)`
orders an entry's files by the chosen core's `contentExtensions`, ranking a
core-declared descriptor (`.cue`, `.m3u`) above a core-declared ROM extension
above any other descriptor, tie-broken by `is_top_level` then name. Files whose
extensions never hold content are dropped from the candidate list, reusing the
now-public `ROMArchive.ignoredExtensions` and `descriptorExtensions` so a
server-side file list and an archive's contents are judged by identical rules.
When an entry has more than one candidate the detail screen shows a focusable
picker; the ranking only decides the *default*.

**ROM downloads stream to disk with real progress.** `romFile` returned `Data`:
the entire ROM was buffered in memory before being written, and the UI showed a
bare untitled spinner. A Saturn or PlayStation disc image meant a several-hundred-
megabyte allocation on an Apple TV and a silent multi-minute wait.
`HTTPTransport` gained `download(_:to:progress:)`, implemented over
`URLSessionDownloadTask` with a per-task delegate so bytes go straight to disk
and progress is reported as a fraction; a default protocol extension keeps the
buffering behavior for any transport that only implements `data(for:)`.
`RomMLibraryServing.romFile` is replaced by `downloadROMFile(origin:accessToken:
file:to:progress:)`, which also takes the caller's chosen file rather than
re-deriving it. The detail screen renders a labelled percentage bar and a Cancel
button. Two durability details: the transfer lands on a `.partial` sibling and is
moved into place only on success, so an interrupted download can never be
mistaken for a cached ROM by the existence check that guards re-download; and a
non-2xx response is returned as an in-memory error body rather than written out,
so a JSON error is never left on disk looking like a game.

**Unplayable platforms are shown, shaded, and unselectable.** Previously a
platform with no bundled core looked identical to a playable one until the user
selected it and got an alert. `PlatformSupport` (`supported`, `coreNotBundled`,
`unmappedPlatform`) now resolves once from the platform slug — falling back to
`fs_slug`, since installs differ in which slug matches the catalogue — and drives
both the cards and the detail screen. An unplayable platform or game card is
desaturated and dimmed (desaturation matters: on a ten-foot display, opacity
alone still reads as "available, just further away"), carries a `slash.circle`
badge, replaces its subtitle with the reason in orange, and is `.disabled`, which
on tvOS removes it from focus traversal entirely. The platforms stay **visible**
deliberately: hiding them is indistinguishable from a library that failed to
load, and it leaves the user hunting for games plainly present on their server.
Because the card can no longer be selected, the reason has to be legible without
selecting it, which is why it is printed on the card rather than shown in an
alert. The `core_error` analytics that the old launch guards emitted now fire
once when a detail screen for an unsupported platform is opened — a real
encounter with the gap — rather than once per card render.

`RomMGame`, `RomMGameFile`, `RomMGameUserProperties`, and `RomMGameStatus` gained
`Hashable` for `navigationDestination(item:)`.

Verified: `swift test --package-path Packages/Channel3Shared` — 58 XCTest cases
(up from 57: the buffering ROM-download test became a streaming test plus a new
error-path test asserting nothing is written to disk on a 404) and 20 Swift
Testing cases pass. Full `Channel3Tests` on Apple TV 4K (3rd generation): 35
tests, 0 failures, 1 skipped (`ServerRomGameplayTests`, which needs a paired
server), including 10 new `ROMDetailSelectionTests` covering extension ranking,
descriptor preference, multi-disc candidates staying selectable, the
documents-only fallback, all three `PlatformSupport` cases with their user-facing
strings, `fs_slug` fallback, and last-played parsing. `Channel3UITests` pass (4
tests, 1 skipped). The tvOS Debug simulator build and the iOS shell build both
succeed.

Not verified: none of this has run on real Apple TV hardware. Focus restoration
through `navigationDestination(item:)`, the focus behavior of a `.disabled` card
in a populated grid, and download-progress behavior against a real server over
LAN all need the physical device, and are the first things to check in the next
hardware session.

The Release archive passed both core-dSYM gates (24 core dSYMs plus the app
dSYM) and carries `CFBundleShortVersionString` 1.0 / `CFBundleVersion` 32; it
was exported and uploaded to App Store Connect from pushed commit `05f23cd`,
and the upload phase reported "Upload succeeded" with no missing-dSYM and no
`Upload Symbols Failed` warning.

Build 32 was attached to both the internal (`Channel 3 Internal`) and external
(`external testers`, 7 testers) groups and reached status **"Testing"** within
seconds — no Beta App Review hold, matching builds 27–29 and 31 and
confirming again that sharing the already-approved 1.0 marketing version is what
avoids the 24–48 h review that build 30 incurred as 1.30. It did **not** reach
testers at that point, however; see "Build 1.30 (30) masked the 1.0 line" below.
Tester-facing **What to
Test** notes were set on the build, covering the detail screen, the file picker,
download progress with Cancel, and the shaded unplayable cards, and stating
plainly that none of it has been qualified on real Apple TV hardware — focus
behavior leaving the detail screen, focus movement past greyed-out cards, and LAN
download progress are called out as the most useful things for testers to report.

External distribution again knowingly overrides the STOP-SHIP gate in
[`app-store-release-gates.md`](app-store-release-gates.md) at the maintainer's
explicit direction; that gate's exit evidence remains unmet (no counsel opinion
on the combined-work/"further restrictions" questions, no durable public
exact-source URL referenced in metadata, no written RomM trademark/isotipo
grant). Public App Store release is a separate step and was not undertaken.

#### Build 1.30 (30) masked the 1.0 line (found and fixed July 26, 2026)

Build 32 was reported live on July 25, but it never actually reached anyone: the
maintainer found it missing from TestFlight on the paired Apple TV. App Store
Connect was not at fault — build 32 showed status **"Testing"** with both groups
attached and **What to Test** populated, exactly as recorded.

The cause was build 30, the abandoned `1.30` versioning experiment. It was still
un-expired and attached to both groups, and TestFlight orders builds by marketing
version, so `1.30` outranked `1.0` and the client filed builds 31 and 32
underneath it instead of offering them as the newest build. The console showed
this plainly once looked at: build 30 had 8 invites and 2 installs, while builds
31 and 32 — both correctly distributed — sat at **0 invites and 0 installs**.

Expiring build `1.30 (30)` fixed it, and the effect was immediate and visible:
builds 31 and 32 both went from 0 invites to **8 invites** the moment build 30
expired, which confirms the mechanism rather than merely being consistent with
it. Build 32 is now the top version for all 8 testers. Build 30 is gone from the
two devices that had it installed; it had no behavior change from build 29, so
nothing testable was lost.

The durable lesson reinforces
[`version-tracks-build-number`](../Scripts/bump-build-number.sh): a one-off
marketing version above `1.0` does not just cost a Beta App Review, it silently
suppresses every subsequent `1.0` build in the TestFlight client until it is
expired. Any future version experiment must be expired as soon as it is
abandoned, not merely superseded.

### Build 31 (July 24, 2026)

The first build under the restored scheme, and a deliberate test of it: no
behavior change, only `CURRENT_PROJECT_VERSION` 30 → 31 with `MARKETING_VERSION`
held at 1.0. The Release archive passed both core-dSYM gates (24 core dSYMs plus
the app dSYM) and carries `CFBundleShortVersionString` 1.0 /
`CFBundleVersion` 31; it was exported/uploaded from pushed commit `474d24b` and
the upload reported "Upload succeeded" with no missing-dSYM or `Upload Symbols
Failed` warning.

**App Store Connect accepts a lower marketing version with a higher build
number.** This was the open risk when reverting: build 31 (version 1.0) uploaded
cleanly after build 30 (version 1.30). Only build-number uniqueness is enforced,
so the revert costs nothing at upload time and build 31 files under the existing
"Version 1.0" heading.

**The revert works as intended.** Build 31 was attached to both the internal
(`Channel 3 Internal`, 1 tester) and external (`external testers`, 6 testers) groups
and reached status **"Testing"** within seconds — no Beta App Review hold,
exactly as builds 27–29 behaved and in direct contrast to build 30. Sharing the
already-approved 1.0 version is what buys that. External distribution again
knowingly overrides the STOP-SHIP gate in
[`app-store-release-gates.md`](app-store-release-gates.md) at the maintainer's
direction; its exit evidence remains unmet (no counsel opinion on the
combined-work/"further restrictions" questions, no durable public exact-source
URL in metadata, no written RomM trademark/isotipo grant). Public App Store
release was not undertaken.

Build 30 was pulled from review at the maintainer's direction and is back to
"Ready to Submit", so version 1.30 never reached testers and cannot appear to
supersede build 31. It remains in App Store Connect as the only 1.30 build.

### In-gameplay pause overlay, build 29 (July 24, 2026)

Gameplay had no explicit control plane: the remote's Menu button (and the exit chord)
ended the session immediately, with no way to pause, restart, or intentionally quit
from a menu. Menu now toggles an overlay offering Resume, Reset (with a destructive
confirmation defaulting focus to Cancel), and Exit.

The paused flag lives in a pure `GameplayPauseState` value type. The Menu press reaches
the gameplay view on two independent paths — the microGamepad Menu handler
(`remoteBackCount`) and SwiftUI's `onExitCommand`, both active once the overlay
re-enables focus routing — so `GameplayPauseState` debounces (0.3 s) to make one physical
press exactly one pause/resume decision, and owns the flag so the view drives frame
advance, active-play timing, and focus from a single source of truth. Pausing calls
`ControllerRoutingCoordinator.endGameplay()` so the overlay is navigable by the remote or
a gamepad, stops advancing frames, and excludes paused wall-clock from the reported
active-play duration; resuming discards any input pressed while navigating the overlay,
reclaims direct gamepad input, and re-enters direct routing. Reset calls
`LibretroSession.reset()` (`retro_reset`). Before the core is running, Menu still backs
out to the library as before. "Change Controller" was intentionally deferred to the
input-architecture hardening (Next steps #5), which owns controller assignment.

Verified: `xcodebuild … -only-testing:Channel3Tests/GameplayPauseStateTests test` on
Apple TV 4K (3rd generation) — 5 new `GameplayPauseStateTests` pass (first-press pauses,
same-press second delivery within the debounce is ignored, a press after the debounce
resumes, distinct presses toggle pause/resume, starts unpaused), and the full app target
compiles and installs on the simulator. Real-hardware qualification of the overlay
(remote Menu pause/resume, gamepad navigation of the overlay, Reset, and Exit on a
physical Apple TV with a controller) is still outstanding, consistent with the rest of
the controller/gameplay plane.

The Release archive passed both core-dSYM gates (24 core dSYMs plus the app dSYM) and
was exported/uploaded to App Store Connect as build 29 from pushed commit `1f9a041`; the
upload phase reported "Upload succeeded" with no missing-dSYM or symbol-upload warning.
At the maintainer's explicit direction, build 29 was distributed to **both** the internal
(`Channel 3 Internal`) and external (`external testers`) TestFlight groups — status "Testing",
7 invites — knowingly overriding the STOP-SHIP external-distribution gate in
[`app-store-release-gates.md`](app-store-release-gates.md). That gate's exit evidence
remains unmet: no counsel opinion on the combined-work/"further restrictions" questions,
no durable public exact-source URL referenced in metadata, and no written RomM
trademark/isotipo grant (builds 27 and 28 were likewise distributed externally). Public
App Store release is a separate step and was not undertaken.

### Zipped ROM handling, build 28 (July 23, 2026)

RomM stores whatever the user uploaded, so many library entries are `.zip` files.
Nothing expanded them: the download was handed to `retro_load_game` as-is and every
core rejected the archive bytes, surfacing only "the bundled core rejected this ROM".

Added `ROMArchive` to `Channel3Domain`: a read-only ZIP reader that keeps just the central
directory in memory and streams entry contents through a fixed buffer to disk, so
memory overhead stays independent of ROM size. It supports stored and DEFLATE entries
(`Compression`, `COMPRESSION_ZLIB` raw DEFLATE), verifies each entry's CRC-32, and
refuses ZIP64, encrypted, and other-method entries with a specific message. Archive
defenses: traversal/absolute/drive-prefixed names are reduced to a safe relative path
and re-checked against the destination root, symlink entries are skipped, entry-count
and expanded-byte limits apply, output beyond an entry's declared size aborts, and a
failed entry leaves no partial file behind.

`ServerConnectionCoordinator.playableURL(forDownloadAt:core:stagingDirectory:)` decides
per launch: pass the file through when it is not an archive; pass the **archive itself**
through for cores whose content is a zip (MAME 2003/2003-Plus, FinalBurn Neo,
DOSBox Pure, via the new `BundledLibretroCore.acceptsArchivedContent`); otherwise expand
the playable entry beside the cached download and launch that. Entry choice is ranked by
the core's new `contentExtensions` (mirroring each core's libretro `valid_extensions`),
so a `.gb` beats a bundled `readme.txt` or cover scan; a selected `.cue`/`.m3u`
descriptor expands its companion tracks too. A previously expanded file is reused only
when its size matches the archive's declared size, so truncated leftovers are redone.
7-Zip and RAR downloads now fail with "Store this ROM uncompressed or as a ZIP in RomM."

`ServerRomGameplayTests` now runs downloaded server ROMs through this same preparation,
so the on-device suite exercises what the app actually feeds a core.

The Release archive passed both core-dSYM gates (24 core dSYMs plus the app dSYM) and
was uploaded to internal TestFlight as build 28; the upload phase reported no
missing-dSYM or symbol-upload warnings.

Verified: `swift test --package-path Packages/Channel3Shared` — 57 XCTest cases and 20
Swift Testing cases pass, including 16 new `ROMArchiveTests` (stored/DEFLATE round
trips, entry ranking, macOS metadata, traversal, symlinks, bombs, bad CRC, encrypted,
unsupported method, limits, format probing). Full tvOS simulator suite on Apple TV 4K
(3rd generation) passes, including 6 new `ROMPreparationTests` covering pass-through,
expansion, arcade zip pass-through, expanded-file reuse, truncated-leftover repair, and
the 7-Zip message. Real zipped-library playback on the paired Apple TV is still to be
qualified on hardware.

### Platform-slug mapping fix and on-device server-ROM gameplay test, build 27 (July 22, 2026)

Fixed `bundledCore(forRomMPlatformSlug:)` missing RomM's short, unhyphenated
platform slugs: `atari2600` (→ Stella 2014), `gamegear` and `sms` (→ Gearsystem).
Those platforms wrongly reported "No bundled Libretro core is available" even though
the core ships. Added `testCurrentRomMShortPlatformSlugsMapToBundledCores` to lock
the slugs down.

Added `ServerRomGameplayTests`, an on-device integration test that authenticates to
the paired RomM server (OAuth2 password grant), downloads one ROM per bundled core at
runtime — nothing bundled or committed — and steps 180 frames on the Apple TV, so a
`retro_load_game`/`retro_run` fault with real content aborts the run and names the
core. It reads credentials from `ROMM_ORIGIN`/`ROMM_USERNAME`/`ROMM_PASSWORD`; the
device-test script bakes them into the test bundle's Info.plist (environment and
launch arguments are stripped from apps launched on device), and the test skips itself
when they are absent, so it is inert on the simulator and in CI.

Verified on the paired Apple TV 4K: the run exercised eight cores with real ROMs —
blastem, bsnes, fceumm, gambatte, gearsystem, mednafenPceFast, mgba, stella2014 —
each rendering 180 frames with no crash. Notably **Gambatte (Game Boy) and mGBA
(Game Boy Advance) run real ROM frames on device without crashing**, so the reported
"GB/GBC/GBA crash on launch" is not a general core fault; it is triggered by specific
ROM content or the app's gameplay-startup path (battery/state resume), which this test
does not yet replicate. Investigation continues; a symbolicated crash log from an
affected launch remains the most direct next signal.

The Release archive passed the core-dSYM gate and was uploaded to internal TestFlight
as build 27 with no missing-dSYM or symbol-upload warnings.

### Gameplay-started telemetry and Game Boy core smoke tests, build 26 (July 21, 2026)

Added a `gameplay_started` analytics event that fires once a core renders its first
emulated frame (`LibretroSession.framesRendered > 0`), carrying only the core slug
like `core_launched`. A build where a core reports `core_launched` but never
`gameplay_started` for the same platform is crashing on startup — the aggregate
counterpart to a crash report, added to help triage user reports of Game Boy /
Game Boy Color (Gambatte) and Game Boy Advance (mGBA) crashing immediately on launch.
Documented in `docs/analytics.md`; the wire surface still carries no library, title,
server, or account data.

Added `testGameBoyFamilyCoresEnterLoadRoutineWithoutCrashing` to the bundled-core
smoke suite: it enters `retro_load_game` for Gambatte (GB and GBC) and mGBA (GBA)
with disposable ROM-shaped fixtures, closing the same load-entry coverage gap the
TurboGrafx probe closed. All three pass in the tvOS simulator test host, so the
reported crash is device-only or requires valid ROM content beyond the content-free
probe; reproduce it on the paired Apple TV with `Scripts/test-tvos-device-cores.sh`.

Verified with the `Channel3Tests` suite (simulator, `Apple TV 4K (3rd generation)`) —
all bundled-core smoke and analytics-privacy tests pass — and a Debug tvOS simulator
build. The Release archive passed the core-dSYM gate and was uploaded to internal
TestFlight as build 26 with no missing-dSYM or symbol-upload warnings.

### Controller button remapping, build 25 (July 21, 2026)

Controller Settings gained a Button mapping section that lets a player assign each
emulator button — A, B, X, Y, and the left/right shoulders — to any physical face
control, shoulder, trigger, or stick click, plus a Reset to defaults action. The
mapping is a pure `ControllerButtonMap` in EmulatorKit persisted per button in
`UserDefaults`; `ControllerInputProvider.read` routes every emulator button through
it (replacing the previously hardcoded face-button reads), and shortcut suppression
now follows the current mapping instead of fixed physical controls. Defaults match
the prior behavior (A→A, B→B, Y→Y, X→X, shoulders→shoulders); the earlier implicit
trigger-as-shoulder fallback is gone, but a player can now map a trigger to L or R
explicitly. The map applies to every connected controller.

Verified with `swift test --package-path Packages/Channel3Shared --filter EmulatorKitTests`
(two new `ControllerButtonMap` cases plus the existing suite pass) and a Debug tvOS
simulator build (`Apple TV 4K (3rd generation)`, `CODE_SIGNING_ALLOWED=NO`) that
succeeds. The Release archive passed the core-dSYM gate (24 core dSYMs plus the app
dSYM) and was uploaded to internal TestFlight as build 25 with no missing-dSYM or
symbol-upload warnings. Real-hardware qualification of remapped input on an Apple TV
4K with a physical controller remains outstanding.

### Privacy-first usage analytics, build 24 (July 21, 2026)

The Apple TV app gained anonymous, opt-out usage analytics through the Aptabase Swift
SDK (Cloud US region), pinned to `0.3.11`. Analytics lives entirely in the application
layer — EmulatorKit and the bundled cores never import it. The app reports app launches,
which bundled core is launched, server-discovery and device-pairing outcomes, and coarse
core-launch error categories; Aptabase adds only generic environment facts (OS/app
version, device model, locale, rotating session id). It never sends library contents,
game titles, save data, server addresses, credentials, or identifiers, and there is no
code path to do so. Sharing defaults on and can be disabled in Settings → Privacy; when
off, nothing leaves the device. What is and is not collected is documented in
[`analytics.md`](analytics.md), declared in `Channel3/App/PrivacyInfo.xcprivacy`, and
pinned by `Channel3Tests/AnalyticsPrivacyTests.swift`.

The full tvOS simulator scheme passed, including the four new analytics privacy-contract
tests (opt-out default and the exact event/outcome vocabulary), the existing unit suites,
and bundled-core startup. The pre-archive dSYM pipeline fixture and artifact verification
(`Scripts/verify-core-dsyms.sh --artifacts .build/cores`) passed for all 24 cores. The
signed Release archive and internal TestFlight upload of build 24 were performed manually
by the maintainer from pushed commit `c73a21b`, because the automated build environment
stamps an unstrippable `com.apple.provenance` xattr that `codesign` rejects. External
TestFlight and App Store distribution remain prohibited by the existing release gates.

### Gameplay startup and core-symbol fix, build 23 (July 18, 2026)

Build 22 accidentally gated every emulation frame on SwiftUI's `scenePhase`. On a
physical Apple TV that value did not remain reliably active in the gameplay surface,
so the core produced only its initial frame and audio submission. Gameplay now uses
the display clock and its explicit startup phase as the frame/audio authority;
`scenePhase` remains limited to active-play telemetry. This restores continuous video
and audio without adding work to the 60 Hz path.

Save-state choice now happens before the libretro session is created and before direct
game-controller routing begins. When a resumable state exists, the controller can move
between Resume and Start Fresh, Resume is initially focused, and emulation remains
stopped behind the dialog. Only the selected action starts the core, frame clock,
audio, play timing, and gameplay input routing.

All 24 device cores now retain DWARF alongside their existing release optimization
levels, generate dSYMs after their final framework install names are set, and copy
UUID-matched dSYMs into the archive. The build fails on a missing/mismatched dSYM.
Artifact verification passed for all 24 cores, and the optimization fixture produced
identical `-O2` `__text` hashes with and without debug information. The shared package
passed all 57 checks (41 XCTest and 16 Swift Testing), and the complete tvOS simulator
scheme passed, including bundled-core startup and the gameplay startup-state regression.
The signed Release archive was created from pushed commit `3794237` and passed the
archive gate with exactly 25 valid dSYMs: the app plus all 24 bundled cores. App Store
Connect accepted build 23 for internal TestFlight processing. Xcode reported no
missing-dSYM or `Upload Symbols Failed` warning. External TestFlight and App Store
distribution remain prohibited by the existing release gates.

### Device-aware sync and library actions, build 22 (July 18, 2026)

The Apple TV now reports complete, offline-resilient play sessions instead of only
updating `last_played`. RomM still receives the immediate launch update so Home and
per-platform heroes react at once; the queued session adds accurate active duration
after gameplay ends.

Battery saves now participate in RomM's device-wide negotiation protocol under the
stable `autosave` slot. The app sends SHA-256 content hashes and local modification
times, executes every returned autosave operation, confirms downloads, and completes
the server sync session. When both sides changed, the local branch is archived to
RomM without a slot and backed up on the Apple TV before the newer branch becomes the
shared autosave. Save and state uploads attach the latest rendered frame as a JPEG.

Game long-press actions use RomM's current user-data and collection APIs: Favorites is
the user's `is_favorite` collection, while Now Playing, Backlog, and completion status
are explicit per-ROM properties. Continue Playing can be cleared independently of
saves. Pairing adds `collections.write`, `devices.read`, and `devices.write`; existing
pairings must be disconnected and approved again to enable these actions and negotiated
save sync. Read-only browsing and the previous conservative save path remain available
when optional write/device scopes were not granted.

Regression coverage verifies the expanded scope contract, play-session payloads,
partial user-property updates, atomic Favorites mutations, content-hash negotiation,
slotted/device-bound save uploads, screenshots, and device-wide local save inventory.
The shared package passed all 57 checks (41 XCTest and 16 Swift Testing). The tvOS
simulator passed all 6 app/core tests and all 3 enabled UI tests; the explicitly
opt-in live DHCP discovery UI test remained skipped. A clean simulator also exposed
and verified the Debug-only pairing fixture's Keychain independence; production
pairing continues to keep its installation identifier and approved token in Keychain.
The generic tvOS Release build succeeded, then the signed Release archive was created
from pushed commit `76936b4` with all 24 bundled core frameworks. App Store Connect
accepted build 22 for internal TestFlight processing. Xcode reported the existing
missing-dSYM warning for every externally built core framework; it did not block the
upload, but crash symbolication inside those cores remains limited. External
TestFlight and App Store distribution remain prohibited by the existing release gates.

### Platform browsing and play-history fix, build 21 (July 17, 2026)

Platform and collection indexes now render their own loading, failure/retry, and
empty states independently. Opening a platform or collection likewise has explicit
loading, results, empty, and failure/retry states, eliminating the blank page that
previously appeared while a browse request was in flight or after it failed.

After a libretro core successfully opens a game, the Apple TV calls RomM's per-user
`PUT /api/roms/{id}/props?update_last_played=true` endpoint. Pairing now requests
`roms.user.write`; an older pairing without that scope receives an actionable re-pair
notice. Home promotes the launched game immediately, and the selected-platform page
queries the newest `last_played` game constrained to that platform for a hero above
the normal alphabetized grid. Thus RomM remains the cross-device source of truth while
the Apple TV UI reacts without waiting for a full library refresh.

Regression coverage verifies the exact authenticated update request, the required
pairing scope, and that every browse state maps to visible loading/results/empty/error
content. The shared package passed all 50 checks (34 XCTest and 16 Swift Testing).
The tvOS simulator suite passed all 5 app/core tests and 3 enabled UI tests; the
explicitly opt-in live DHCP discovery UI test remained skipped. The signed
Release archive was created from pushed commit `0b9a7b5` with all 24 bundled core
frameworks. App Store Connect accepted build 21 for internal TestFlight processing
and reported the existing missing-dSYM warning for each externally built core
framework. The warnings do not block processing, but crash symbolication inside
those cores remains limited. External TestFlight and App Store distribution remain
prohibited by the existing release gates.

### Multi-controller input and controller-settings cleanup, build 20 (July 17, 2026)

Controller settings now keeps the Raw Input Inspector and Player 1 gameplay
shortcuts while removing the Start/Select mapping cards and Apple TV navigation
test card. The connection summary identifies up to four controllers as P1–P4.

The input provider assigns extended controllers in connection order, maintains
independent input and short-press latches for each player, and promotes remaining
controllers when one disconnects. Gameplay passes all assigned snapshots through
EmulatorKit to four enabled libretro joypad ports. Save, load, and exit shortcuts
remain Player 1-only so another player cannot accidentally mutate or end the
session. Actual multiplayer availability still depends on the selected core and
game.

The shared-package suite passes, including a new end-to-end fixture test proving
that distinct P1–P4 button states reach libretro ports 0–3. A complete unsigned
Debug build for the generic tvOS Simulator destination also succeeds. Physical
Apple TV qualification with multiple controllers remains required, including
disconnect/reassignment behavior and representative two- and four-player games.

The repository completion rule now requires every fix to be documented, tested,
assigned a new build number, committed, pushed, and uploaded for internal
TestFlight qualification unless the user explicitly opts out. External
distribution remains blocked by the existing release gates.

Build 20 was archived as a signed tvOS Release from pushed commit `f1befab` with
all 24 bundled core frameworks and uploaded successfully to App Store Connect
for internal TestFlight processing. App Store Connect accepted the package and
reported the existing missing-dSYM warning for each externally built core
framework; these warnings do not block processing but still limit crash
symbolication inside the cores.

### Save-state relaunch durability fix, build 19 (July 17, 2026)

Launch-time save-state selection now compares the local save point's modification
time with RomM's latest matching state. The local state wins when a relaunch
races its asynchronous upload, when the upload failed, or when RomM is
unavailable; a genuinely newer RomM state still wins for cross-device play.
The resume prompt identifies whether the selected state came from this Apple TV
or another device. A regression test covers the save, exit, immediate-relaunch
selection rule, alongside the complete shared-package test suite. Pairing now
requests RomM's `assets.write` scope, which its save/state upload endpoints
require separately from `assets.read`; existing read-only pairings receive an
actionable re-pair message while their save remains staged locally. Retained
battery saves are retried on the next exit even when gameplay did not change
their bytes.

Build 19 was archived as a signed tvOS Release and uploaded successfully to App
Store Connect for TestFlight processing. The known missing-dSYM warnings remain
for all 24 externally built core frameworks; they do not block processing but
still limit symbolication inside those cores.

### TurboGrafx-16 real-hardware crash fix, build 18 (July 17, 2026)

The real Apple TV crash was not a missing dynamic library. Beetle PCE Fast's
`retro_load_game` path had an approximately 1 MiB stack frame because an
inlined M3U playlist buffer was allocated on tvOS's approximately 1 MiB main
thread stack. The tracked build patch moves that buffer to the heap. The
simulator suite now exercises the load entry point with a disposable `.pce`
probe, while all 24 bundled cores remain covered by lifecycle smoke tests.
Generic fake-ROM load probes are not valid for every core: VICE, for example,
aborts on an unsupported `.rom` path. Hardware load validation requires a
dedicated paired Apple TV and per-core valid fixtures where content behavior is
being tested.

Build 18 was archived and submitted to App Store Connect for TestFlight
processing as an internal testing candidate. External TestFlight/App Store
distribution remains blocked by the license review in
`docs/app-store-license-review.md`.

### Save-state (snapshot) → RomM sync, build 16 (July 17, 2026)

Save states became the primary save path — they work on every game (battery SRAM
only covers cartridges that had it) and are what the RomM web player uses.

**Implemented:**
- `RomMStateSyncing` on `RomMServerClient` — `listStates`/`downloadState`/
  `uploadState` over `/api/states` (parallel to `/api/saves`; snapshot rides
  multipart under `stateFile`, no overwrite). `RomMState` model;
  `BatterySaveSync.remoteToPull` generalized over a `RomMAssetRecord` protocol.
- `EmulatorKit/RetroArchState` — codec for RetroArch's **RASTATE** container.
  **Key finding:** RomM states come from EmulatorJS, which wraps the raw
  `retro_serialize` blob in a `RASTATE` container (magic `"RASTATE"`, a `MEM `
  block + `END `, 8-byte aligned) rather than storing the raw blob. Our host
  un/serializes the raw blob, so we unwrap on load and wrap on save. Verified
  byte-exact against a real `romm.dacrib.net` `fceumm` state (13726-byte `MEM `
  → 13752-byte container). See the `romm-save-state-rastate-format` learning.
- App: `prepareStateResume` (pull latest snapshot) + `commitState` (upload a new
  snapshot); the launch path resumes the latest remote state (primes one frame,
  unwraps RASTATE, `loadState`), and each L+R save point uploads a
  RASTATE-wrapped snapshot. The sync-status banner was generalized from
  battery-only to any asset (`assetSyncStatus`).

**Verified:** `swift test` green (30 XCTest + 15 Swift Testing, incl. the
`/api/states` client and RASTATE codec). In the Apple TV 4K simulator, launching
**Super Mario Bros. resumed the exact World 1-1 state saved in the RomM web
player** — confirming both the RASTATE unwrap and that our `fceumm` is
snapshot-compatible with EmulatorJS's.

**Not yet verified:** the reverse direction live (a tvOS save point loading in
the web player — the wrap is unit-tested byte-exact but not yet loaded by
EmulatorJS), and real-Apple-TV exercise of the L+R save-point chord (the
simulator keyboard can't reliably drive gameplay input). Build 16 archived and
uploaded to TestFlight for on-device testing.

### Battery-save (SRAM) → RomM sync, build 15 (July 17, 2026)

First working slice of the saves workstream — the full pull→play→push loop plus
a durability indicator. See
[`workstreams/saves-and-play-history.md`](workstreams/saves-and-play-history.md).

**Implemented:**
- **Host SRAM access.** `LibretroHostC` now resolves
  `retro_get_memory_data`/`retro_get_memory_size` and exposes
  `channel3_libretro_save_ram_size`/`_copy_save_ram`/`_load_save_ram`
  (`RETRO_MEMORY_SAVE_RAM`), surfaced on `LibretroSession` as
  `batterySave() -> Data?` / `loadBatterySave(_:)`. Copy/load require an exact
  SRAM-size match; a core with no battery reports size 0 → `nil`.
- **RomM save endpoints.** `RomMServerClient` conforms to `RomMSaveSyncing`:
  `listSaves(romID:)`, `downloadSave(saveID:)`,
  `uploadSave(romID:emulator:fileName:data:overwrite:)`. The bearer token stays
  in the app/keychain layer.
- **App loop.** `ServerConnectionCoordinator.prepareBatterySave` (pull-before-play)
  and `commitBatterySave` (push-on-exit) with a local staging file as the
  pending-retry artifact; `LibraryView` shows a `batterySyncStatus` banner and
  the gameplay view confirms a staged save on launch.

**Verified:**
- `swift test --package-path Packages/Channel3Shared` green: real SRAM
  write→read round-trip through the host against an in-tree fixture core
  (`EmulatorKitTests/BatterySaveTests`), the `/api/saves` list/download/upload
  request shapes (`Channel3APITests`), and the `BatterySaveSync` pull/push decision
  rules.
- Signed Debug simulator run on Apple TV 4K (3rd gen): app paired (restored
  session), NES library (98 games) loaded, launched a game — **pull-before-play
  `GET /api/saves?rom_id=` fired (HTTP 200, empty list)**, gameplay rendered, input
  worked, and exit/back-to-library was stable. Confirmed via CFNetwork logs and
  screenshots.

**Not yet verified (needs real Apple TV):**
- **Push-on-exit upload with real SRAM** and the durability banner. The sim test
  used Adventure Island, which is password-based (no battery), and the tvOS
  simulator keyboard's Menu/exit key is consumed as a game button during
  gameplay (the direct `GCEventViewController` input path), so a clean exit
  couldn't be driven headlessly. Test on device with a battery game (e.g. NES
  Zelda/Final Fantasy/Kirby via FCEUmm): save in-game → exit → expect
  "… save synced to RomM"; relaunch → expect "Save loaded from RomM".
- **Cross-device round-trip with RomM's web player.** The save's `emulator` tag
  is currently `core.rawValue` (e.g. `fceumm`, `gambatte`), which may not match
  RomM's EmulatorJS core naming; interop is unconfirmed.

**Learnings (API contract, drafted from RomM `master` source — not a live
capture, confirm against the target server):**
- `POST /api/saves` takes `rom_id`/`emulator`/`slot`/`overwrite` (+ device-sync
  params) as **query** parameters; the multipart body carries only `saveFile`
  (required) and `screenshotFile` (optional). `GET /api/saves?rom_id=` lists;
  `GET /api/saves/{id}/content` returns the raw bytes.
- Saves key on the **parent `rom_id`** (= `RomMGame.id`), not the rom-file id.
- The `emulator` tag is a free-form string; RomM enforces nothing.
- Re-confirmed: simulator builds must be **signed** (not `CODE_SIGNING_ALLOWED=NO`)
  or pairing fails with Keychain `-34018`; and removed-core `.framework`
  directories linger in DerivedData and must be deleted before `simctl install`.

Channel 3 build 15 archived Release and uploaded to TestFlight (same expected
core-framework dSYM warnings as prior builds).

### 0RGB1555 video and on-device storage fixes (July 17, 2026)

- **Build 13 — SNES video regression.** bsnes (the SNES core that replaced Snes9x
  in build 11) never calls `SET_PIXEL_FORMAT`, so it emits the libretro default
  0RGB1555 16-bit format. `LibretroHostC` only handled RGB565/XRGB8888 and
  misread the unset format as 4-byte XRGB8888, garbling every SNES frame. Added
  0RGB1555 support, extracted the conversion into the unit-testable
  `channel3_libretro_convert_frame`, and added `EmulatorKitTests/FrameRenderingTests`
  (all three formats plus an end-to-end CGImage render). `swift test` passes
  (18 XCTest + 10 Swift Testing).
- **Build 14 — on-device crash / save permission error.** On real Apple TV only
  `Library/Caches` is writable; `Application Support`/`Documents` fault on device
  but silently work on the simulator. Gameplay handed the libretro system
  directory (and wrote save points) under Application Support, so mednafen cores
  (TG16/PC-FX/Saturn/VB/NGP/WonderSwan) faulted opening system-directory files
  and save points failed with a permission error. Routed both through the app's
  Caches container (`LibraryView.emulatorStorageDirectory`) with the directory
  created. Simulator Debug build passes; **on-device confirmation pending.**
- Both builds archived and uploaded to TestFlight. Battery-save durability
  (SRAM → RomM) is the agreed next feature — see
  [`workstreams/saves-and-play-history.md`](workstreams/saves-and-play-history.md).

### Commercial-core replacement (July 17, 2026)

- Removed the Snes9x and Genesis Plus GX submodules, build recipes, manifests,
  framework outputs, embed entries, runtime enum cases, routing, and smoke-test entries.
- Pinned bsnes `591b7e13b6914beffaa01084e4c0b7a5d9cc0673`, BlastEm
  `bcd8eed619e7eb3443ad52255753c9a0b0d4dba2`, and Gearsystem
  `8f78e5045abc809ee8ff94034ffe8505a66655a3` as GPL replacements.
- All six replacement artifacts (arm64 tvOS device and arm64 tvOS simulator) built
  from source and passed `LC_BUILD_VERSION` platform and `retro_init` export checks.
- `swift test --package-path Packages/Channel3Shared` passed all 18 XCTest and 5 Swift
  Testing checks. A complete generic tvOS Simulator build passed with exactly 24
  frameworks and a checksum-valid 121-file `Legal/` resource tree.
- The signed `Channel3Tests` suite passed all three tests on the booted Apple TV 4K
  simulator; every one of the 24 frameworks loaded and completed core initialization.
- Build 11 packages 24 core frameworks. Its archive/TestFlight result is recorded
  after upload; TestFlight upload is for internal qualification only and does not
  clear the remaining App Store license gates.
- The app build now packages discoverable upstream license files, core manifests,
  exact source pins, and hashes under its `Legal/` resource directory.

### Controller-mapping visuals (July 16, 2026)

- A signed Debug build succeeded for the Apple TV 4K (3rd generation), tvOS 26.5
  simulator with the redesigned controller settings screen.
- The initial mapping cards, explained Raw Input Inspector, shortcut rows, and Apple TV
  navigation card were visually checked at 1080p. Remote focus moves through the raw
  inspector into all lower shortcut controls, scrolling each section into view; long
  shortcut names remain on one line.
- Channel 3 version 1.0 build 10 was archived as a signed Release with all 23 cores and
  accepted by App Store Connect for TestFlight processing. Build 9 was already present
  in App Store Connect, so the project build number was advanced to 10 before upload.
  Apple accepted the build with 23 non-blocking symbol-upload warnings: the app dSYM
  exists, but none of the externally built core frameworks currently has a matching
  dSYM.

### RomM platform-card visuals (July 16, 2026)

- `swift test --package-path Packages/Channel3Shared` passed all 18 XCTest cases and
  5 Swift Testing checks, including `fs_slug` decoding for RomM platform records.
- A signed Debug build succeeded for the Apple TV 4K (3rd generation), tvOS 26.5
  simulator, with all 23 bundled core frameworks embedded.
- The signed build was installed over the paired live app and visually checked on
  the Platforms screen. NES, Genesis, SNES, and TurboGrafx-16 all render RomM's
  transparent source artwork; all four full display names remain on one line, and
  the focused card stays within the grid without clipping.

### Controller shortcuts and TurboGrafx-16 slug compatibility (July 16, 2026)

- `swift test --package-path Packages/Channel3Shared` passed all 18 XCTest cases and
  5 Swift Testing checks, including shortcut edge triggering and invalid same-button
  chord rejection.
- A complete unsigned Debug build for the generic tvOS Simulator destination passed
  with all 23 bundled core frameworks embedded, including Mednafen PCE Fast.
- The signed simulator `BundledCoreSmokeTests` passed both checks: all 23 cores still
  load and initialize with the added serialization symbols, and the current/legacy
  TurboGrafx slugs select Mednafen PCE Fast.
- Current RomM's universal `tg16` slug and the legacy `turbografx16--1` slug now map
  to the already-qualified Mednafen PCE Fast core.

### Core expansion (July 16, 2026, evening)

- All 23 new cores built reproducibly for tvOS device and simulator via
  `Scripts/build-libretro-cores.sh` with pinned-commit assertion, `retro_init`
  export check, and LC_BUILD_VERSION platform check per slice.
- `swift test --package-path Packages/Channel3Shared` passed (18 checks) after the
  host changes (single-sample audio callback, `GET_LOG_INTERFACE`,
  `GET_CAN_DUPE`, and the new `channel3_libretro_probe`).
- The app-hosted `BundledCoreSmokeTests` passed on Apple TV 4K (3rd generation),
  tvOS 26.5 (UDID `BCCE399E-3715-4F79-A699-B51C6FF725CB`): every one of the 26
  bundled cores loads, registers callbacks, and completes
  `retro_init`/`retro_deinit` in the simulator. The probe caught a real PUAE
  startup crash (NULL `FILE*` in its fallback logger) that the
  `GET_LOG_INTERFACE` host support fixed.
- The full UI test suite passed on the same simulator **with code signing
  enabled**. Unsigned runs (`CODE_SIGNING_ALLOWED=NO`) now fail device pairing
  on the tvOS 26.5 simulator runtime with Keychain error `-34018`
  (errSecMissingEntitlement) — including at the pre-expansion baseline — because
  the unsigned app carries no application-identifier entitlement. CI's pinned
  Xcode 16.4 runtime is unaffected; locally, run simulator tests signed.
- Channel 3 build 7 (marketing 1.0) was archived Release for tvOS with all 26
  core frameworks embedded and signed, and uploaded to TestFlight via the
  established export flow. Two dSYM warnings (VICE, Virtual Jaguar core
  frameworks) are expected: cores are built without dSYMs.

### Core drop and build 8 (July 16, 2026, night)

- 3DO (Opera), Arcade (MAME 2003-Plus), and Sega CD/32X (PicoDrive) were dropped over
  unresolved non-commercial license terms: removed from the build table, embed list,
  pbxproj outputs, smoke test, manifests, and `Vendor/` submodules. Their platforms
  now show the standard missing-core message; the evaluation record remains in
  [`license.md`](license.md).
- The full signed simulator suite passed with the 23-core bundle (per-core smoke test
  plus all UI tests) on the documented Apple TV 4K simulator.
- Two local-environment findings while re-verifying: (1) iCloud Drive syncing of
  `~/Documents` stamps Finder metadata onto build products mid-build and codesign
  rejects it as detritus — embed scripts now copy cores with `cp -X`, and local
  derived-data/archive paths must live outside synced folders; (2) changing the
  embedded-core set leaves a stale framework directory in existing derived-data app
  wrappers that blocks simulator install — delete the built app after such changes.
  Details in [`core-build-learnings.md`](core-build-learnings.md).
- Channel 3 build 8 (23 core frameworks; Opera/MAME 2003-Plus/PicoDrive absent) was
  archived outside the synced tree and uploaded to TestFlight.

### Earlier on July 16, 2026:

- `swift test --package-path Packages/Channel3Shared` passed (17 checks across XCTest and
  Swift Testing), including server URL normalization, device-init/token responses,
  pending/slow-down polling behavior, authenticated library decoding, RomM heartbeat
  coverage, and discovery on `romm.local:8080`.
- The tvOS Debug app built successfully after the library redesign. The focused device
  pairing UI test passed and visually verified that the QR code, short code, host,
  countdown, and recovery actions fit together at 1080p. The automatic discovery and
  manual connection tests also pass.
- The tvOS Debug app built successfully against the configured Apple TV Simulator,
  and the asset compiler accepted the layered app icon without warnings.
- The build now sets `ONLY_ACTIVE_ARCH = YES` for Debug. This prevents Xcode from
  compiling the app for `x86_64` while the local Swift package is built for the active
  Apple Silicon simulator architecture.
- The resulting app was installed and launched in the Apple TV Simulator. The app
  icon, focused icon treatment, library, and server setup screen were visually checked
  at 1080p.
- A live Apple TV Simulator UI test connected through automatic discovery to
  `https://romm.dacrib.net`, validated its real certificate and RomM 5.0.0 heartbeat,
  populated the FQDN, and rendered the connected state.

The current simulator target used for manual testing is Apple TV 4K (3rd generation),
tvOS 26.5. A simulator build is not a substitute for validation of controller routing,
audio output, timing, or lifecycle behavior on an actual Apple TV.

## Known gaps and risks

### July 16 library/emulation follow-up

- The real library no longer crashes on Home when a RomM-provided artwork URL has
  an unescaped query string. `ServerOrigin.webURL` now safely normalizes such
  queries instead of assigning invalid percent-encoded content to `URLComponents`.
- Platform cards use RomM's `display_name`, `fs_slug`, and built-in platform artwork
  catalogue rather than a locally inferred title or generic controller artwork.
  The four-platform live library has been visually compared with RomM's `/platforms`
  page in the paired tvOS simulator.
- Selecting a real library game now downloads a local session copy and opens a
  generic Libretro gameplay view. Its core resolver uses RomM's EmulatorJS
  catalogue as the baseline. GB/GBC uses the pinned Gambatte core;
  SNES uses bsnes, Genesis uses BlastEm, and Master System/Game Gear use Gearsystem.
  Other mapped EmulatorJS cores deliberately show a clear
  missing-core error before a ROM is downloaded until each core has passed the
  project’s source, licensing, tvOS build, and runtime-qualification gates.
- The current simulator target is Apple TV 4K (3rd generation), tvOS 26.5,
  UDID `BCCE399E-3715-4F79-A699-B51C6FF725CB`. The only RomM app installed
  there is `games.channel3.atv`; it was cleanly reinstalled and relaunched after
  the current changes. Do not use the physical Apple TV for this work unless the
  product direction changes.

- The shared Swift suite passed (17 checks) after the above changes, including a
  ROM-download URL-escaping test. The Debug tvOS simulator build also succeeded.

- No real Apple TV hardware validation yet. This is the release gate for controller
  behavior, audio output, video pacing, interruption handling, and deployed builds.
- The 8BitDo Select/Options mapping has not been confirmed. The app now has one
  listener, so the next test can distinguish an app bug from a controller/OS exposure
  limitation.
- Audio frames are submitted by the libretro host, but audible output has not been
  conclusively validated in the user's test environment.
- The controller implementation is a prototype, not yet the full
  `ControllerRegistry`/ownership state machine specified in
  [`controller-support.md`](controller-support.md).
- Pairing and library contracts are implemented against the pinned RomM 5.0.0 source and
  fixture-tested, but an approval has not yet been completed against the user's real
  account. Local-login/OIDC approval, granted-scope behavior, token revocation, and
  real-library artwork should be exercised next on the live install.
- Browsing now runs card → ROM detail → Play (build 32), with core-aware file
  selection and a streamed download that reports progress. ROM network
  acquisition and gameplay work. Battery-save (SRAM) sync, save-state (`/api/states`)
  sync, play-session/play-history writes, and device-aware negotiation are all
  implemented and shipped (builds 15–27); tvOS session files are session-scoped and
  cleaned up automatically. The GB/GBA "launch crash" was resolved in build 28: RomM
  serves many library files as `.zip`, and the download went straight into
  `retro_load_game`, which has no unarchiver, so every zipped game failed. The launch
  path now expands the playable entry (`Channel3Domain.ROMArchive`) before handing content
  to the core — see [`rom-acquisition-and-storage.md`](workstreams/rom-acquisition-and-storage.md).
- Hostname discovery depends on the LAN resolving `romm` through a DHCP-provided DNS
  search domain or publishing `romm.local` through mDNS. A Docker
  `container_name: romm` alone is only a Docker-network name and does not advertise
  the host to Apple TV clients.
- Emulator tests cover the deterministic fixture and lifecycle preconditions, not a
  full real-core hardware matrix.
- TestFlight build 10 exposed missing dSYMs for all 23 bundled core frameworks. Build
  11 has 24 core frameworks and the same symbol-publication gate remains. This
  does not block beta distribution, but a production crash inside a core cannot be
  fully symbolicated. The required build, UUID-validation, and archive checks are
  documented in [`core-build-learnings.md`](core-build-learnings.md#next-release-task-generate-matching-core-dsyms).

## Next steps

_Completed and removed from this list: bundled-core dSYM generation/archival (done in
build 23), saves + play-history sync (SRAM, save-state, sessions — builds 15–27), the
GB/GBA "launch crash" (build 28 — zipped ROMs went straight into `retro_load_game`,
which has no unarchiver; the launch path now expands archives via `Channel3Domain.ROMArchive`
before handing content to the core), and native ROM details + Play handoff (build 32 —
detail screen, core-aware file selection, streamed downloads with progress, and
shaded unselectable cards for platforms with no bundled core; real-hardware focus
and download qualification folded into #2/#4 below)._

1. **Re-test controller capture in the updated simulator build.** In Controller
   Mapping, choose Detect Select and press the intended `-`/View control. Record the
   raw callback count, element name, and whether a binding is selected. If it remains
   absent, capture the exact controller model and test its supported connection/profile
   mode; do not treat the Share/Capture control as Select.
2. **Run the controller test on a physical Apple TV.** Confirm A/B/X/Y, D-pad,
   Start, Select, remote Back, and the rule that B never exits gameplay. Exercise
   connect/disconnect and resume behavior, plus the build-25 button-remapping UI with a
   physical controller (real-hardware qualification of remapped input is still outstanding).
   Runnable checklist: [`controller-hardware-test.md`](controller-hardware-test.md).
3. **Finish the gameplay control plane.** The pause overlay (Resume, Reset with
   confirmation, Exit; remote Back preserved, gamepad B never leaves the app) shipped in
   build 29. Remaining: qualify it on a physical Apple TV, and revisit "Change Controller"
   once controller assignment is reworked in #5.
4. **Complete the audio/device spike.** Confirm audible output, route changes,
   interruption behavior, and repeated launch/exit stability on real Apple TV.
5. **Harden shared input architecture.** Replace the prototype provider with the
   registry, normalized snapshots, neutral-input latch, mapping persistence by
   controller layout family, and automated mapping tests described in
   [`controller-support.md`](controller-support.md). Mapping-persistence redesign
   (key by platform button-set × controller family, not per core):
   [`controller-mapping-schema.md`](controller-mapping-schema.md).
6. **Qualify the build-32 library flow on a physical Apple TV.** Confirm that
   returning from the ROM detail screen restores the originating card's focus and
   grid position, that a `.disabled` unplayable card is genuinely skipped during
   focus traversal without stranding focus at a row edge, and that download
   progress advances smoothly against the real server over LAN (including Cancel
   mid-transfer leaving no `.partial` file behind).
7. **Extract shared features into the iOS/iPadOS shell.** The iOS target still stops at a
   thin shell; port the tvOS library and gameplay UI onto the shared packages.
   Per `library-experience.md`, iPhone/iPad may expose Downloads and manual
   Download actions that tvOS deliberately does not — the new streaming
   `downloadROMFile` progress reporting is the piece that makes those possible.

## Local-content rule

Use only content you are authorized to use for manual testing. Real ROM files are
intentionally ignored by Git and must never be added to the app bundle, repository,
fixtures, or CI artifacts. Use the simulator Documents directory only for temporary
local testing.
