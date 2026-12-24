# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Channel 3 is a native Apple TV (tvOS) emulation frontend for a paired [RomM](https://romm.app) 5 server. Apple TV is the only supported platform — the former iOS/iPadOS shell target was removed during the September 14, 2026 renames (romm5 -> Bezel -> Channel 3; Bezel was dropped the same day over a trademark conflict, see `docs/legal/trademark.md` §3.1). Games run through bundled, source-built libretro cores; the app never bundles ROM images or downloads executable cores at runtime. Licensed AGPL-3.0-only.

## Commands

```bash
# Fastest test loop — shared package unit tests (XCTest + Swift Testing)
swift test --package-path Packages/Channel3Shared

# Full CI build: builds Gambatte core, tvOS Release device build, and the tvOS
# simulator Debug build + app tests (all unsigned)
bash Scripts/ci-build.sh

# tvOS app/UI tests directly
xcodebuild -project Channel3.xcodeproj -scheme Channel3 -configuration Debug \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation),OS=latest' \
  CODE_SIGNING_ALLOWED=NO test
# Add -only-testing:Channel3UITests/GameplayFullscreenUITests for a single test class

# Build libretro cores from pinned submodules into .build/cores
# (needs `git submodule update --init --recursive` first)
bash Scripts/build-gambatte-core.sh   # GB/GBC
bash Scripts/build-fceumm-core.sh     # NES
bash Scripts/build-blastem-core.sh    # Genesis/Mega Drive
bash Scripts/build-libretro-cores.sh  # all other cores, including bsnes and Gearsystem

# Bump the build number for a release. The script never touches
# MARKETING_VERSION (1.0.1 since build 58; 1.0 is approved and closed to new
# builds). Changing it is the maintainer's decision — see the note in
# Scripts/bump-build-number.sh.
bash Scripts/bump-build-number.sh             # --dry-run, --set BUILD, --check
```

## Fix completion

Unless the user explicitly opts out for a particular change, every fix must
complete the documentation, regression test, build-number bump, commit, push,
internal TestFlight upload, and merge-to-`main` checklist in
`docs/release-workflow.md`. A shipped build is not finished while it lives only
on a feature branch. External TestFlight and App Store distribution remain
blocked by the release gates.

## Architecture

One app target over one local Swift package:

- **`Channel3/`** — the tvOS app: server setup/discovery, device pairing (QR/short code), the ten-foot library UI, controller routing and settings, gameplay. tvOS input ownership goes through a root `GCEventViewController`: gameplay uses direct Game Controller input; library/settings use normal tvOS focus routing. The app owns exactly one `ControllerInputProvider` for its process lifetime (multiple instances silently overwrite `GCExtendedGamepad.valueChangedHandler`).
- **`Packages/Channel3Shared/`** — three library products plus C shims:
  - `Channel3API` — RomM 5 client: `/api/heartbeat` validation, device authorization (`/api/auth/device/init` + `/token` polling), library/search endpoints, and local server discovery. Discovery expands the single-label host `romm` via the system DHCP DNS search domains (`DNSResolverC` C target, links `libresolv`) — see `docs/server-discovery.md`.

### Layering rules (from `docs/coordination.md` — binding)

- All emulation goes through EmulatorKit's frontend; feature code never calls `retro_*` directly.
- Neither EmulatorKit nor cores import RomM networking; the application layer coordinates ROM acquisition, saves, and launch.
- The app never downloads executable cores. tvOS has no Downloads UI or persistent ROM cache — play creates session-scoped files that are cleaned up automatically. Unsynced battery saves are never treated as disposable cache. Console firmware (BIOS) is never bundled or sideloaded: a BIOS-dependent core is playable only when RomM's platform payload lists the uploaded file, and the launch path stages it from RomM's firmware endpoint (`docs/platform-support.md`).
- Device credentials live in the Keychain; feature views receive only session/capability state, never the bearer token.
- Core-to-platform mapping follows RomM's EmulatorJS catalogue; unqualified cores must show a clear missing-core error before any ROM download.

### Libretro cores

