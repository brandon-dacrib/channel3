# Agent coordination

## Shared rules

- One agent owns a workstream at a time. Ownership includes its implementation paths and corresponding tests.
- Agents may read every document but should not revise another workstream's brief while it is owned.
- Changes to shared domain protocols, generated API configuration, package dependencies, deployment targets, or persistence formats require a short decision entry below before implementation.
- Generated OpenAPI files are never hand-edited.
- All emulation uses bundled libretro cores hosted by EmulatorKit's shared frontend. Neither the frontend nor a core imports RomM networking; the application layer coordinates acquisition, saves, and launch.
- Feature code never calls `retro_*` functions directly, and the app never downloads executable cores.
- tvOS has no Downloads UI or persistent ROM cache. Play creates session-scoped files that are automatically cleaned.
- Unsynced battery saves are never treated as disposable cache data.
- Every third-party source, core artifact, build recipe, generated asset, or copied reference implementation must be recorded in [`license.md`](license.md) in the same change; no shipping target consumes an unreviewed row.

## Proposed path ownership

| Workstream | Owned implementation paths |
| --- | --- |
| Foundation and API | `Apps/`, workspace/project files, `Packages/Channel3Domain/`, `Packages/Channel3API/` |
| Authentication and sessions | auth/session features in `Packages/Channel3Features/`, credential/session services in `Packages/Channel3Data/` |
| Library experience | library repositories in `Packages/Channel3Data/`, library UI in `Packages/Channel3Features/` and platform app targets |
| ROM acquisition and storage | download/file/cache services in `Packages/Channel3Data/` |
| Emulation runtime | `Packages/EmulatorKit/` and gameplay presentation |
| Libretro core integration | `LibretroCores/`, core build tooling, pinned revisions, manifests, licenses and core qualification tests |
| Saves and play history | save/sync/play-session services in `Packages/Channel3Data/` plus application coordinators |
| Quality and release | `Tests/`, CI configuration, release checklists and attribution inventories |

The core-integration owner maintains source/artifact facts in [`license.md`](license.md); Quality/release owns final compliance sign-off and verifies the signed archive/notices against that ledger.

Where the proposed paths overlap, the narrower feature owner writes the implementation and the Foundation owner reviews the public interface.

## Shared interface handoffs

| Producer | Interface | Consumers |
| --- | --- | --- |
| Foundation and API | domain entities, repositories, API transport/error model | Every feature |
| Authentication and sessions | authenticated session and capability snapshot | Library, downloads, saves |
| Library experience | selected ROM and file metadata | Acquisition, gameplay |
| ROM acquisition and storage | validated local playable-file lease | Emulation runtime |
| Emulation runtime | libretro frontend host contract, lifecycle events and battery-save hooks | Core integration, saves/history, controller support |
| Libretro core integration | qualified build-time bundled core plus descriptor/vtable/capabilities | Emulation runtime, library compatibility, quality |
| Saves and play history | preflight result and exit-sync status | Gameplay UI |

The playable-file lease is especially important: releasing it ends access to the local ROM. On tvOS, release triggers deletion of the session directory; on iOS/iPadOS it may reference a retained download.

## Decision log

Add entries as `YYYY-MM-DD — decision — owner — affected workstreams`.

