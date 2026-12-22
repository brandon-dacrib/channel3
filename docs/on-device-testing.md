# On-device core testing on the Apple TV

The simulator shares the Mac filesystem and relaxes several device rules, so it
cannot qualify controller routing, audio timing, lifecycle, or — as this
document is mostly about — libretro core behavior on real hardware. This guide
covers running the app's XCTest suites on a paired Apple TV, including a
server-ROM gameplay test that exercises cores with real content.

## Quick start

```bash
# All-core lifecycle/load smoke suite on the paired Apple TV.
TVOS_DEVICE_ID=00008110-000528880E2A801E \
  bash Scripts/test-tvos-device-cores.sh

# Also run the server-ROM gameplay test (downloads real ROMs, steps frames).
ROMM_ORIGIN=https://romm.example ROMM_TOKEN=… \
  TVOS_DEVICE_ID=00008110-000528880E2A801E \
  bash Scripts/test-tvos-device-cores.sh
```

Paired test device: **"Living Room" Apple TV 4K (3rd gen)**. Use the **UDID**
`00008110-000528880E2A801E` — that is the identifier `xcodebuild` accepts.
`xcrun devicectl list devices` reports a *different* one for the same machine
(the CoreDevice UUID `2689CF01-CD58-5851-8F83-F68421C44B03`), and passing that
one fails with `Unable to find a destination matching the provided destination
specifier` even while the Apple TV is awake and connected. List the identifiers
`xcodebuild` will actually accept with:

```bash
xcodebuild -project Channel3.xcodeproj -scheme Channel3 -showdestinations
```

If a run reports the destination as `unavailable`, the Apple TV has slept — wake
it with the remote and re-run. If it is awake and still not found, work through
the preconditions below; the usual cause is that Xcode.app is not running.

Environment knobs (all optional except `TVOS_DEVICE_ID`):

| Variable | Default | Purpose |
| --- | --- | --- |
| `TVOS_DEVICE_ID` | — (required) | CoreDevice identifier of the paired Apple TV. |
| `TVOS_CORE_TEST_BUNDLE_IDENTIFIER` | `games.channel3.atv.coretest` | Installs the test host **alongside** the TestFlight app rather than over it. |
| `TVOS_CORE_TEST_DERIVED_DATA` | `$TMPDIR/channel3-tvos-core-tests` | Build products location (keep outside synced folders). |
| `TVOS_DEVELOPMENT_TEAM` | `CSDN779BKK` | Signing team (the test targets carry none of their own). |
| `TVOS_CORE_TEST_SELECTION` | both smoke + server-ROM classes | `-only-testing:` selection to narrow/widen the run. |
| `ROMM_ORIGIN` | unset | RomM server URL for `ServerRomGameplayTests`; unset ⇒ that test skips itself. |
| `ROMM_TOKEN` | unset | **Preferred** auth: a RomM bearer token, used directly. |
| `ROMM_USERNAME` / `ROMM_PASSWORD` | unset | Fallback auth: password grant against `/api/token`, used only when `ROMM_TOKEN` is absent. |

> **An Apple TV already signed in to RomM does not authenticate this test.** The
> test host installs under its own bundle identifier (`games.channel3.atv.coretest`)
> so it sits *alongside* the real app instead of replacing it, and that separation
> also puts the paired app's Keychain out of reach. The suite authenticates on its
> own, which is why it needs a token or credentials regardless of how the device is
> configured. Prefer `ROMM_TOKEN`: the script bakes whatever it is given into the
> test bundle's Info.plist, and a revocable token belongs there in a way an account
> password does not.

## Preconditions: exactly what must be true before a device run

Work through these in order. Each step has a command that either passes or tells
you which one failed — do not skip to the script and read the error backwards.

**1. The Apple TV is awake and on the same network as the Mac.**
It sleeps aggressively; a sleeping Apple TV is the single most common cause of a
failed run. Wake it with the remote and confirm:

```bash
xcrun devicectl list devices | grep 'Living Room'
```

Must report `available (paired)`. If it reports `unavailable` or is absent, the
device is asleep, on another network, or unpaired.

**2. Developer mode is enabled and the OS is known.**

```bash
xcrun devicectl device info details --device "$TVOS_DEVICE_ID" \
  | grep -E 'developerModeStatus|osVersionNumber'
```

