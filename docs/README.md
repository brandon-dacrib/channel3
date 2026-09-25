# Channel 3 documentation and workstreams

This directory turns the product plan into bounded workstreams that separate agents can own. [`../channel3-Plan.md`](../channel3-Plan.md) remains the baseline for product scope, architecture, milestones, and release gates.

[`current-status.md`](current-status.md) records the current prototype implementation,
verification, open hardware findings, and immediate next steps.

[`server-discovery.md`](server-discovery.md) records the DHCP search-domain discovery
algorithm, TLS/SNI findings, fallbacks, verification evidence, and troubleshooting.

[`core-build-learnings.md`](core-build-learnings.md) records the non-obvious build,
host, simulator, and licensing findings from the July 2026 EmulatorJS core expansion.

[`n64-support-plan.md`](n64-support-plan.md) is the phased plan for shipping Nintendo 64
(Mupen64Plus-Next on OpenGL ES 3 through `EAGLContext`, no JIT, no Vulkan); the
libretro hardware-render contract it builds on is in
[`hardware-rendered-cores.md`](hardware-rendered-cores.md).

[`release-workflow.md`](release-workflow.md) is the required fix-completion loop:
document, test, bump, commit, push, and upload an internal TestFlight build.

[`legal/README.md`](legal/README.md) is the counsel-ready legal package and the current
authority on licensing, privacy, brand, and App Store submission: the
[counsel brief](legal/counsel-brief.md), the build-33
[gap register](legal/compliance-gap-register.md), the
[submission pack](legal/app-store-submission-pack.md) with every App Store Connect field,
the [trademark branches](legal/trademark.md), and draft
[privacy policy](legal/privacy-policy.md), [EULA](legal/eula.md),
[source/notices page](legal/source-and-licenses.md), and
[rights-holder process](legal/rights-holder-contact.md).

Third-party source, core, binary-artifact, build-tool, and notice status is tracked in
[`license.md`](license.md) — still the file to update when a dependency changes.
[`core-license-summary.md`](core-license-summary.md) is a compact core/license
lookup table derived from it and from `platform-support.md`; it defers to both on
any conflict and does not stand in for the legal package's open findings. The
build-11 evidence records are [`app-store-license-review.md`](app-store-license-review.md)
(per-component matrix and pinned license links),
[`compiled-license-closure.md`](compiled-license-closure.md) (observed nested
compiler inputs), and [`app-store-release-gates.md`](app-store-release-gates.md)
(superseded gate register). The current 25-core tvOS bundle is stop-ship for App Store
distribution, and external TestFlight distribution is occurring against those gates.
Update the ledger and the gap register in the same change as any dependency,
distribution-model, or core decision.

## How agents should work

1. Claim one workstream and edit only its owned paths unless an interface change is agreed first.
2. Record cross-workstream decisions in [`coordination.md`](coordination.md) before relying on them in code.
3. Put shared protocols and domain models ahead of feature-specific implementations.
4. Add tests in the same workstream as the behavior they verify.
5. Do not begin production app implementation until the API, auth, and emulator feasibility gates in Milestone 0 have clear outcomes. Research, fixtures, spikes, and scaffolding can proceed in parallel.

## Workstream index

| Workstream | Brief | Primary output | Dependencies | Status |
| --- | --- | --- | --- | --- |
| Foundation and API | [`workstreams/foundation-and-api.md`](workstreams/foundation-and-api.md) | Workspace, packages, generated client, transport | RomM 5 OpenAPI snapshot | Ready for spike/scaffolding |
| Authentication and sessions | [`workstreams/auth-and-sessions.md`](workstreams/auth-and-sessions.md) | Pairing state machine, credentials, session recovery | Foundation interfaces | Ready for fixtures/design |
| Library experience | [`workstreams/library-experience.md`](workstreams/library-experience.md) | Repositories, search, navigation, details | Foundation and auth contracts | Ready for models/fixtures |
| ROM acquisition and storage | [`workstreams/rom-acquisition-and-storage.md`](workstreams/rom-acquisition-and-storage.md) | Streaming, validation, iOS downloads, tvOS staging cleanup | Foundation file/network interfaces | Ready for design/tests |
| Emulation runtime | [`workstreams/emulation-runtime.md`](workstreams/emulation-runtime.md) | EmulatorKit/libretro frontend, video/audio/lifecycle | Feasibility gate and ROM acquisition | Ready for frontend spike |
| Libretro core integration | [`workstreams/libretro-core-integration.md`](workstreams/libretro-core-integration.md) | Official Apple core reuse, reproducible fallback builds, descriptors, licensing and qualification | Frontend contract | Research complete |
| Saves and play history | [`workstreams/saves-and-play-history.md`](workstreams/saves-and-play-history.md) | Atomic saves, RomM sync, play sessions | Emulator lifecycle and API client | Ready for protocol/fixture work |
| Quality and release | [`workstreams/quality-and-release.md`](workstreams/quality-and-release.md) | CI, test matrix, accessibility, legal/release gates | All workstreams | Ready for CI/test design |
| Controller support | [`controller-support.md`](controller-support.md) | Controller architecture, mappings, focus, test matrix | Emulation runtime | Research complete |
| Server discovery | [`server-discovery.md`](server-discovery.md) | DHCP search-domain expansion, secure probing, fallbacks, verification | Foundation and API | Implemented and simulator-verified |
| RomM scraped media | [`romm-scraped-media.md`](romm-scraped-media.md) | Where bezels, clips, title screens, and 3D boxes live in the API, path/auth rules, bezel geometry, AVPlayer and layout traps | Library experience, emulation runtime | Implemented (build 39), simulator-verified |
| Pricing and marketing | [`pricing-and-marketing.md`](pricing-and-marketing.md) | Positioning, pricing, launch plan, metrics | Product decisions | Research complete |

## Dependency shape

```text
Foundation/API ──┬── Auth/Sessions ── Library Experience
                 ├── ROM Acquisition ── Emulation Runtime ── Saves/History
                 └── shared test infrastructure

Libretro Core Integration ────────────┤
Controller Support ───────────────────┘
Quality/Release validates every stream
Pricing/Marketing informs packaging and launch, not runtime architecture
```

Parallel work should converge through small shared interfaces rather than imports between feature implementations. See [`coordination.md`](coordination.md) for ownership and integration rules.
