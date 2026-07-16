# romm5 tvOS prototype

This repository now contains a runnable Apple TV SwiftUI prototype in `Romm5TV.xcodeproj`.
It is deliberately a narrow vertical slice: a focusable library card launches one bundled,
deterministic test core which renders a frame buffer and accepts directional/A/B input.
It bundles no ROM image and uses no network download, dynamic core loading, or JIT.
Optional manual ROM testing uses a temporary local simulator file only.

For the implemented prototype, verified behavior, open hardware findings, and prioritized
next steps, see [`docs/current-status.md`](docs/current-status.md).
The server connection discovery design and verified DHCP/TLS behavior are documented in
[`docs/server-discovery.md`](docs/server-discovery.md).

## License and attribution

romm5 is licensed under `AGPL-3.0-only`; see [`LICENSE`](LICENSE). The app
uses the RomM isotipo from RomM's tagged `5.0.0` source with attribution and
provenance recorded in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
That notice also records the separate SameBoy and local-test-only Snes9x terms.

## Build locally

Use Xcode 16.4 or newer with the tvOS 18 SDK installed:

```bash
bash Scripts/ci-build.sh
```

The script verifies the core's static source-only contract, builds an unsigned arm64 tvOS
device app, then runs unit tests on an Apple TV Simulator. A real Apple TV is still required
to validate controller behavior, audio/video timing, signing, and deployment.

## Reproducible CI

`.github/workflows/tvos.yml` uses the `macos-15` image with Xcode 16.4 (build 16F6) selected
explicitly, verifies that exact toolchain before compiling, and has no package or binary download step.
The workflow builds only from tracked project, Swift, and C source. It should remain the
baseline while a separately pinned and qualified SameBoy libretro integration replaces this
fixture for the first real Game Boy/Game Boy Color milestone.

## First real core

`Vendor/SameBoy` and `Vendor/rgbds` are pinned Git submodules. Run
`bash Scripts/build-sameboy-core.sh` after installing Bison 3.8.2 to build the
arm64/tvOS 18.0 SameBoy libretro module into `.build/cores`. The app still uses
the test fixture while the shared `EmulatorKit` libretro lifecycle bridge is
implemented; this keeps the executable core source-built and auditable during
the transition.
