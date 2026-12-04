# Channel 3

A native Apple TV client for a [RomM](https://romm.app) 5 server you run
yourself. Pair the Apple TV with your server by device code, browse your library
from the couch, and play supported titles with a game controller through
bundled, source-built [libretro](https://www.libretro.com) cores.

Channel 3 is an independent community project. It is not an official or endorsed
RomM application. Apple TV is the only supported platform.

The app never bundles ROM images, BIOS/firmware, or a game catalogue, and it never
downloads executable code at runtime. Every emulator core is compiled from a
pinned open-source revision and embedded in the signed app bundle. Game files are
requested only from the RomM server the user has paired with.

## Status

Version 1.0 (build 44) was submitted to Apple App Review on September 16, 2026
and is tagged `v1.0` in this repository. Distribution and public-repository
preparation are tracked in
[`docs/distribution-readiness.md`](docs/distribution-readiness.md); the
external TestFlight and App Store gates recorded there are not cleared by the
tag. What is implemented and verified, the open hardware findings, and the
prioritized next steps are in [`docs/current-status.md`](docs/current-status.md).

## Requirements

| Requirement | Notes |
| --- | --- |
| macOS with Xcode 16.4 or newer | tvOS 18 SDK and an Apple TV Simulator runtime installed. CI pins Xcode 16.4; the maintainer's release builds use Xcode 26.6. |
| Python 3 and ripgrep | Used by the build scripts: `brew install ripgrep` (Python 3 ships with Xcode's command line tools). |
| Network access on first build | Xcode resolves the Aptabase Swift SDK at the revision in `Package.resolved`. |
| An Apple TV 4K (3rd generation) | Optional. Only needed to validate controller routing, audio/video timing, lifecycle, and signing. A paid Apple Developer account is required to install on a device. |
| A RomM 5 server | Needed to actually browse and play. The app pairs with the server; it does not work standalone. |

## Build locally

### 1. Clone with submodules

Every emulator core is a Git submodule under `Vendor/` pinned to an exact
commit. The build scripts assert the checked-out SHA and fail on any mismatch,
so a clone without submodules cannot build.

```bash
git clone --recurse-submodules git@github.com:brandon-dacrib/channel3.git
cd channel3
# or, for an existing clone:
git submodule update --init --recursive
```

Core builds clean their vendor source trees before compiling. Keep any local
core work in a patch (see `Patches/`) rather than in the submodule checkout.

### 2. Run the shared-package tests

The fastest inner loop needs nothing beyond Xcode's toolchain. It exercises the
RomM API client, the emulation frontend, the domain layer, and the C shims:

```bash
swift test --package-path Packages/Channel3Shared
```

### 3. Build and run in Xcode

1. Open `Channel3.xcodeproj`.
2. Select the **Channel3** scheme and an **Apple TV 4K (3rd generation)**
   simulator destination.
3. Press Run.

The first build takes a while: an Xcode build phase
(`Scripts/embed-libretro-cores.sh`) compiles any core that is missing from
`.build/cores`, embeds the framework allowlist, and packages the legal
notices and provenance manifests. Later builds reuse the compiled cores.

**Signing.** The project is set to automatic signing with the maintainer's team.
To run it under your own account, change the team in the target's *Signing &
Capabilities* tab (or pass `DEVELOPMENT_TEAM=<your team ID>` on the `xcodebuild`
command line). Simulator builds still need a signing identity: an unsigned
simulator app cannot use the Keychain, so pairing fails with a `-34018` error.
Unsigned builds are fine for compiling and for the test suites that CI runs.

### 4. Build from the command line

The full CI recipe builds the cores, an unsigned arm64 tvOS device build, and
the simulator Debug build with the app and UI tests:

```bash
bash Scripts/ci-build.sh
```

The individual steps, if you want just one of them:

```bash
# Cores only, into .build/cores
bash Scripts/build-gambatte-core.sh    # Game Boy / Game Boy Color
bash Scripts/build-fceumm-core.sh      # NES
bash Scripts/build-blastem-core.sh     # Genesis / Mega Drive
bash Scripts/build-libretro-cores.sh   # every other core (table-driven)

# Simulator app + UI tests (unsigned)
xcodebuild -project Channel3.xcodeproj -scheme Channel3 -configuration Debug \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation),OS=latest' \
  CODE_SIGNING_ALLOWED=NO test
# Narrow to one test class with, for example:
#   -only-testing:Channel3UITests/GameplayFullscreenUITests
```

If your checkout lives in a folder synced by iCloud (such as `~/Documents`),
Finder metadata can make `codesign` reject the build with a "detritus" error.
Passing `-derivedDataPath /tmp/channel3-derived` to `xcodebuild` avoids it.

### 5. Pair with a server

On first launch the app asks for a server. Enter the address of your RomM 5
server (or let it find one on the local network; see
[`docs/server-discovery.md`](docs/server-discovery.md) for how the `romm`
hostname is resolved), start pairing, and approve the code shown on the Apple
TV from a browser signed in to RomM. The Apple TV only ever stores a scoped
device token, in the Keychain.

### 6. Run on a real Apple TV

Xcode can install and run the app on a paired Apple TV in the usual way once the
team is yours. To run the core smoke and server-ROM gameplay suites on the
device, use the dedicated script; plain `xcodebuild test` cannot install the
test bundle on a real Apple TV because of how SwiftPM dynamic frameworks are
packaged (explained in
[`docs/on-device-testing.md`](docs/on-device-testing.md)):

```bash
TVOS_DEVICE_ID='<identifier from: xcrun devicectl list devices>' \
  bash Scripts/test-tvos-device-cores.sh
```

The script uses the separate `games.channel3.atv.coretest` bundle identifier by
default so it never disturbs the app installed for daily use. Xcode must be
running for `xcodebuild` to see the device. Use a dedicated test Apple TV rather
than the one holding your TestFlight install; GitHub-hosted macOS runners
cannot reach local tvOS hardware.

## Tests

| Suite | Command | What it covers |
| --- | --- | --- |
| Shared package | `swift test --package-path Packages/Channel3Shared` | RomM client, discovery, emulation frontend, domain logic (XCTest + Swift Testing). |
| App and UI tests | the `xcodebuild … test` command above | Simulator lifecycle smoke test for every bundled core, the TurboGrafx load-entry regression, and the ten-foot UI flows. |
| Release scripts | `bash Scripts/test-bump-build-number.sh` and `python3 Scripts/test-release-readiness.py` | Build-number and release-payload checks (both also run at the top of `ci-build.sh`). |
| On-device cores | `Scripts/test-tvos-device-cores.sh` | Hardware-only faults; see above. |

Tests never contain ROM content. On-device suites use content-free probes;
anything that needs a real ROM pulls it from the paired RomM server at runtime,
exactly as the app does.

## Project layout

| Path | Contents |
| --- | --- |
| `Channel3/` | The tvOS app: server setup and discovery, device pairing, the library UI, controller routing and settings, gameplay. |
| `Packages/Channel3Shared/` | Local Swift package: `Channel3API` (RomM 5 client and discovery), `EmulatorKit` (libretro host), `Channel3Domain`, and the C shims. |
| `Channel3Tests/`, `Channel3UITests/` | App and UI test bundles. `Tests/` holds a C fixture for the dSYM pipeline script test. |
| `Vendor/` | Pinned libretro core submodules. |
| `Patches/` | Patches applied on top of vendor sources during core builds. |
| `LibretroCores/` | Per-core provenance manifests (`*-core.json`) and the rolled-up `NOTICE.md`. |
| `Scripts/` | Core builders, CI recipe, release tooling, device test runner, brand-art generator. |
| `docs/` | Design, status, learnings, platform matrix, release workflow, and the legal package under `docs/legal/`. |

Before changing anything, read [`CLAUDE.md`](CLAUDE.md) (the layering rules
and the docs to know), [`docs/coordination.md`](docs/coordination.md), and the
learnings documents relevant to the area. Two rules are binding for every
change: all emulation goes through EmulatorKit's frontend, and every third-party
source, core, or copied reference is recorded in
[`docs/license.md`](docs/license.md) in the same change.

## Libretro cores

Every core is built from source out of a `Vendor/` Git submodule pinned to an
exact commit. `Scripts/build-libretro-cores.sh` is the table-driven builder
that produces the full bundle into `.build/cores`; Gambatte, FCEUmm, and BlastEm
have dedicated scripts. Per-core provenance (repository, commit, license, and
artifact names) is recorded in `LibretroCores/*-core.json`, summarized in
[`LibretroCores/NOTICE.md`](LibretroCores/NOTICE.md), and rolled up in
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Snes9x and Genesis Plus GX were removed over commercial-use prohibitions and
replaced by bsnes (SNES), BlastEm (Genesis/Mega Drive), and Gearsystem (Master
System, Game Gear, SG-1000). Nintendo 64 and PSP are deliberately unsupported
because their cores require GPU hardware rendering the software frontend cannot
host. The full supported/blocked/unsupported matrix, with RomM's platform slugs
and the reason behind every gap, is in
[`docs/platform-support.md`](docs/platform-support.md). Read
[`docs/core-build-learnings.md`](docs/core-build-learnings.md) before touching
the core builds.

## Reproducible CI

`.github/workflows/tvos.yml` uses the `macos-15` image with Xcode 16.4 (build
16F6) selected explicitly and verifies that exact toolchain before compiling.
It installs ripgrep for the build scripts and builds emulator cores from pinned
source, without downloading prebuilt core binaries.

Before publishing, run `python3 Scripts/check-public-source-pins.py` to confirm
anonymous access to every pinned source, and
`gitleaks git --redact --log-opts='--all' .` for secret scanning (the allowlist
is in `.gitleaks.toml`). The exact-source packaging and extraction procedure is
in the readiness document.

## App Review server

A temporary, public RomM 5 server exists for Apple App Review, filled with
homebrew and public-domain titles only.

| | |
| --- | --- |
| Status | Up since 2026-09-16, library loaded (167 homebrew titles, 13 platforms) |
| Server URL | `https://review.channel3.games` (Cloudflare Worker in front of `https://channel3-review.longhair-tet.ts.net`, which still works) |
| Reviewer username | `appreview` |
| RomM version | 5.4.1 (5.2.0 until the server was upgraded) |

The reviewer password is **not** stored in this repository. The authoritative
copy is the `reviewer-password` key in the `romm-review-secrets` Kubernetes
Secret; it also lives in the App Review notes in App Store Connect. The
reviewer account is a non-admin RomM user. Reviewer-facing pairing steps are in
[`APPLE-TESTING.md`](APPLE-TESTING.md). Stand-up, account bootstrap, and
tear-down steps are maintained in the maintainer's private infrastructure
repository; a rebuild generates a new password.

## License and attribution

Channel 3 is licensed under `AGPL-3.0-only`; see [`LICENSE`](LICENSE). The app
icon, top shelf images, and in-app mark are original work generated by
[`Scripts/make-brand-art.swift`](Scripts/make-brand-art.swift) and carry no
third-party material. [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)
records that, and the separate terms for every bundled emulator core.

The 25-core tvOS bundle (24 playable; Mupen64Plus-Next is embedded for
qualification only) is not yet cleared for paid App Store or external
TestFlight distribution. The counsel-ready legal package, including the current
gap register and the App Store submission material, is in
[`docs/legal/README.md`](docs/legal/README.md).

See also [Contributing](CONTRIBUTING.md), [Security](SECURITY.md), and
[Privacy information](PRIVACY.md).
