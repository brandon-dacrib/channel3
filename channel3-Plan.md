# Channel 3 Product and Engineering Plan

> Execution is split into parallel agent workstreams under [`docs/`](docs/README.md). This document remains the product and architecture baseline; workstream briefs refine delivery without silently changing it.

> **Renamed and descoped, September 14, 2026.** The project was renamed from
> romm5 to **Channel 3** (website channel3.games) and iOS/iPadOS support was dropped;
> Apple TV is the only supported platform. iPhone/iPad requirements and
> acceptance criteria below are retained as historical record and are no
> longer in scope.

- **Platforms:** tvOS (Apple TV only — the iOS/iPadOS target was dropped in the rename from romm5 to Channel 3)
- **Server baseline:** RomM 5.0.0 or newer within the 5.x API line
- **Plan status:** Ready for review
- **Research snapshot:** July 15, 2026
- **Product name:** Channel 3
- **Website:** [channel3.games](https://channel3.games) *(domain registration pending as of September 14, 2026)*

## Executive recommendation

Build a new native SwiftUI client with separate iOS and tvOS app targets over shared Swift packages. Reuse proven ideas—and selectively reusable MIT-licensed code—from `ilyas-hallak/romm-ios-app`, but do not fork its Xcode project as the foundation. Its current target is iOS-only, its deployment target is iOS 18.6, and its API compatibility work predates RomM 5. A clean multi-platform foundation will be easier to maintain than retrofitting tvOS and replacing 4.x assumptions throughout that project.

The first public milestone should be a polished library client on both platforms. The first *playable* milestone should add one well-supported system, recommended initially as Game Boy/Game Boy Color through the SameBoy libretro core, only after the shared libretro frontend passes tvOS build, performance, and licensing spikes.

RomM 5's device authorization flow should be the primary sign-in path. On Apple TV, the app displays a QR code and short code; the user approves the request in RomM's web UI on another device. On iOS, the same approval page can be opened through an appropriate system browser flow while the app polls for approval. This avoids typing passwords with a remote and avoids implementing every OIDC provider inside the native app.

Expected solo-developer range:

- Library-only TestFlight beta: 4–6 weeks.
- Single-system playable beta on iOS and tvOS: 9–13 weeks.
- App Store-quality 1.0: 12–16 weeks, depending mainly on emulator integration, save reliability, and App Review/licensing work.

These are planning ranges, not commitments. The emulator feasibility gate can materially change them.

---

## 1. Product definition

### Vision

Create the best native Apple client for a user-owned RomM 5 server:

- Browse large libraries quickly with platform-native navigation.
- Pair securely without entering server credentials into the app.
- Download and play supported games on-device through bundled libretro cores.
- Treat RomM as the source of truth for metadata, permissions, saves, and play history.
- Feel native on both touch devices and a ten-foot, controller-driven interface.

This is not a web wrapper and should not embed RomM's web UI as the main experience.

### Product principles

1. **RomM 5 first.** Do not preserve obsolete 4.x API behavior unless a specific compatibility decision is made later.
2. **Shared domain, platform-native presentation.** Share models, use cases, networking, persistence, and design tokens; allow iOS and tvOS navigation and layouts to differ.
3. **Server permissions are authoritative.** Never assume that a signed-in user can see every platform, ROM, file, or asset.
4. **The server is the durable store.** This is mandatory on tvOS: ROMs are acquired only when Play is selected, used as session-scoped files, and deleted automatically after use.
5. **Emulation is a replaceable capability.** Library features must not depend on a particular core or frontend.
6. **Security is a feature.** Use scoped tokens, Keychain storage, safe TLS behavior, bounded archive extraction, and redacted logs.
7. **No copyrighted test content.** Automated and manual tests use public-domain, homebrew, or purpose-built test ROMs.

### Recommended platform baseline

- iOS/iPadOS 18.0+
- tvOS 18.0+
- Swift 6 language mode with strict concurrency enabled
- Current stable Xcode at implementation time

This baseline is provisional until the emulator spike builds on real devices. Lowering it is possible, but should be justified by device reach rather than done speculatively.

---

## 2. What research changes from the original draft

### RomM 5 facts that affect the client

- RomM 5.0.0 was tagged at commit `b85ecc5` on July 15, 2026.
- RomM 5 introduces a device-initiated, RFC 8628-style authorization flow under `/api/auth/device`.
- Device pairing creates a device-bound Client API Token and returns a string UUID for the device ID.
- The device authorization request expires after 10 minutes and supplies a server-controlled polling interval, currently 5 seconds by default.
- RomM 5 has granular user/group/entity permissions. List results may be filtered and direct resource access may intentionally return `404` for hidden content.
- The tagged sync negotiation contract uses device-bound tokens and battery-save records. It must not be generalized to save states until the pinned 5.0 OpenAPI contract confirms those operations.
- RomM 5 adds shared saves/states, server-side ROM patching, artwork galleries, soundtrack access, and other features, but most are not necessary for the first playable release.

### What is useful in the reference iOS app

The reference app provides valuable patterns and implementation lessons:

- SwiftUI with MVVM, use cases, repositories, and protocol-based dependency injection.
- A generated OpenAPI client wrapped by a central API abstraction.
- Keychain-backed token handling.
- Browsing, search, details, collections, downloads, local file management, and cloud save work.
- Emulator experiments using DeltaCore-derived cores and a libretro frontend.
- Kingfisher for image caching and SWCompression for archives.
- Existing tests around platform/core mapping, ROM resolution, emulator launch, and save storage.

It should be treated as a reference and possible code donor, not as the architecture specification. Important cautions:

- Its main app target supports `iphoneos` and `iphonesimulator`, not tvOS.
- Its current project deployment target is iOS 18.6.
- Its latest inspected commit advertises RomM 4.9 compatibility, so copied API paths and response models require revalidation.
- Its emulator submodules have independent licenses and platform constraints.
- Any reused source must preserve the reference project's MIT copyright notice.

### Source-of-truth rule

RomM's public documentation still showed 4.9-era material at the time of this plan and contains details that differ from the 5.0.0 tag. During implementation, use this authority order:

1. The OpenAPI document generated from a clean RomM 5.0.0 server.
2. Tagged 5.0.0 backend source and endpoint tests.
3. Versioned RomM documentation.
4. Reference clients.

---

## 3. Release scope

### 3.1 Library beta

Both iOS and tvOS must support:

- Add one RomM server by URL.
- Validate `/api/heartbeat` and reject pre-5.0 servers with a clear message.
- Pair through RomM 5 device authorization.
- Store the device token in Keychain.
- Disconnect/revoke local credentials.
- Browse Home, Platforms, Collections, and Recently Added.
- Search and filter the ROM library using server-side pagination/filtering.
- View ROM details, cover art, screenshots, description, release data, files, and user properties when permitted.
- Mark/unmark favorite and update supported user properties when the token has `roms.user.write`.
- Cache metadata and artwork for fast repeat browsing.
- Recover gracefully when cached tvOS data has been purged.
- Show permission-aware UI instead of allowing predictable `403` failures.

Additionally, iOS/iPadOS supports user-initiated persistent downloads with progress, cancellation, retry, and clear storage status. tvOS does not expose manual downloads in the library beta; its ROM acquisition arrives with the playable beta and starts only when the user selects Play.

The library beta does not need an embedded emulator to be useful or testable.

### 3.2 Playable beta

Add:

- One bundled libretro core for Game Boy/Game Boy Color, hosted by the shared on-device libretro frontend.
- Bluetooth/MFi-compatible controller input on iOS and tvOS.
- Touch controls on iPhone/iPad.
- Siri Remote support for UI navigation, pause, menu, and exit—not as the promised primary gameplay controller.
- ROM preparation for the supported extensions and safe archive types.
- Battery-save load and flush.
- RomM save synchronization before launch and on exit.
- Play-session reporting and last-played updates.
- A clean return from gameplay to the same library position.
- Controller disconnect, app interruption, backgrounding, and audio-route handling.
- On tvOS, play-driven ROM download/preparation with automatic removal of the downloaded archive, ROM, and extracted files after the play session.

### 3.3 Version 1.0

Version 1.0 is the playable beta plus:

- Hardened error recovery and accessibility.
- Download/cache management UI on iOS/iPadOS and automatic session-artifact management on tvOS.
- Conflict-safe battery-save behavior.
- App Store/TestFlight privacy, licensing, attribution, age-rating, and review material.
- Performance validation on the oldest supported iPhone/iPad and Apple TV hardware.
- At least one full regression pass against RomM 5.0.0 and the latest available 5.x patch release.

### Explicitly deferred

- RomM 4.x compatibility.
- Multiple RomM server profiles.
- ROM upload, metadata editing, scanning, user management, logs, or other admin functions.
- SFTP transfer workflows.
- Netplay and local multiplayer.
- Save-state sharing and community browsing.
- Server-side ROM patch creation UI.
- Soundtrack player, manuals, 3D box art, CRT shaders, and trailers.
- Achievements UI beyond displaying already-returned summary metadata.
- More emulator systems until the first core and shared frontend are stable.
- Top Shelf integration.
- Offline guarantees on tvOS.

---

## 4. User experience plan

### 4.1 Onboarding and pairing

#### Shared flow

1. The user enters the RomM origin, such as `https://romm.example.com`, with no trailing `/api` requirement.
2. The app normalizes the origin and calls `/api/heartbeat`.
3. The app verifies `SYSTEM.VERSION` is in the supported 5.x range.
4. The app calls `POST /api/auth/device/init` with a stable, Keychain-backed client device identifier, app/platform metadata, and the requested scopes.
5. The server returns a secret device code, an eight-character user code, approval paths, expiry, and polling interval.
6. The user signs into RomM's web UI, reviews the requested scopes, and approves or denies the device.
7. The app polls `POST /api/auth/device/token` at the returned interval and handles `authorization_pending`, `slow_down`, `access_denied`, and `expired_token` states.
8. On success, the app stores the access token, device UUID, scopes, expiry, and server origin securely.
9. The app fetches initial library data and derives its capability set from the approved scopes.

#### iOS/iPadOS presentation

- Open the returned approval URL through an appropriate system browser flow, keep polling, and dismiss/return when the token is issued.
- Also display the short code and a copy button for users who prefer another device.
- Return to the app automatically where the browser/session behavior permits.
- Allow manual entry of an existing `rmm_` Client API Token only as a fallback/debug path.

#### tvOS presentation

- Show a large QR code containing the complete approval URL.
- Show the short code and the server origin in readable text.
- Display countdown and polling status without stealing focus.
- Provide Restart, Change Server, and Cancel actions.
- Never require camera access on Apple TV or remote entry of a password/token.

### 4.2 Main navigation

#### iPhone

- Home
- Library
- Search
- Downloads
- Settings

Use a tab bar and push navigation. The ROM detail page should make Play/Download, Favorite, and file selection immediately understandable.

#### iPad

Use a sidebar plus detail column where space permits. Preserve the same feature model as iPhone without stretching phone layouts.

#### tvOS

- Home
- Platforms
- Collections
- Search
- Settings

Use a focus-driven sidebar and content shelves/grids. Do not expose a Downloads destination or a manual Download action. Selecting Play on a supported ROM starts download and preparation inline, with progress, cancellation, and retry. Focus state must be obvious without excessive scaling. Returning from a detail page or gameplay must restore the focused ROM and scroll position.

### 4.3 Home content

Initial sections:

- Continue Playing
- Recently Added
- Favorites
- Platforms
- Collections

Each section loads independently so one slow endpoint does not block the entire screen. Empty, loading, offline, permission-denied, and retry states are designed per section.

### 4.4 Gameplay flow

1. Check that the ROM/platform/file is supported by a libretro core bundled with the app.
2. Verify controller requirements on tvOS.
3. Check available storage. On iOS/iPadOS, locate a retained download or download the selected file; on tvOS, stream it into a session-scoped staging directory as part of Play.
4. Safely prepare/extract it if required.
5. Pull or negotiate the current battery save.
6. Launch the emulator with a local ROM, save location, optional firmware, render surface, audio output, and input mapping.
7. During play, autosave battery-backed memory on a safe cadence without blocking the emulation loop.
8. On pause/exit/background, atomically flush the local save.
9. Upload/synchronize the save and submit play-session data.
10. On tvOS, after the emulator releases its files, delete the session's downloaded archive, ROM, and extracted/prepared artifacts whether play completed, failed, or was cancelled. Retain only unsynced save data needed for retry.
11. Report sync status clearly and return to the prior library context.

On tvOS, the app must not claim a save is durable until RomM has accepted it. Cleanup must also sweep orphaned session directories at the next launch after a crash or forced termination. Metadata and artwork caches remain purgeable by the operating system.

---

## 5. API and security contract

### 5.1 OpenAPI strategy

- Run a clean RomM 5.0.0 instance and snapshot its `/openapi.json` into the repository as the 5.0 contract fixture.
- Generate client types with Apple's Swift OpenAPI Generator, runtime, and URLSession transport.
- Keep a thin handwritten layer for base URL handling, device-auth polling, bearer middleware, streaming downloads, progress, and any OpenAPI quirks.
- Never copy the reference app's `openapi.json` without diffing it against the 5.0.0 snapshot.
- CI must regenerate or validate generated output and fail on an unreviewed contract diff.
- Decode forward-compatibly: ignore unknown response fields and tolerate new enum values through explicit fallback handling where generated code permits it.

### 5.2 Verified endpoint families for early milestones

| Purpose | RomM 5 endpoint/family | Auth/scopes |
| --- | --- | --- |
| Server/version probe | `GET /api/heartbeat` | Open |
| Begin device pairing | `POST /api/auth/device/init` | Open, rate-limited |
| Poll pairing | `POST /api/auth/device/token` | Open, rate-limited |
| Library | `/api/platforms`, `/api/roms`, `/api/collections` | Relevant read scopes |
| ROM details/user props | `/api/roms/{id}`, `/api/roms/{id}/props` | `roms.read`, `roms.user.write` for updates |
| File metadata/content | `/api/roms/{romFileId}/files`, `/api/roms/{romFileId}/files/content/{fileName}` | `roms.read` |
| ROM content/archive | `/api/roms/{romId}/content/{fileName}` | `roms.read` |
| Saves/assets | `/api/saves`, `/api/states`, `/api/screenshots` | `assets.read`/`assets.write` as applicable |
| Device records | `/api/devices` | `devices.read`/`devices.write` |
| Battery-save negotiation | `POST /api/sync/negotiate` | `assets.read`, `devices.read` |
| Complete sync session | `POST /api/sync/sessions/{id}/complete` | `devices.write` |
| Play sessions | `/api/play-sessions` | `roms.user.read`/`roms.user.write` |

All paths and payloads must still be taken from the pinned OpenAPI file rather than retyped from this table.

### 5.3 Requested token scopes

Request only the scopes used by the planned client:

- `me.read`
- `roms.read`
- `roms.user.read`
- `roms.user.write`
- `platforms.read`
- `collections.read`
- `collections.write` for explicit Favorites add/remove actions
- `assets.read`
- `assets.write`
- `devices.read`
- `devices.write`
- `firmware.read` only when a bundled libretro core actually needs RomM-managed firmware

Do not request ROM/platform metadata write scopes, collection deletion/administration,
user administration, task execution, or log access. `collections.write` is limited in
the client to explicit atomic mutations of the user's Favorites collection.

The user can approve a subset. Convert the granted scope list into a capability value used by features and views. Read-only pairing must still provide a useful browsing experience.

### 5.4 Credentials and local secrets

- Store access token, device identifier, and any accepted certificate fingerprint in Keychain.
- Store non-secret server display preferences in UserDefaults.
- Redact authorization headers, device codes, tokens, cookies, and save contents from logs.
- Clear secrets and cancel outstanding requests on disconnect.
- Treat `401` as expired/revoked credentials and return to pairing without deleting iOS/iPadOS user-managed downloads. Cancel and clean any tvOS session staging through its normal lifecycle.
- Treat `403` as insufficient scope and offer re-pair instructions.
- Treat an intentionally masked `404` as unavailable/hidden, not as proof of server corruption.

### 5.5 Network trust

- Prefer HTTPS and document it as the supported production configuration.
- Include `NSLocalNetworkUsageDescription` because users may connect directly to LAN hosts.
- Investigate `NSAllowsLocalNetworking` for local HTTP hostnames during the foundation spike.
- Do not ship an “accept every certificate” URLSession delegate.
- If self-signed HTTPS is supported, require an explicit trust decision tied to the displayed certificate fingerprint and server origin; re-prompt on certificate change.
- Test reverse proxies, path prefixes, redirects, IPv4/IPv6, `.local` hosts, IP literals, and Cloudflare Access-style front doors before claiming support.

---

## 6. Architecture

### 6.1 Target and package layout

```text
Channel3.xcodeproj
├── Channel 3                       Apple TV entry point and entitlements
├── Packages
│   ├── Channel3Domain             Entities, capabilities, repository protocols, use cases
│   ├── Channel3API                Pinned OpenAPI contract, generated client, auth middleware
│   ├── Channel3Data               Repositories, metadata cache, file/download/save services
│   ├── Channel3Features           Shared feature state and reusable SwiftUI components
│   ├── Channel3Design             Colors, typography, artwork/card primitives
│   └── EmulatorKit             Swift facade and in-process libretro frontend/host
├── LibretroCores
│   └── SameBoyCore             Build-time bundled after the feasibility gate
└── Tests
    ├── Unit
    ├── Contract
    ├── Integration
    ├── iOSUI
    └── tvOSUI
```

An Xcode project may be used instead of a workspace if it keeps the same boundaries. The important choice is two app targets and independently testable shared packages.

### 6.2 Dependency direction

```text
iOS UI ─────┐
            ├── Channel3Features ── Channel3Domain
tvOS UI ────┘                         ▲
                                    │
                           Channel3Data / Channel3API

iOS/tvOS gameplay UI ── EmulatorKit/libretro frontend ── bundled libretro core(s)
```

Rules:

- Domain code imports neither SwiftUI nor generated API types.
- API DTOs are mapped to stable domain models in the data layer.
- Views call feature models/use cases, never URLSession directly.
- Generated code is not edited by hand.
- The libretro frontend and cores do not know about RomM networking.
- EmulatorKit is the only application-facing emulation API; feature code never calls `retro_*` functions directly.
- Cores ship inside the signed app bundle. They may be signed `.dylib` modules following RetroArch's Apple packaging model or statically linked fallback products; the client never downloads executable cores, loads a core from writable storage, uses JIT compilation, or accepts server-provided code.
- Save coordination bridges Channel3Data and EmulatorKit at the application/use-case layer.

### 6.3 State and concurrency

- Use Swift's observation system for feature/view state.
- Isolate API session, download queue, metadata cache, and save coordinator behind actors.
- Keep emulator timing/audio callbacks out of the main actor.
- Perform DTO mapping, archive extraction, hashing, and image decoding away from the main actor.
- Make cancellation first-class when a view disappears, a download is cancelled, or a pairing flow restarts.
- Inject clocks, UUID generators, file systems, network clients, and repositories where deterministic testing matters.

### 6.4 Persistence and caching

#### Durable small data

- Keychain: bearer token, stable client device identifier, certificate trust record.
- UserDefaults: selected server origin, non-secret preferences, iOS download and shared metadata/artwork cache limits, controller mapping choices.

#### Rebuildable data

- A SwiftData/SQLite metadata index stored as a cache, not as the canonical library.
- Artwork through a bounded URLCache-backed image pipeline initially; add a third-party image library only if measurement justifies it.
- iOS/iPadOS downloaded ROMs and prepared files tracked by a cache manifest with byte size, last access, source file ID, and validation metadata.
- tvOS ROM downloads and prepared files tracked in a session-scoped staging manifest solely for validation and reliable cleanup, not for a persistent library.

#### Platform behavior

- iOS/iPadOS can offer user-managed persistent downloads, but the initial design should still tolerate deletion outside the app.
- tvOS never offers persistent ROM downloads: acquire the selected file on Play, protect it while active, and delete all ROM/archive/preparation artifacts when the session ends or aborts.
- Sweep abandoned tvOS session staging at startup, while preserving any explicitly identified unsynced battery save needed for upload retry.
- tvOS artwork and metadata databases remain purgeable. Detect missing files at every launch and repair their cache indexes automatically.
- Use LRU eviction for iOS/iPadOS downloads and shared metadata/artwork caches; never evict the active game, pending save, or in-progress download.
- Upload battery saves promptly; do not rely on tvOS local storage as backup.

### 6.5 Networking and downloads

The central client must provide:

- Base-origin normalization and safe URL construction.
- Bearer-token injection.
- Typed JSON operations through the generated client.
- Streaming downloads without buffering an entire ROM in memory.
- Progress, cancellation, retry policy, and HTTP range/resume where supported.
- Consistent error mapping for offline, TLS, auth, permission, not-found, rate-limit, validation, and server errors.
- Redacted structured logging with request IDs when available.

Archive extraction must defend against path traversal, absolute paths, symlinks, excessive entry counts, and decompressed-size bombs. Only extensions needed by bundled libretro cores should be extracted.

---

## 7. Emulator strategy

### 7.1 Required libretro architecture

All on-device emulation uses libretro cores. `EmulatorKit` is the Swift application facade over one shared in-process libretro frontend/host; it must not become a second per-core emulation API. App and feature code talks to EmulatorKit, while only the frontend bridge calls the core's `retro_*` API.

Reuse the official libretro Apple work before creating channel3-specific build machinery. The [libretro core list](https://docs.libretro.com/guides/core-list/) is the discovery catalog; actual Apple feasibility is established by the arm64 [iOS](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/) and [tvOS](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/) buildbot inventories and physical-device tests. The official Apple guide documents that cores are bundled and signed with the application rather than installed or updated at runtime, and `libretro-super` provides separate iOS and tvOS build entry points ([Apple compilation guide](https://docs.libretro.com/development/retroarch/compilation/ios/), [`libretro-super`](https://github.com/libretro/libretro-super)). At this research snapshot, both Apple inventories publish a SameBoy core.

The reuse order is: evaluate an exact hashed official buildbot artifact; reuse the pinned `libretro-super` recipe and upstream core changes; adopt the artifact directly if its source revision, toolchain, licenses, dependencies, and release provenance can be verified; otherwise reproduce the same bundled `.dylib` from pinned source. Create a custom static build only if the bundled-module route fails an integration, provenance, licensing, or App Review gate. The mutable `latest/` buildbot URL is evidence and a spike input, never a production pin.

The frontend owns:

- Core registration, identity, version, license attribution, supported RomM platform slugs, file extensions, and core options.
- The libretro environment callback and system/AV discovery.
- Video-refresh and audio-sample callbacks, buffering, pixel-format conversion, and Metal presentation.
- Normalized controller/touch state exposed through libretro input poll/state callbacks.
- ROM loading, firmware/system directories, safe VFS/file access, and multi-file preparation requirements.
- Pause, resume, reset, run-frame, unload, deinitialize, and deterministic teardown.
- Battery-save memory import/export and optional serialization support for save states.
- Capability flags for optional screenshots, fast-forward, rumble, and other frontend features.

Each bundled core gets a small descriptor/build wrapper for metadata, platform/file mapping, core options, firmware needs, bundle resource identity, artifact/source hashes, and packaging type. It does not get a separate networking, controller, rendering, or save architecture. Cores and their exact artifacts, recipes, and source revisions are pinned, reproducible for arm64 iOS/tvOS, and reviewed independently for licensing. If a core is statically linked, its wrapper also owns symbol isolation; separately bundled dynamic cores keep their standard `retro_*` symbols isolated by module handle.

### 7.2 First-core recommendation

Start with the SameBoy libretro core for Game Boy/Game Boy Color because:

- It provides the required libretro interface and can be compiled into the app for both Apple targets.
- Its main code uses the permissive Expat license, with a separate exception around its iOS folder that must be reviewed.
- It has battery saves and save states.
- GB/GBC ROMs are small, simplifying play-time acquisition and tvOS staging-cleanup testing.
- It provides a narrow vertical slice for validating the shared libretro video, audio, input, save, and lifecycle frontend.

Do not commit to the core/frontend combination until the feasibility gate verifies:

- arm64 iOS and arm64 tvOS device builds.
- iOS/tvOS simulator strategy or an explicit device-only test exception.
- Stable 60 fps video and audio on the oldest supported Apple TV.
- Controller input, pause, background, and teardown behavior.
- Battery save round-trip.
- License obligations for the exact source/build configuration.
- App Store-safe build-time bundling and signing, with no runtime core update, writable core directory, dynamic marketplace, server-provided implementation, or JIT requirement.

### 7.3 Why not begin by embedding the full reference/Provenance stack

- The reference app's DeltaCore and libretro work is iOS-oriented and needs tvOS validation; reuse lessons, not a second frontend architecture.
- Provenance is an excellent iOS/tvOS implementation reference, but importing its whole frontend would bring a large dependency/core graph and mixed licenses.
- Each libretro core still has its own license, firmware, format, architecture, and App Store implications.
- A single-core vertical slice reveals whether the shared libretro frontend is sound before multiplying those obligations.

Once the first core/frontend integration is stable, evaluate systems in this order:

1. GBA through the mGBA libretro core.
2. NES through a proven tvOS-compatible libretro core.
3. SNES through a qualified libretro core.
4. Genesis/Mega Drive through a qualified libretro core.
5. PlayStation through a qualified libretro core only after multi-file, firmware, disc, memory-card, and performance support is ready.

No core enters a release solely because it compiles.

### 7.4 Controller behavior

- Use GameController for physical controllers and navigation coordination.
- Define a normalized virtual controller independent of any core.
- Ship sensible per-system defaults and persist user overrides.
- Pause immediately on controller disconnect and show a reconnect overlay.
- Keep tvOS focus navigation disabled/contained while gameplay owns controller input.
- Reserve an explicit, discoverable chord/button for the emulator menu and exit.
- Touch controls are an iOS presentation adapter, not part of core logic.

---

## 8. Save and play-history strategy

### 8.1 Battery saves first

Battery saves are the first durable gameplay artifact. Save states are emulator-version-specific and introduce more compatibility and conflict risk, so they follow later.

Use an atomic local workflow:

1. Write the new save to a temporary sibling file.
2. Flush it and replace the active save atomically.
3. Compute hash, size, and modification time.
4. Negotiate or compare with RomM.
5. Upload/download as directed.
6. Mark the local manifest synced only after server confirmation.

Never overwrite both sides silently on a conflict. Preserve both copies, identify origin/time, and choose a deterministic default while presenting recovery options.

### 8.2 RomM 5 sync behavior

- Prefer the device-bound token so `/api/sync/negotiate` can infer the device.
- Use a stable non-null slot such as `autosave` for the app's normal battery save.
- Treat null-slot saves as archival/manual uploads, matching the tagged server semantics.
- Respect upload, download, conflict, and no-op actions.
- Complete every started sync session with success/failure counts.
- Batch the completed play session into sync completion where appropriate, or use `/api/play-sessions` directly.

### 8.3 Exit and interruption policy

- A normal Exit waits for a local atomic flush and starts server synchronization before dismissing the final status UI.
- Background/interruption performs the smallest safe local flush immediately, then uses available execution time to upload.
- If upload cannot finish, iOS queues it for retry; tvOS shows that durability is pending and retries at the next foreground opportunity.
- Crashes must leave either the prior valid save or the new valid save, never a partially written file.

---

## 9. Milestones and gates

### Milestone 0 — Decisions and feasibility (3–5 days)

Deliverables:

- Record architecture decisions for minimum OS, distribution, server-version policy, storage, OpenAPI generation, auth, and emulator licensing.
- Generate and inspect the RomM 5.0.0 OpenAPI snapshot.
- Diff the reference iOS app's API assumptions against 5.0.0.
- Prove device authorization against a real RomM 5.0.0 server.
- Build a disposable shared libretro frontend/host on physical iPhone/iPad and Apple TV.
- In a separate core-integration workstream, import and inspect the official iOS/tvOS SameBoy artifacts, pin the matching libretro build recipe/source, choose direct bundled-artifact reuse or a reproducible fallback, license-audit it, and qualify it against that frontend.
- Validate a sample controller, Metal/video path, audio path, and battery-save round-trip.
- Decide the repository/app license based on the selected emulator code.
- Produce an App Review/licensing checklist.

Exit gate:

- Do not begin the full app shell until device auth and the libretro frontend with one tvOS core are both judged feasible.
- If emulation fails, continue with the library client while correcting the libretro frontend or selecting another libretro core.

### Milestone 1 — Project and API foundation (1 week)

Deliverables:

- Two app targets and shared package boundaries.
- Debug/release configuration with no committed secrets.
- Generated RomM 5 client and repository mapping layer.
- Central logging, errors, network monitor, Keychain store, and test doubles.
- CI build/test matrix for iOS and tvOS.
- Local RomM 5 integration-test configuration.

Acceptance:

- Both empty app targets build and launch on simulator/device.
- A contract test decodes heartbeat, platform, ROM list/detail, collection, and device-auth fixtures.
- Logs prove secrets are redacted.

### Milestone 2 — Pairing and session lifecycle (1 week)

Deliverables:

- Server entry and heartbeat/version validation.
- Full device authorization state machine.
- iOS browser-based approval.
- tvOS QR/short-code approval screen.
- Token/capability persistence and disconnect flow.
- Permission-aware feature gates.

Acceptance:

- Pair successfully on iPhone/iPad and Apple TV with local-login and OIDC-backed RomM servers.
- Correctly handle denial, expiry, slow polling, rate limits, revocation, insufficient scopes, offline, and malformed origins.
- No password is stored by the app.

### Milestone 3 — Native library beta (2 weeks)

Deliverables:

- Home, platforms, collections, search, details, and favorites.
- Server-side pagination/filtering suitable for large libraries.
- Metadata/artwork cache and offline stale-data presentation.
- iOS tab/stack and iPad sidebar layouts.
- tvOS focus-driven sidebar, shelves, grids, and detail UI.

Acceptance:

- Browse a 10,000-ROM fixture without loading every full-detail model or image at once.
- Focus/scroll position survives detail navigation and data refresh.
- Hidden resources and partial scopes do not produce broken controls.
- VoiceOver, Dynamic Type, reduced motion, contrast, and tvOS focus checks pass for core flows.

### Milestone 4 — ROM acquisition and cache management (1–1.5 weeks)

Deliverables:

- File selection and bundled-libretro-core compatibility checks.
- Streaming acquisition with progress/cancel/retry, presented inline with Play on tvOS.
- Safe ZIP/7z handling only where required.
- iOS/iPadOS persistent-download manifest, size limit, LRU eviction, repair, and clear-cache UI.
- tvOS session staging manifest, automatic end-of-session cleanup, and startup orphan sweep.
- Metadata/artwork cache purge recovery on tvOS.

Acceptance:

- Downloaded bytes are authenticated, validated, and never fully buffered in memory.
- Interrupted and failed downloads leave no playable partial file.
- Malicious archive path/size fixtures are rejected.
- Deleting or purging cached files does not corrupt the library database.
- No tvOS ROM, archive, or extracted/prepared artifact remains after exit, cancellation, or handled failure; a launch-time sweep removes leftovers after abnormal termination.

### Milestone 5 — Single-system emulation (2–3 weeks)

Deliverables:

- EmulatorKit's shared libretro frontend.
- The build-time bundled SameBoy libretro core delivered by the independent core-integration workstream, reusing the official Apple artifact/recipe where the provenance gate permits.
- Metal video, audio, controller input, iOS touch overlay, pause/menu/exit.
- ROM preparation and supported-file messaging.
- Battery save load/flush without server sync yet.

Acceptance:

- Sustained full-speed GB/GBC play with stable audio on the oldest supported Apple TV.
- Thirty-minute soak test with repeated pause/resume/controller disconnect.
- Twenty consecutive launch/exit cycles without leaked audio, input handlers, or crashes.
- Local battery save survives termination/relaunch on iOS and normal relaunch on tvOS when the cache remains present.

### Milestone 6 — Saves, devices, and play sessions (1.5–2 weeks)

Deliverables:

- Device-bound save negotiation.
- Pull-before-play and push-on-exit.
- Conflict preservation/recovery UI.
- Play-session and last-played reporting.
- Visible sync state on ROM details and gameplay exit.

Acceptance:

- A save created on iOS can be pulled on tvOS and vice versa through RomM.
- Clock skew, offline exit, revoked scope, server conflict, and interrupted upload cases preserve a recoverable copy.
- Reported play duration excludes paused/background time.

### Milestone 7 — Hardening and release (2–3 weeks)

Deliverables:

- Performance, accessibility, privacy, and security passes.
- Complete third-party license/attribution screen.
- Legal ROM ownership language and support/privacy pages.
- App Store age rating and Guideline 4.7 review plan.
- TestFlight telemetry limited to opt-in diagnostics with no ROM names/tokens/save data.
- App Review demo server/account and detailed review notes.

Acceptance:

- Clean install, upgrade, revoked-token, purged-cache, and server-upgrade paths pass.
- No critical/high security findings and no known save-loss issue.
- Both platforms pass release builds on physical devices.

---

## 10. Test strategy

### Unit tests

- URL normalization and version-range checks.
- Auth polling state machine and server error mapping.
- Scope-to-capability derivation.
- DTO/domain mapping with missing and additional fields.
- Pagination, filters, and cache merge behavior.
- File naming, supported-extension selection, archive validation, iOS LRU eviction, and tvOS session cleanup.
- Save hashing, atomic replacement, conflict comparison, and play-duration accounting.
- Controller mappings and platform/core selection.

### Contract tests

- Commit selected RomM 5.0.0 JSON fixtures and the pinned OpenAPI document.
- Decode generated client responses for every endpoint used by v1.
- Run a scheduled diff against supported 5.x server versions.
- Test masked `404`, `401`, `403`, `409`, `422`, `429`, and representative `5xx` responses.

### Integration tests

- Start a RomM 5.0.0 test server with seeded public-domain metadata/assets.
- Exercise pairing, permissions, browsing, download, save upload/download, sync negotiation, and play sessions.
- Include read-only and partially scoped users.
- Include reverse-proxy/base-origin scenarios where practical.

### UI tests

- iPhone compact, iPad split view, and tvOS focus paths.
- Pairing success/denial/expiry.
- Library paging and search.
- Download queue and storage warnings.
- Controller disconnected/reconnected overlays.
- Return-from-game focus restoration.

### Emulator tests

- Core conformance test suite driven by homebrew test ROMs.
- Known framebuffer and audio checksum/sanity tests where deterministic.
- Battery-save round-trip fixtures.
- Performance and memory soak tests on physical devices.
- Lifecycle fuzzing: launch, pause, background, route change, controller change, stop, repeat.

### Release matrix

- Oldest and newest supported iOS versions.
- Oldest supported iPhone/iPad class plus a current device.
- Oldest supported Apple TV plus a current Apple TV 4K.
- Siri Remote navigation and at least Xbox, PlayStation, and MFi-compatible controller paths where available.
- RomM 5.0.0 and latest supported 5.x patch release.

---

## 11. Performance and reliability budgets

Initial budgets to validate and adjust with real measurements:

- Cold launch to interactive cached home: 2 seconds on baseline hardware.
- First useful library content on a typical LAN: 3 seconds after authentication.
- Smooth 60 Hz library scrolling/focus with artwork loading asynchronously.
- Never instantiate full detail models for an entire large library.
- ROM download memory overhead remains bounded and independent of file size.
- Full-speed GB/GBC emulation with stable audio and no sustained thermal warning on the baseline device.
- Local save flush is atomic and completes before the UI reports it safe.
- Every destructive cache action is recoverable from RomM except an explicitly identified, not-yet-synced local save.

Performance regressions should be measured in CI where possible and on a repeatable physical-device checklist where not.

---

## 12. Major risks and mitigations

| Risk | Why it matters | Mitigation/gate |
| --- | --- | --- |
| Fresh 5.0 API changes | Docs and existing clients may lag the tag | Pin 5.0 OpenAPI; contract tests; tagged source wins |
| Granular permissions | A valid token may see only part of a library | Capability model; partial-scope fixtures; honor filtered/404 responses |
| tvOS purgeable storage | Metadata caches and unsynced saves may disappear; orphaned ROM artifacts can waste constrained space | Server as source of truth; acquire ROMs on Play; delete session artifacts automatically; sync saves promptly |
| Emulator core provenance and licensing | A buildbot binary proves Apple compatibility but may not identify the exact source/toolchain or satisfy every core's redistribution obligations | Reuse-first spike; pin artifact, recipe, source, hashes, and licenses; rebuild when provenance is incomplete; automated attribution inventory |
| App Review Guideline 4.7 | Emulator downloads and user libraries receive extra scrutiny | Review gate for content index/deep links, age controls, ownership language, and legal review |
| Trademark/branding | “RomM” name/logo may imply endorsement | Use working branding until project permission/brand guidance is confirmed |
| Self-signed and HTTP servers | Common in self-hosting but easy to implement insecurely | HTTPS default; ATS spike; explicit fingerprint trust; never trust-all |
| Save corruption/conflict | Loss of progress is a release-blocking failure | Atomic writes, hashes, keep-both conflict policy, soak/fault tests |
| Large/malicious archives | Memory, disk, and path traversal risk | Streaming/bounded extraction; strict path and decompressed-size validation |
| Controller/focus ownership | tvOS controller events can navigate UI during play | Explicit gameplay input mode and focus containment tests |
| Core proliferation | Each new system multiplies firmware/format/test/licensing work | One-core vertical slice; per-core admission checklist |
| Copying the reference app too broadly | Carries iOS-only and RomM 4.x assumptions | Selective reuse with attribution and v5 contract review |

---

## 13. Distribution, legal, and licensing gates

The intended default is TestFlight followed by the iOS and tvOS App Stores. Sideload-only distribution would reduce some review constraints but should not be assumed.

Before public release:

- Resolve every shipping row in [`docs/license.md`](docs/license.md) to Approved for the exact release closure; preserve its hashes, notices, source offers, and reviewer evidence with the release.
- Confirm permission to use RomM naming, logo, icons, and screenshots in product branding.
- Pick the app's source license only after the emulator dependency graph is final.
- Inventory every core/library, exact revision, license, source URL, modifications, and required notices.
- Provide in-app license notices and source availability where required.
- Bundle no commercial ROMs or proprietary firmware.
- Use public-domain/homebrew content for App Review.
- Explain that the app connects to a user-controlled RomM server and does not sell games.
- Review Apple's current emulator rules, especially the additional requirements attached to Guideline 4.7, immediately before submission.
- Determine whether the user's RomM library is considered “software offered in the app” for content indexing, universal-link, reporting, blocking, and age-restriction requirements. Obtain qualified legal/App Review guidance rather than assuming an exemption.

This plan is engineering guidance, not legal advice.

---

## 14. Decisions to lock before implementation

The plan proceeds with these recommended defaults unless deliberately changed:

| Decision | Recommended default |
| --- | --- |
| Foundation | New two-target project, selective MIT reuse from reference app |
| Minimum server | RomM 5.0.0; support 5.x with contract tests |
| Authentication | RomM 5 device authorization; manual Client API Token fallback |
| Username/password in app | Not supported in v1; approval occurs in RomM web UI |
| Minimum Apple OS | iOS/iPadOS 18.0 and tvOS 18.0 |
| First playable systems | Game Boy and Game Boy Color |
| On-device emulation interface | Shared libretro frontend; all systems use bundled libretro cores |
| First core candidate | SameBoy libretro core, pending feasibility/license gate |
| Rendering | Metal-backed native surface |
| Physical input | GameController; Siri Remote for UI/menu, controllers for gameplay |
| Metadata persistence | Rebuildable local cache; RomM remains authoritative |
| tvOS ROM lifecycle | Acquire on Play; no Downloads UI or persistent ROM cache; clean session artifacts automatically |
| tvOS offline support | Best effort only; no durability guarantee until server sync |
| Multi-server support | Deferred |
| Initial distribution | TestFlight, then App Store if compliance gates pass |

Open product choices that do not block the architecture:

- Final app name and visual identity.
- Whether persistent iOS downloads are exposed through Files/document sharing.
- Default iOS/iPadOS ROM cache size and per-platform metadata/artwork cache sizes.
- Whether a library-only release should ship before emulation is complete.

---

## 15. First implementation backlog after plan approval

Create these issues in order:

1. Record ADRs for platform baseline, project boundaries, v5-only compatibility, auth, and storage.
2. Stand up a clean RomM 5.0.0 development server and export `/openapi.json`.
3. Produce a 4.9/reference-to-5.0 API compatibility report.
4. Run the shared libretro frontend/host iOS/tvOS rendering, audio, input, lifecycle, and save-memory spike.
5. In parallel, run the SameBoy reuse spike: inspect exact official iOS/tvOS artifacts, pin the libretro-super recipe and upstream source, then qualify direct bundled reuse or the smallest reproducible fallback.
6. Scaffold the two app targets and shared packages.
7. Add CI for iOS/tvOS build, unit tests, and OpenAPI contract validation.
8. Implement the central API transport, redacted logging, and error model.
9. Implement Keychain server identity and credential storage.
10. Implement device authorization domain state machine and tests.
11. Build iOS and tvOS pairing screens.
12. Implement platform/ROM/collection repositories and fixture-backed contract tests.
13. Build Home and library navigation separately for iOS/iPadOS and tvOS.
14. Add details, search, favorite/user properties, and capability-aware UI.
15. Add streaming ROM acquisition, the iOS/iPadOS download manifest, and tvOS session-staging cleanup.
16. Promote the proven libretro frontend spike into EmulatorKit and integrate the first qualified bundled core.
17. Add battery-save and play-session synchronization.
18. Complete release hardening, attribution, privacy, and App Review work.

No production app code should be written before issues 1–5 have clear outcomes.

---

## 16. Definition of done for 1.0

Version 1.0 is done only when:

- A new user can pair both an iPhone/iPad and Apple TV without entering a password into the app.
- Both apps browse, search, and display a permission-filtered RomM 5 library reliably.
- A supported GB/GBC game downloads, launches, plays at full speed, exits cleanly, and restores focus/navigation state.
- On tvOS, download begins only from Play, there is no Downloads UI, and ROM/archive/preparation artifacts are removed automatically after the session or by crash-recovery cleanup.
- Battery saves round-trip through RomM between iOS and tvOS without silent overwrite or known corruption.
- Play history is accurate and excludes paused time.
- tvOS recovers from purged metadata and artwork caches without expecting a persistent ROM cache.
- Revoked credentials and insufficient scopes have actionable recovery paths.
- Security, accessibility, performance, license attribution, and App Review gates pass.
- CI and the physical-device matrix pass against RomM 5.0.0 and the current supported 5.x patch.
- There are no known release-blocking crashes, save-loss bugs, credential leaks, or unfulfilled license obligations.

---

## Sources

Primary sources used for this plan:

- [RomM 5.0.0 release](https://github.com/rommapp/romm/releases/tag/5.0.0)
- [RomM 5.0.0 tagged source](https://github.com/rommapp/romm/tree/5.0.0)
- [RomM 5 device authorization endpoints](https://github.com/rommapp/romm/blob/5.0.0/backend/endpoints/device_auth.py)
- [RomM 5 device authorization schemas](https://github.com/rommapp/romm/blob/5.0.0/backend/endpoints/responses/device_auth.py)
- [RomM 5 device authorization timing/rate limits](https://github.com/rommapp/romm/blob/5.0.0/backend/utils/device_auth.py)
- [RomM 5 scope definitions](https://github.com/rommapp/romm/blob/5.0.0/backend/handler/auth/constants.py)
- [RomM 5 sync negotiation](https://github.com/rommapp/romm/blob/5.0.0/backend/endpoints/sync.py)
- [RomM 5 ROM file endpoints](https://github.com/rommapp/romm/blob/5.0.0/backend/endpoints/roms/files.py)
- [Reference RomM iOS app](https://github.com/ilyas-hallak/romm-ios-app)
- [Reference app architecture notes](https://github.com/ilyas-hallak/romm-ios-app/blob/main/docs/architecture.md)
- [Apple Swift OpenAPI Generator](https://github.com/apple/swift-openapi-generator)
- [Apple tvOS storage guidance](https://developer.apple.com/library/archive/documentation/General/Conceptual/AppleTV_PG/)
- [Apple local network privacy guidance](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Libretro core list](https://docs.libretro.com/guides/core-list/)
- [Libretro iOS/tvOS compilation and bundled-core guide](https://docs.libretro.com/development/retroarch/compilation/ios/)
- [Libretro organization](https://github.com/libretro)
- [`libretro-super` Apple core build scripts](https://github.com/libretro/libretro-super)
- [Libretro iOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/)
- [Libretro tvOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/)
- [SameBoy](https://github.com/LIJI32/SameBoy)
- [Provenance](https://github.com/Provenance-Emu/Provenance)