`developerModeStatus: enabled` is required. Enable it on the Apple TV under
**Settings → General → Developer** (the menu appears only after Xcode has tried
to use the device at least once).

**3. `xcodebuild` can see the device — not just `devicectl`.**
These are different discovery mechanisms and they disagree regularly. This is
the check that matters, because the script uses `xcodebuild`:

```bash
xcodebuild -project Channel3.xcodeproj -scheme Channel3 -showdestinations \
  | grep "$TVOS_DEVICE_ID"
```

If `devicectl` lists the device but this does not, `xcodebuild` reports
`Unable to find a destination matching the provided destination specifier` even
though the Apple TV is powered on and looks healthy.

**The cause is almost always that Xcode.app is not running.** These are two
independent transports:

| Layer | Tool | Needs Xcode running? |
| --- | --- | --- |
| CoreDevice | `xcrun devicectl list devices` | No — reports `available (paired)` regardless |
| DVT | `xcrun xctrace list devices`, `xcodebuild` | **Yes**, for a network-paired device |

A powered-on Apple TV therefore reads as `available` to `devicectl` and sits
under `== Devices Offline ==` in `xctrace` at the same time. `xctrace` is the
diagnostic that matters, because it shares its device layer with `xcodebuild`:

```bash
xcrun xctrace list devices | grep -A5 '^== Devices$'
```

The Apple TV must appear under `== Devices ==`, not `== Devices Offline ==`.

Fixes, in order:

1. **Open Xcode and leave it open for the whole run.** Closing it drops the
   device mid-test.
2. **Window → Devices and Simulators** (⇧⌘2) — confirm "Living Room" is
   connected, with no "preparing" badge. First-time and post-OS-update pairings
   copy a symbol set to the Mac and the device is genuinely unusable until that
   finishes, which can take minutes.
3. Re-pair: **Settings → Remotes and Devices → Remote App and Devices** on the
   Apple TV, then connect from Xcode.

The two layers also use different identifiers for the same Apple TV —
CoreDevice `2689CF01-CD58-5851-8F83-F68421C44B03` versus DVT/UDID
`00008110-000528880E2A801E`. If `-destination id=` is rejected with the
CoreDevice UUID once the device is online, try the UDID.

**4. Signing works for a device build.** The test targets carry no team of their
own; the script passes `DEVELOPMENT_TEAM` (default `CSDN779BKK`) and
`-allowProvisioningUpdates`. A signing failure here surfaces as a build error
naming a provisioning profile, not as a device problem.

**5. Credentials, only if you want the server-ROM suite.** Without
`ROMM_ORIGIN`/`ROMM_USERNAME`/`ROMM_PASSWORD` that test skips itself and the run
still reports success — a green run proves nothing about cores unless the log
shows `==> baked ROMM_ORIGIN into the test bundle Info.plist`.

**6. The paired RomM server has at least one ROM per bundled platform.**
`ServerRomGameplayTests` now fails when a bundled, non-firmware-blocked core has
no matching ROM, so a thin library reports as a coverage failure. That is
intentional: an untested core must not read as a passing one.

### Reading the result

A run is only meaningful if the output contains all three of:

- `==> forwarded`/`==> baked` lines for each credential (else the suite skipped),
- `[ServerRomGameplayTests] exercised:` naming each core and its frame count,
- no `no server ROM for …` coverage failure.

## Why a plain `xcodebuild test` cannot install on device

`Scripts/test-tvos-device-cores.sh` is a three-step pipeline, not a single
`xcodebuild test`, because the test-action build trips two device-only faults
that the simulator hides (it shares the Mac filesystem). When the test action
builds a *testable* app, Xcode links the EmulatorKit Swift package product —
used by both the app target and the test bundle — as a **dynamic framework**,
`EmulatorKit_-<hash>_PackageProduct.framework`, and:

1. **Duplicate bundle id.** The framework's `CFBundleIdentifier` is
   `$(PRODUCT_BUNDLE_IDENTIFIER)` — identical to the app's — so `installd`
   rejects the install with `DuplicateIdentifier` (`MIInstallerErrorDomain`
   code 57). This happens with *any* app bundle id; it is the dynamic framework,
   not the `.coretest` override, that causes it. Since Xcode 27 the embedded
   `Channel3Domain.framework` carries the app's identifier too, so the fault
   is not confined to frameworks named `*PackageProduct`.
