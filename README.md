# romm5 tvOS prototype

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

Use Xcode 16.4 or newer with the tvOS 18 SDK installed:

```bash
bash Scripts/ci-build.sh
```

The script builds the bundled cores, an unsigned arm64 tvOS device app, the iOS targets,
and unit tests. A real Apple TV is still required to validate controller behavior,
audio/video timing, signing, and deployment.

## Reproducible CI

`.github/workflows/tvos.yml` uses the `macos-15` image with Xcode 16.4 (build 16F6) selected
explicitly, verifies that exact toolchain before compiling, and has no package or binary download step.
The workflow builds only from tracked project, Swift, and C source, including its pinned
and qualified libretro integrations.

## First real core

`Vendor/Gambatte` is a pinned Git submodule. Run
`bash Scripts/build-gambatte-core.sh` to build Gambatte modules for arm64 tvOS
and iOS devices and simulators into `.build/cores`. The tvOS target embeds the
tvOS module; the iOS outputs are qualified now for a future shared iOS target.