Every core is a git submodule under `Vendor/` pinned to an exact commit — the build scripts assert the checked-out SHA and fail otherwise. `Scripts/build-libretro-cores.sh` is the table-driven builder; BlastEm, Gambatte, and FCEUmm have dedicated scripts. Xcode build phases build any missing cores, embed the framework allowlist, and package legal notices/provenance. Per-core provenance manifests live in `LibretroCores/*-core.json`. Snes9x and Genesis Plus GX were removed over commercial-use prohibitions; do not reintroduce them. Deliberately unsupported platforms: N64 and PSP (cores need GL/Vulkan hardware rendering the software frontend can't host) and 3DO, Arcade, Sega CD/32X (cores dropped over non-commercial license terms — see `docs/license.md` before re-adding). See `docs/core-build-learnings.md` before touching core builds, and
`docs/core-verification-learnings.md` before touching the core test suites, the
libretro host, or the ROM launch path — bundling a core proves almost nothing,
and the traps there (frame budgets, core options, core path buffers, missing cue
sheets) all produce failures that look like bad ROMs.

### Licensing ledger

Every third-party source, core, binary artifact, build recipe, or copied reference must be recorded in `docs/license.md` (and `THIRD_PARTY_NOTICES.md` where user-facing) **in the same change** that introduces it.

## Docs to know

- `docs/legal/README.md` — the counsel-ready legal package: current gap register,
  App Store submission material, and draft privacy policy/EULA/notices. Read it before
  touching anything licensing-, privacy-, brand-, or submission-related; the older
  `docs/app-store-*.md` reviews are preserved build-11 evidence, not current guidance.
- `channel3-Plan.md` — product baseline: scope, architecture, milestones, release gates.
- `docs/current-status.md` — what's implemented and verified; update it (with verification performed) when the prototype changes materially.
- `docs/coordination.md` — cross-workstream rules and path ownership; record cross-cutting decisions there before relying on them in code.
- `docs/workstreams/` — one brief per bounded workstream; claim one and stay inside its owned paths.
- `docs/tvos-ui-learnings.md` — read before changing any screen that mixes focusable
  controls with async content. Covers the focus/keyboard ownership rules (a text field
  must never share a lazy container with the content it filters), loading states that
  must not blank or claim "no results" early, answering keystrokes on-device, and
  image decode sizing — plus what the simulator structurally cannot prove. §18
  covers the detail screen's width budget and `ROMDetailLayoutUITests`, which
  open that screen on a drawn fixture game (no server) and attach a screenshot
  of every state.
- `docs/platform-support.md` — the supported / blocked / unsupported platform matrix with RomM's real slugs and the reason (licensing, hardware rendering, firmware, not in RomM's catalogue) behind every gap. Update it, the resolver in `LibraryView.swift`, and the slug test together.
- `docs/server-discovery.md` — discovery algorithm, TLS/SNI findings, troubleshooting.
- `docs/app-review-learnings.md` — read before any App Store submission or rejection reply: get the reviewer's screenshot first, what a tvOS controller requirement may and may not declare (Guideline 2.4.3, no plist key), the App Store Connect resubmission mechanics ("Update Review" before "Resubmit", notes editable while waiting, App Store-eligible export).
- `docs/networking-learnings.md` — read before touching the download path or the review server's exposure: measuring the public Funnel path, idle-vs-total timeouts and the resume policy, why the transport is a data task and not a download task, and the `URLProtocol` stub traps.
- `docs/on-device-testing.md` — running the core smoke + server-ROM gameplay suites on the paired Apple TV, the SwiftPM-on-device install workarounds, and the GB/GBA crash investigation status.
- `docs/audio-learnings.md` — read before touching `LibretroAudioPlayer`, `AudioRing`, the gameplay clock, or anything that calls `LibretroSession.step`: why the audio queue must be paced from the core's fps, bounded, and measured in memory the app owns (never from playback callbacks, which count the route's latency as backlog), the start-threshold gate, and the on-device tests — which a sleeping Apple TV silently voids.

## Testing environment notes

- Manual/simulator verification targets Apple TV 4K (3rd generation). A simulator build is not a substitute for real-hardware validation of controller routing, audio timing, or lifecycle. The simulator runtime must match the SDK's major OS version: Xcode 27 ships with the tvOS 26.5 runtime, which let build 53 pass every gate while tvOS 27 refused to launch it (`docs/tvos-ui-learnings.md` §17).
- On-device core testing is a supported workflow. Run the bundled-core smoke suite on the paired Apple TV 4K ("Living Room", `2689CF01-CD58-5851-8F83-F68421C44B03`) with `Scripts/test-tvos-device-cores.sh` (set `TVOS_DEVICE_ID`; narrow with `TVOS_CORE_TEST_SELECTION`). Prefer the simulator for routine work; use the device to qualify cores and reproduce hardware-only faults.
- ROM content is never bundled or committed (including into tests). On-device tests use content-free probes; anything needing real ROM content pulls it from the paired RomM server at runtime, exactly as the app does.
