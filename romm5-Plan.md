# romm5 Product and Engineering Plan

- **Platforms:** iOS, iPadOS, and tvOS
- **Server baseline:** RomM 5.0.0 or newer within the 5.x API line
- **Plan status:** Ready for review
- **Research snapshot:** July 15, 2026
- **Product name:** romm5
- **Website:** [romm.games](https://romm.games)

## Executive recommendation

Build a new native SwiftUI client with separate iOS and tvOS app targets over shared Swift packages. Reuse proven ideas—and selectively reusable MIT-licensed code—from `ilyas-hallak/romm-ios-app`, but do not fork its Xcode project as the foundation. Its current target is iOS-only, its deployment target is iOS 18.6, and its API compatibility work predates RomM 5. A clean multi-platform foundation will be easier to maintain than retrofitting tvOS and replacing 4.x assumptions throughout that project.

The first public milestone should be a polished library client on both platforms. The first *playable* milestone should add one well-supported system, recommended initially as Game Boy/Game Boy Color through a SameBoy-based adapter, only after a tvOS build, performance, and licensing spike passes.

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
- Download and play supported games with native emulator cores.
- Treat RomM as the source of truth for metadata, permissions, saves, and play history.
- Feel native on both touch devices and a ten-foot, controller-driven interface.

This is not a web wrapper and should not embed RomM's web UI as the main experience.

### Product principles

1. **RomM 5 first.** Do not preserve obsolete 4.x API behavior unless a specific compatibility decision is made later.
2. **Shared domain, platform-native presentation.** Share models, use cases, networking, persistence, and design tokens; allow iOS and tvOS navigation and layouts to differ.
3. **Server permissions are authoritative.** Never assume that a signed-in user can see every platform, ROM, file, or asset.
4. **The server is the durable store.** This is mandatory on tvOS, where downloaded files outside limited preferences are purgeable.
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
- Download a supported ROM file with progress, cancellation, retry, and clear storage status.
- Cache metadata and artwork for fast repeat browsing.
- Recover gracefully when cached tvOS data has been purged.
- Show permission-aware UI instead of allowing predictable `403` failures.

The library beta does not need an embedded emulator to be useful or testable.

### 3.2 Playable beta

Add:

- One emulator adapter for Game Boy/Game Boy Color.
- Bluetooth/MFi-compatible controller input on iOS and tvOS.
- Touch controls on iPhone/iPad.
- Siri Remote support for UI navigation, pause, menu, and exit—not as the promised primary gameplay controller.
- ROM preparation for the supported extensions and safe archive types.
- Battery-save load and flush.
- RomM save synchronization before launch and on exit.
- Play-session reporting and last-played updates.
- A clean return from gameplay to the same library position.
- Controller disconnect, app interruption, backgrounding, and audio-route handling.

### 3.3 Version 1.0

Version 1.0 is the playable beta plus:

- Hardened error recovery and accessibility.
- Download/cache management UI.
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
- Downloads
- Settings

Use a focus-driven sidebar and content shelves/grids. Focus state must be obvious without excessive scaling. Returning from a detail page or gameplay must restore the focused ROM and scroll position.

### 4.3 Home content

Initial sections:

- Continue Playing
- Recently Added
- Favorites
- Platforms
- Collections

Each section loads independently so one slow endpoint does not block the entire screen. Empty, loading, offline, permission-denied, and retry states are designed per section.

### 4.4 Gameplay flow

1. Check that the ROM/platform/file is supported by an installed emulator adapter.
2. Verify controller requirements on tvOS.
3. Check available storage and locate or download the selected ROM file.
4. Safely prepare/extract it if required.
5. Pull or negotiate the current battery save.
6. Launch the emulator with a local ROM, save location, optional firmware, render surface, audio output, and input mapping.
7. During play, autosave battery-backed memory on a safe cadence without blocking the emulation loop.
8. On pause/exit/background, atomically flush the local save.
9. Upload/synchronize the save and submit play-session data.
10. Report sync status clearly and return to the prior library context.

On tvOS, the app must not claim a save is durable until RomM has accepted it. Local cache files can be purged by the operating system.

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
- `assets.read`
- `assets.write`
- `devices.read`
- `devices.write`
- `firmware.read` only when a supported adapter actually needs RomM-managed firmware

Do not request ROM/platform/collection write scopes, user administration, task execution, or log access.

The user can approve a subset. Convert the granted scope list into a capability value used by features and views. Read-only pairing must still provide a useful browsing experience.

### 5.4 Credentials and local secrets

- Store access token, device identifier, and any accepted certificate fingerprint in Keychain.
- Store non-secret server display preferences in UserDefaults.
- Redact authorization headers, device codes, tokens, cookies, and save contents from logs.
- Clear secrets and cancel outstanding requests on disconnect.
- Treat `401` as expired/revoked credentials and return to pairing without deleting downloaded files immediately.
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
romm5.xcworkspace
├── Apps
│   ├── romm5iOS                iPhone/iPad entry point and entitlements
│   └── romm5tvOS               Apple TV entry point and entitlements
├── Packages
│   ├── Romm5Domain             Entities, capabilities, repository protocols, use cases
│   ├── Romm5API                Pinned OpenAPI contract, generated client, auth middleware
│   ├── Romm5Data               Repositories, metadata cache, file/download/save services
│   ├── Romm5Features           Shared feature state and reusable SwiftUI components
│   ├── Romm5Design             Colors, typography, artwork/card primitives
│   └── EmulatorKit             Core protocol, controller/audio/video/save abstractions
├── EmulatorAdapters
│   └── SameBoyAdapter          Added only after the feasibility gate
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
            ├── Romm5Features ── Romm5Domain
tvOS UI ────┘                         ▲
                                    │
                           Romm5Data / Romm5API

iOS/tvOS gameplay UI ── EmulatorKit ── Emulator adapter(s)
```

Rules:

- Domain code imports neither SwiftUI nor generated API types.
- API DTOs are mapped to stable domain models in the data layer.
- Views call feature models/use cases, never URLSession directly.
- Generated code is not edited by hand.
- Emulator adapters do not know about RomM networking.
- Save coordination bridges Romm5Data and EmulatorKit at the application/use-case layer.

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
- UserDefaults: selected server origin, non-secret preferences, cache limits, controller mapping choices.

#### Rebuildable data

- A SwiftData/SQLite metadata index stored as a cache, not as the canonical library.
- Artwork through a bounded URLCache-backed image pipeline initially; add a third-party image library only if measurement justifies it.
- Downloaded ROMs and prepared files tracked by a cache manifest with byte size, last access, source file ID, and validation metadata.

#### Platform behavior

- iOS/iPadOS can offer user-managed persistent downloads, but the initial design should still tolerate deletion outside the app.
- tvOS ROMs, artwork, metadata databases, and unsynced files are purgeable. Detect missing files at every launch and repair manifests automatically.
- Use LRU eviction with a user-selected limit and never evict the active game, pending save, or in-progress download.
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

Archive extraction must defend against path traversal, absolute paths, symlinks, excessive entry counts, and decompressed-size bombs. Only extensions needed by installed adapters should be extracted.

---

## 7. Emulator strategy

### 7.1 Required abstraction

`EmulatorKit` should describe capabilities rather than expose a single all-purpose `Emulator` object. Its contracts need to cover:

- Adapter identity, version, license attribution, supported RomM platform slugs, and file extensions.
- Firmware requirements and validation.
- ROM preparation and multi-file requirements.
- Video frame delivery/rendering.
- Audio sample delivery and interruption behavior.
- Controller and touch input mapping.
- Pause, resume, reset, stop, and lifecycle events.
- Battery-save import/export.
- Save-state import/export as an optional capability.
- Screenshot and fast-forward as optional capabilities.
- Deterministic teardown so exiting gameplay never leaves audio or controller handlers active.

### 7.2 First-core recommendation

Start with a SameBoy-based Game Boy/Game Boy Color adapter because:

- The core is portable C and supports static library and libretro builds.
- Its main code uses the permissive Expat license, with a separate exception around its iOS folder that must be reviewed.
- It has battery saves and save states.
- GB/GBC ROMs are small, simplifying downloads and tvOS cache testing.
- It provides a narrow vertical slice for video, audio, controllers, saves, and lifecycle.

Do not commit to the adapter until the feasibility gate verifies:

- arm64 iOS and arm64 tvOS device builds.
- iOS/tvOS simulator strategy or an explicit device-only test exception.
- Stable 60 fps video and audio on the oldest supported Apple TV.
- Controller input, pause, background, and teardown behavior.
- Battery save round-trip.
- License obligations for the exact source/build configuration.
- App Store-safe static inclusion with no downloaded executable code or JIT requirement.

### 7.3 Why not begin by embedding the full reference/Provenance stack

- The reference app's DeltaCore and libretro work is iOS-oriented and needs tvOS validation.
- Provenance is an excellent iOS/tvOS implementation reference, but importing its whole frontend would bring a large dependency/core graph and mixed licenses.
- Each emulator core has its own license, firmware, format, architecture, and App Store implications.
- A single-core vertical slice reveals whether the frontend abstractions are sound before multiplying those obligations.

Once the first adapter is stable, evaluate systems in this order:

1. GBA through mGBA.
2. NES through a proven tvOS-compatible core.
3. SNES.
4. Genesis/Mega Drive.
5. PlayStation only after multi-file, firmware, disc, memory-card, and performance support is ready.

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
- Build a disposable SameBoy proof on physical iPhone/iPad and Apple TV.
- Validate a sample controller, Metal/video path, audio path, and battery-save round-trip.
- Decide the repository/app license based on the selected emulator code.
- Produce an App Review/licensing checklist.

Exit gate:

- Do not begin the full app shell until device auth and one tvOS emulator core are both judged feasible.
- If emulation fails, continue with the library client while selecting a new core/frontend path.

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

### Milestone 4 — Downloads and cache management (1–1.5 weeks)

Deliverables:

- File selection and adapter compatibility checks.
- Streaming queue with progress/cancel/retry.
- Safe ZIP/7z handling only where required.
- Cache manifest, size limit, LRU eviction, repair, and clear-cache UI.
- tvOS purge recovery.

Acceptance:

- Downloaded bytes are authenticated, validated, and never fully buffered in memory.
- Interrupted and failed downloads leave no playable partial file.
- Malicious archive path/size fixtures are rejected.
- Deleting or purging cached files does not corrupt the library database.

### Milestone 5 — Single-system emulation (2–3 weeks)

Deliverables:

- EmulatorKit contracts and SameBoy adapter.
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
- File naming, supported-extension selection, archive validation, and LRU eviction.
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
| tvOS purgeable storage | ROMs and unsynced saves may disappear | Server as source of truth; immediate sync; repairable cache manifest |
| Emulator core licensing | Static linkage may affect the app's license/source obligations | Per-core audit before merge; automated attribution inventory |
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
| First core candidate | SameBoy, pending feasibility/license gate |
| Rendering | Metal-backed native surface |
| Physical input | GameController; Siri Remote for UI/menu, controllers for gameplay |
| Metadata persistence | Rebuildable local cache; RomM remains authoritative |
| tvOS offline support | Best effort only; no durability guarantee until server sync |
| Multi-server support | Deferred |
| Initial distribution | TestFlight, then App Store if compliance gates pass |

Open product choices that do not block the architecture:

- Final app name and visual identity.
- Whether persistent iOS downloads are exposed through Files/document sharing.
- Default ROM cache sizes per platform.
- Whether a library-only release should ship before emulation is complete.

---

## 15. First implementation backlog after plan approval

Create these issues in order:

1. Record ADRs for platform baseline, project boundaries, v5-only compatibility, auth, and storage.
2. Stand up a clean RomM 5.0.0 development server and export `/openapi.json`.
3. Produce a 4.9/reference-to-5.0 API compatibility report.
4. Run the SameBoy iOS/tvOS build, license, rendering, audio, controller, and save spike.
5. Scaffold the two app targets and shared packages.
6. Add CI for iOS/tvOS build, unit tests, and OpenAPI contract validation.
7. Implement the central API transport, redacted logging, and error model.
8. Implement Keychain server identity and credential storage.
9. Implement device authorization domain state machine and tests.
10. Build iOS and tvOS pairing screens.
11. Implement platform/ROM/collection repositories and fixture-backed contract tests.
12. Build Home and library navigation separately for iOS/iPadOS and tvOS.
13. Add details, search, favorite/user properties, and capability-aware UI.
14. Add the streaming download queue and repairable cache manifest.
15. Promote the proven emulator spike into EmulatorKit and the first adapter.
16. Add battery-save and play-session synchronization.
17. Complete release hardening, attribution, privacy, and App Review work.

No production app code should be written before issues 1–4 have clear outcomes.

---

## 16. Definition of done for 1.0

Version 1.0 is done only when:

- A new user can pair both an iPhone/iPad and Apple TV without entering a password into the app.
- Both apps browse, search, and display a permission-filtered RomM 5 library reliably.
- A supported GB/GBC game downloads, launches, plays at full speed, exits cleanly, and restores focus/navigation state.
- Battery saves round-trip through RomM between iOS and tvOS without silent overwrite or known corruption.
- Play history is accurate and excludes paused time.
- tvOS recovers from purged metadata, artwork, and ROM caches.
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
- [SameBoy](https://github.com/LIJI32/SameBoy)
- [Provenance](https://github.com/Provenance-Emu/Provenance)