- 2026-07-15 — tvOS acquires ROMs only from Play and deletes ROM/preparation artifacts automatically; no Downloads UI or persistent ROM cache — product — Library, Acquisition, Emulation, Quality.
- 2026-07-15 — all on-device emulation uses build-time bundled libretro cores through one shared EmulatorKit frontend; prefer official signed Apple core artifacts/recipes when provenance and release gates pass, with a reproducible source/static fallback; Gambatte libretro is the first GB/GBC core — product — Emulation, Controller, Acquisition, Saves, Quality.
- 2026-07-15 — libretro core build/integration/qualification is an independent agent workstream from the reusable EmulatorKit frontend — product — Emulation, Core Integration, Quality.
- 2026-07-16 — use RomM's published EmulatorJS catalogue as the platform-to-core compatibility baseline. Core selection remains a typed, build-time allowlist; unqualified cores must fail with a clear missing-core message and are never downloaded at runtime — product — Library, Acquisition, Emulation, Core Integration, Quality.
- 2026-07-16 — use the Apple TV simulator only for the current implementation and verification loop; maintain a single `games.channel3.atv` install on the designated simulator — product — Quality, Library, Emulation.
- 2026-07-16 — controller gameplay shortcuts are persisted as two-button chords in app preferences; save points use each core's libretro serialization and are stored by RomM game/core identity under Application Support — Emulation runtime — Controller, Saves, Library, Quality.
- 2026-07-25 — which file of a multi-file RomM entry boots is a user-visible choice made on the ROM detail screen, not an inference in the acquisition layer. `ServerConnectionCoordinator.romURL` takes an explicit `RomMGameFile`; the app layer's `rankedLaunchFiles(_:core:)` only supplies the *default* ordering, using the core's `contentExtensions` plus the now-public `ROMArchive.ignoredExtensions`/`descriptorExtensions` so a server-side file list and an archive's contents are ranked by identical rules — Library — Acquisition, Emulation, Core Integration, Quality.
- 2026-07-25 — ROM transfers stream to disk and report progress: `HTTPTransport.download(_:to:progress:)` writes through a `URLSessionDownloadTask` rather than buffering a `Data`, lands on a `.partial` sibling that is moved into place only on success, and returns a non-2xx body in memory so an error payload is never written where a ROM is expected. A default protocol extension preserves buffering for transports that implement only `data(for:)` — Foundation and API — Acquisition, Library, Quality.
- 2026-09-25 — content downloads resume instead of restarting, and the bar says when nothing is arriving. `HTTPTransport.download(_:to:progress:)` now streams through a data task into the destination file, reports bytes-so-far and the expected final size rather than a fraction, appends a `206 Partial Content` body to the file (any other 2xx replaces it), and keeps whatever it wrote when the connection drops. `RomMServerClient.downloadROMFile`/`downloadFirmware` share `downloadResumably`, which re-requests from the file's current size with a `Range` header under `RomMDownloadRetryPolicy` (20 s idle timeout per attempt, up to six consecutive attempts without a byte, 1/2/4/8 s backoff, 416 restarts from nothing, HTTP errors and cancellation never retry). `ROMAcquisition` publishes a `ROMDownloadStatus` whose label switches to "Waiting for the server…" after five quiet seconds and names a resumed attempt, and redraws only when the words would change. Reason: the App Review server sits behind Tailscale Funnel, whose relay measurably drops for a minute or three several times a day, and build 44 would freeze its bar for the full 60 s idle timeout in such a window; the 2.1(a) rejection itself turned out to be the controller requirement (next entry), but the transport had to stop treating a dropout as fatal either way — Foundation and API — Acquisition, Library, Quality.
- 2026-09-25 — the app requires a game controller for play and says so where Review Guideline 2.4.3 requires it — in the App Store description ("required to play") and the review notes — because tvOS has no accepted Info.plist declaration (App Store Connect rejects the Boolean `GCRequiresControllerUserInteraction`, ITMS-90039, and Apple documents the dictionary form for iOS/visionOS only); `Channel3/Info.plist` keeps `GCSupportsControllerUserInteraction` and lists `GCSupportedGameControllers` = ExtendedGamepad + MicroGamepad; the gameplay view overlays `ControllerRequirementNotice` whenever the core runs unpaused with no extended gamepad connected, and the detail screen captions Play the same way. The Siri Remote stays pause/exit only in gameplay; mapping its microGamepad to D-pad/A/Start is a separate, device-qualified change. Reason: App Review's screenshot for the 1.0 (44) rejection was NES *Elite*'s title screen — download and core both fine — on an Apple TV with no controller, reported as a stuck loading bar — Controller — Library, Quality, Emulation.
- 2026-10-17 — controller profiles resolve **game override → platform override → default** at launch, as a pure function (`ControllerProfileSet.resolve(platformSlug:romID:)` in EmulatorKit), and are applied to the app's single `ControllerInputProvider` (`activate(platformSlug:romID:)` in `LibraryGameView.start`, `activateDefaultProfile()` in `endSession`) — never by creating a second provider. The provider's own setters edit whichever scope is active, which outside gameplay is always the default profile, so the Settings mapping table keeps its meaning. Overrides are whole profiles created as a copy of what the scope resolved to (a game's from its platform's override when one exists), stored as one JSON blob in `UserDefaults` (`games.channel3.atv.controller.profiles`); the build ≤ 52 per-key bindings seed the default profile once and are not written again. Gameplay shortcuts stay global. The stick/D-pad relation is the one profile field the session reads (`LibretroSession.stickMode`) because it is applied inside `LibretroInputProfile.retroPadInput`, after the provider — Emulation runtime, Controller — Library, Quality.
- 2026-07-25 — platforms with no bundled core stay visible in the library, shaded and unfocusable (`.disabled`), with the reason printed on the card. Hiding them is indistinguishable from a library that failed to load; and because the card cannot be selected, the explanation must be readable without selecting it, so it replaces the card subtitle rather than living in an alert. `PlatformSupport` is the single resolver for this, shared by the cards and the detail screen — Library — Acquisition, Emulation, Core Integration, Quality.
- 2026-07-23 — archive expansion is an acquisition-layer step, never an emulation one: the app expands a downloaded ZIP with `Channel3Domain.ROMArchive` and hands the core a plain file, except for cores that declare `acceptsArchivedContent` (MAME family, DOSBox Pure), which receive the archive untouched. Each core owns its accepted `contentExtensions`; the acquisition layer only consumes them to rank archive entries. Formats we cannot expand (7-Zip, RAR, ZIP64, encrypted) fail with an actionable message rather than reaching a core — Acquisition — Library, Emulation, Core Integration, Quality.
- 2026-09-16 — firmware comes from RomM, never from the bundle. A BIOS-dependent core (`requiresExternalBIOS`) is playable exactly when RomM's platform payload lists an upload matching `requiredBIOSFileNames`; `platformSupport(for:)` upgrades `.requiresBIOS` to `.supported` on that evidence, and `ServerConnectionCoordinator.stagedFirmwareDirectory(for:game:)` downloads the files from RomM's firmware content endpoint into a per-platform Caches directory that becomes the core's system directory. The app still ships no firmware and gives the user no way to sideload it; the only path is uploading to RomM. Pairing requests `firmware.read` — product — Library, Acquisition, Emulation, Quality.
- 2026-09-16 — the library shows only what this build can play. `playablePlatforms(_:)`/`playableGames(_:)` in `LibraryView.swift` drop every platform, shelf entry, hero, search hit, and browse result whose `PlatformSupport` is not `.supported`, and Surprise Me draws only from playable platform IDs. This reverses the 2026-07-25 shade-and-disable decision on the maintainer's call: a system Channel 3 cannot run (unbundled core, firmware it does not ship, or no core in RomM's catalogue) is absent, not explained. The unplayable `PlatformSupport` cases stay for the ROM detail screen and the launch guard, which can still be handed a game the filter never saw. Which platforms are which is `platform-support.md` — product — Library, Quality.
- 2026-12-03 — server-side enums are open sets. RomM extends string enums in minor releases (5.4 added `delete` to the `/sync/negotiate` actions), so any enum decoded from a RomM response needs an explicit fallback case or a lenient decode; a closed Swift enum inside a list turns one new word into a failure of the whole response. `RomMSyncOperation.Action.unsupported` and the lenient `rom_user.status` are the pattern, and `RomMServerCompatibilityTests` holds the fixtures. A sync `delete` is honoured by moving the local save to a conflict backup, never by destroying it.
- 2026-09-13 — optional RomM 5.2 capabilities are gated on the heartbeat's release string, never probed. `RomMServerVersion` parses `SYSTEM.VERSION`, `RomMServerCapability` names the first release that shipped each feature, and `RomMHeartbeat.supports(_:)` is the only gate; a version the app cannot read supports nothing. Probing is not an alternative — RomM 5.1 answers `GET /roms/random` with 422 rather than 404, because `random` falls through to `/roms/{rom_id}` and fails integer validation. RomM publishes no API version (rommapp/romm#4169), and an `api_version` added upstream would first appear in 5.3+, so a 5.2 server would never report one. Every gated path keeps the pre-5.2 behaviour as its fallback, so no capability is ever required — Foundation and API — Library, Acquisition, Quality.
- 2026-12-22 — the device token is sent to the paired origin and nowhere else, and server-supplied strings are data until proven otherwise. `RomMServerClient.artwork` attaches `Authorization` only when `ServerOrigin.isSameOrigin(as:)` holds (scheme, host and port) and refuses a URL that is not HTTP(S); RomM's own metadata carries absolute URLs on other hosts (`url_logo`), which are fetched without it. Any new request built from a server-supplied URL must make the same check rather than pass the token through. Server-supplied paths go through `ServerOrigin.percentEncodedPath` before they reach `URLComponents` (whose setters trap), a server-supplied name becomes a file name only through a function that reduces it to one path component (`BatterySaveSync.stagingFileName`), and a save state shorter than the core's `retro_serialize_size()` is zero-padded by the host before `retro_unserialize` sees it — security review — API, Library, Saves, Emulation.

## Integration order

1. Land domain/API contracts and fixtures.
2. Integrate pairing and capability derivation.
3. Integrate library repositories and platform-native navigation.
4. Connect selected ROM metadata to acquisition through a playable-file lease.
5. Integrate the shared emulator runtime with the first qualified libretro core and controller input.
6. Add save negotiation, push-on-exit, and play-session reporting.
7. Run cross-platform hardening and release gates.