2. **Wrong rpath.** The app binary's only useful `LC_RPATH` points at the build
   machine's `.../Build/Products/*/PackageFrameworks` directory instead of
   `@executable_path/Frameworks`, so on device dyld cannot find the embedded
   framework and the test runner crashes at launch:
   `dyld: Library not loaded: @rpath/EmulatorKit_...` → "Early unexpected exit".

Neither has a build-setting toggle. The script works around both:

1. `xcodebuild build-for-testing` (Release, `ENABLE_TESTABILITY=YES`, so
   `@testable import Channel 3` still works while matching the shipping archive's
   static core linkage).
2. For every embedded framework whose id collides with the app's (the
   `*PackageProduct.framework` bundles and, since Xcode 27,
   `Channel3Domain.framework`), rewrite the id (append a suffix taken from the
   framework's name) and `codesign --force` it; then
   `install_name_tool -add_rpath @executable_path/Frameworks` on the app binary
   and re-seal the app (`codesign --force --preserve-metadata=…`).
3. `xcodebuild test-without-building` to install and run.

(A subtle trap: the script's signing-identity probe must not pipe
`codesign … | awk` under `set -o pipefail` — the closed pipe raises SIGPIPE and
silently aborts the script right after build-for-testing. Write codesign output
to a temp file first.)

## Passing runtime config to an on-device test

On a real device, the system **strips launch environment variables and launch
arguments** from an app it launches, so values injected into the xctestrun
(`EnvironmentVariables`, `CommandLineArguments`) reach the test **only on the
simulator** — on device the test sees nothing and skips. The mechanism that
survives is the **test bundle's Info.plist**: the script writes
`ROMM_ORIGIN`/`ROMM_USERNAME`/`ROMM_PASSWORD` into
`Channel3Tests.xctest/Info.plist`, re-signs the xctest, and re-seals the app.
`ServerRomGameplayTests` reads them via a fallback chain — process environment,
then `UserDefaults`, then `Bundle.object(forInfoDictionaryKey:)`. The two test
lengths travel the same way: `TVOS_AUDIO_SYNC_SECONDS` (the PlayStation audio
test, default 60) and `TVOS_AUDIO_ROUTE_SECONDS` (`AudioOutputDeviceTests`,
default 20), as does `TVOS_AUDIO_LEGACY_PROBE`, which un-skips that suite's
replay of the build 53–57 queue accounting.

## Wake the Apple TV first

A sleeping Apple TV accepts the install and launches the test host, but the app
never reaches the foreground. Anything timed against real audio hardware is
then meaningless: the engine reports that it is running while the hardware
pulls audio in bursts, about a third of real time, and the result reads as a
badly broken output (`audio-learnings.md` §9). Whether the core suites are
affected has not been checked. Nothing in
`devicectl` wakes the device — press a button on the remote. The script prints
a warning when `devicectl device info displays` reports `backlight is off`, and
`AudioOutputDeviceTests` fails itself as a void run if the app was not active
throughout.

Credentials come only from the caller's environment; they are written into the
built test bundle under the derived-data path (`/tmp`) and are **never
committed**. Nothing writes them into the repository.

## Running the same suites on the simulator

`Scripts/test-tvos-simulator-cores.sh` runs both suites on the tvOS simulator:

```bash
ROMM_ORIGIN='https://your-romm' ROMM_USERNAME=you ROMM_PASSWORD=… \
  bash Scripts/test-tvos-simulator-cores.sh
```

It needs none of the device script's install workarounds, but it is still a
three-step pipeline for one reason: **xcodebuild does not forward the shell
environment to the test runner.** The credentials go into the generated
`.xctestrun` and the run then reads from that file via `-xctestrun`. Passing
`-project`/`-scheme` to `test-without-building` instead makes xcodebuild
*regenerate* the `.xctestrun` from the scheme, silently discarding the injected
credentials — the test skips itself and the run still reports success, which is
the failure mode to watch for. (`TEST_RUNNER_*` build settings do not reach an
app-hosted test bundle either.)

Use the simulator to answer "does this core draw a picture?" — emulation logic
is deterministic and identical, so a core that renders black on hardware renders
black here, and iteration is far faster. Do **not** use it to qualify a core:
the faults that motivated the device suite (the Beetle PCE Fast main-thread
stack overflow, the reported GB/GBA launch crash) are device-only by nature.

## The test suites

- **`Channel3Tests/BundledCoreSmokeTests`** — content-free per-core qualification.
  `testEveryBundledCoreLoadsAndInitializes` loads and initializes all 24 bundled
  cores; `testGameBoyFamilyCoresEnterLoadRoutineWithoutCrashing` and
  `testTurboGrafxCoreEntersLoadRoutineWithoutStackOverflow` enter `retro_load_game`
  with disposable ROM-shaped fixtures. These catch packaging, linkage, ABI, and
  stack faults without any ROM content.
- **`Channel3Tests/AudioOutputDeviceTests`** — content-free and silent: the real
  `LibretroAudioPlayer` on the device's audio route, fed silence at NES timing
  for 20 s. It prints the route and its latency and asserts the queue neither
  overflows nor runs dry. Needs no credentials; needs the device awake.
  `TVOS_CORE_TEST_SELECTION=-only-testing:Channel3Tests/AudioOutputDeviceTests`.
- **`Channel3Tests/ServerRomGameplayTests`** — real-content integration. It
  authenticates to RomM (OAuth2 password grant, `POST /api/token`), lists ROMs
  (`GET /api/roms?with_files=true`), downloads one ROM per bundled core
  (`GET /api/roms/{fileID}/files/content/{name}`), and steps 180 frames per game
  on device. Nothing is bundled or committed — ROMs are streamed at runtime,
  exactly as the app does, so the RomM homebrew/open test ROMs stay off the repo.
  It picks one representative game per core, skips firmware-only cores
  (`pcsxRearmed`, `melonds`, `opera`, `mednafenPcfx`, `mednafenSaturn`), and a
  crash inside any core aborts the run and names the offending platform.

## RomM API notes (learned while wiring the test)

- Auth: `POST /api/token` with `grant_type=password&username=…&password=…&scope=roms.read platforms.read`
  returns a Bearer JWT (`access_token`, ~30-min expiry) plus a refresh token.
  Most API routes also accept HTTP Basic auth directly.
- A raw 64-hex "secret key" is RomM's server-side JWT **signing** secret
  (`AUTH_SECRET_KEY`), not a client credential — sending it as a Bearer 500s
  (the server throws decoding it); it is not usable as an access token.
- RomM platform `slug`s are short and unhyphenated (`atari2600`, `gamegear`,
  `sms`, `tg16`, `psx`, `gb`, `gba`, `genesis`, `snes`, `nes`, `sega32`).
  `bundledCore(forRomMPlatformSlug:)` must match those forms — see
  `testCurrentRomMShortPlatformSlugsMapToBundledCores`, which since build 42 pins
  RomM's whole EmulatorJS slug table; the matrix is `docs/platform-support.md`.

## Game Boy / GBA "crash on launch" — investigation status

Reported: Game Boy, Game Boy Color (Gambatte) and Game Boy Advance (mGBA) crash
immediately on launch for some users. Findings so far:

- On device, all 24 cores pass init/deinit, and Gambatte/mGBA enter
  `retro_load_game` cleanly (content-free probes).
- On device, `ServerRomGameplayTests` ran real ROMs through **eight** cores,
  including Gambatte and mGBA, stepping 180 frames each with **no crash**. So the
  cores themselves are sound on hardware; the fault is **not** a general core bug.
- The crash is therefore triggered by something the tests do not yet replicate:
  most likely the app's **gameplay-startup resume path** (`startGameplay` primes
  a frame then `loadState` an EmulatorJS/RomM save state via RASTATE-unwrapped
  `retro_unserialize` — an incompatible state could crash immediately on launch),
  or **specific commercial ROM content** (mapper/save-type) absent from the
  homebrew test ROMs. The RomM homebrew GB/GBA games carry no saves or states, so
  the resume path is currently untested.
- Most direct next signal: a **symbolicated crash log** from an affected launch
  (Xcode → Organizer → Crashes for the current build, or Devices → the Apple TV →
  View Device Logs). Release builds ship `dwarf-with-dsym` and every build uploads
  25 dSYMs (app + 24 cores), so crash frames symbolicate into the core frameworks.
- Aggregate signal: the `gameplay_started` analytics event (build 26+) fires on
  the first rendered frame, so a core with `core_launched` counts but no
  `gameplay_started` is crashing on startup for that platform.
