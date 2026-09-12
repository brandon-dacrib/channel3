# romm5 tvOS prototype

An independent community client for a RomM 5 server you operate. This is not an
official or endorsed RomM application. The tvOS app is a prototype; the iOS/iPadOS
target is currently a shell.

Distribution and public-repository preparation are tracked in
[`docs/distribution-readiness.md`](docs/distribution-readiness.md). App Store and
external TestFlight remain gated. See [Contributing](CONTRIBUTING.md),
[Security](SECURITY.md), and [Privacy information](PRIVACY.md).

This repository contains runnable Apple TV and iOS/iPadOS SwiftUI targets backed by a
shared RomM library client and libretro frontend. ROM content is requested from the
paired RomM server; the apps do not bundle ROM images or download executable cores at
runtime.

For the implemented prototype, verified behavior, open hardware findings, and prioritized
next steps, see [`docs/current-status.md`](docs/current-status.md).
The server connection discovery design and verified DHCP/TLS behavior are documented in
[`docs/server-discovery.md`](docs/server-discovery.md).

## License and attribution

romm5 is licensed under `AGPL-3.0-only`; see [`LICENSE`](LICENSE). The app
uses the RomM isotipo from RomM's tagged `5.0.0` source with attribution and
provenance recorded in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
That notice also records the separate terms for every bundled emulator core.

The current 24-core tvOS bundle is **not cleared for paid App Store or external
TestFlight distribution**. See the commercial determination, exact license links,
Apple-terms analysis, release checklist, and conditional App Store description in
[`docs/app-store-license-review.md`](docs/app-store-license-review.md).

## Build locally

Use Xcode 16.4 or newer with a tvOS SDK and Apple TV Simulator runtime installed;
the deployment target is tvOS 18. Install XcodeGen to regenerate the iOS project.
Local release verification uses Xcode 26.6. Build scripts also require Python 3
and ripgrep (`brew install ripgrep`). Every emulator core is a
pinned Git submodule under `Vendor/`, so initialize submodules after cloning:

```bash
git submodule update --init --recursive
bash Scripts/ci-build.sh
```

`ci-build.sh` builds the bundled cores, an unsigned arm64 tvOS device app, the iOS
targets, and unit tests. For the fastest inner loop, run the shared-package tests
directly:

```bash
swift test --package-path Packages/Romm5Shared
```

A real Apple TV is still required to validate controller behavior, audio/video
timing, signing, and deployment.

The simulator CI suite executes the lifecycle smoke test for every bundled
core and the TurboGrafx load-entry regression probe. Run that same suite on a
dedicated paired Apple TV (not the day-to-day/TestFlight device) to catch
hardware-only faults:

    TVOS_DEVICE_ID='<Apple TV identifier from xcrun devicectl list devices>' \
      bash Scripts/test-tvos-device-cores.sh

The script uses the separate games.romm.romm5.coretest bundle identifier by
default. Schedule it on a dedicated Mac + Apple TV runner for continuous
hardware qualification; GitHub-hosted macOS runners cannot reach local tvOS
hardware.

`Romm5iOS.xcodeproj` is generated from the XcodeGen spec `project-ios.yml`; edit the
spec and regenerate with `xcodegen generate --spec project-ios.yml` rather than
hand-editing the project.

## Reproducible CI

`.github/workflows/tvos.yml` uses the `macos-15` image with Xcode 16.4 (build 16F6) selected
explicitly and verifies that exact toolchain before compiling. It installs ripgrep
for the build scripts and builds emulator cores from pinned source, without
downloading prebuilt core binaries.

Xcode resolves the Aptabase Swift SDK at the revision in `Package.resolved`, so a
fresh build also requires network access to that source dependency. Run
`python3 Scripts/check-public-source-pins.py` to check anonymous access to pinned
sources, and `gitleaks git --redact --log-opts='--all' .` before publication.
The exact-source packaging and extraction procedure is in the readiness document.

## Libretro cores

Every core is built from source out of a `Vendor/` Git submodule pinned to an exact
commit; the build scripts assert the checked-out SHA and fail on any mismatch. The
apps never download executable cores at runtime. `Scripts/build-libretro-cores.sh` is
the table-driven builder that produces the full bundle into `.build/cores`; Gambatte,
FCEUmm, and BlastEm have dedicated scripts. Per-core provenance — repository, commit,
license, and artifact names — is recorded in `LibretroCores/*-core.json`, summarized in
[`LibretroCores/NOTICE.md`](LibretroCores/NOTICE.md), and rolled up in
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Snes9x and Genesis Plus GX were removed over commercial-use prohibitions and replaced
by bsnes (SNES), BlastEm (Genesis/Mega Drive), and Gearsystem (Master System, Game
Gear, SG-1000). Nintendo 64 and PSP are deliberately unsupported because their cores
require GPU hardware rendering the software frontend cannot host.
