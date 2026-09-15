# Saves and play history workstream

## Mission

Make battery saves durable through RomM and report accurate play history without blocking the emulation loop.

## Owns

- Atomic battery-save file writes and hashing.
- Device-bound RomM sync negotiation and session completion.
- Pull-before-play, push-on-exit, retry state, and conflict preservation.
- Play-session start/stop reporting and active-duration accounting.
- User-visible durability and sync status.

## Safety boundary

ROM files are disposable on tvOS; unsynced battery saves are not. A failed upload must retain the smallest safe retry artifact and clearly report that durability is pending. Never claim success until RomM accepts the save.

## Start-now tasks

1. Pin save/device/sync/play-session API fixtures from RomM 5.
2. Define an emulator-facing save coordinator protocol with deterministic flush completion.
3. Specify keep-both conflict behavior and recovery UI states.
4. Build fault tests for app interruption between temp write, atomic replace, hash, upload, and sync completion.
5. Define play-duration rules excluding pause/background time.

## Handoff contract

- Before launch: return a prepared local save location plus its known remote/version state.
- During play: accept nonblocking dirty/flush notifications.
- On exit: atomically flush, attempt sync, and return durable, pending retry, conflict, or failed status.

## Completion gate

- Saves round-trip between iOS and tvOS without silent overwrite.
- Local writes remain atomic under interruption and low-storage faults.
- tvOS pending durability is visible and retried at the next foreground opportunity.
- Play history excludes paused time and tolerates failed network completion.

## Current state (as of build 22, July 18, 2026)

The end-to-end workstream is implemented for the tvOS client: SRAM is pulled before
play and pushed on exit, device-wide negotiation uses a stable `autosave` slot,
conflicts preserve both branches, sync status is visible, and complete play sessions
retry after offline exits. Live multi-device qualification remains required.

- **Local storage is now writable on device.** Build 14 fixed the on-device
  crash by moving the libretro system directory and save points into
  `Library/Caches` (`LibraryView.emulatorStorageDirectory`). Caches is the only
  persistent-writable location on real tvOS, but it is **purgeable** — fine for
  emulator scratch and save-state convenience, but per the safety boundary
  above, unsynced battery saves must not be left there as their only copy. See
  the `tvos-writable-storage` learning and [`../core-build-learnings.md`].
- **The host now exposes battery SRAM (step 1 done).** In addition to save
  STATES (`saveState()/loadState()` over `retro_serialize`/`retro_unserialize`),
  `LibretroHostC` now wraps `retro_get_memory_data(RETRO_MEMORY_SAVE_RAM)` /
  `retro_get_memory_size` via `channel3_libretro_save_ram_size` /
  `_copy_save_ram` / `_load_save_ram`, surfaced on `LibretroSession` as
  `batterySave() -> Data?` and `loadBatterySave(_:) -> Bool`. Cores with no
  battery report size 0 → `batterySave()` returns nil; a mismatched-size restore
  is rejected rather than truncated. A round-trip is covered by
  `EmulatorKitTests/BatterySaveTests`, which drives the real host against a
  minimal in-tree fixture core (`Sources/TestCoreC/TestLibretroCore.c`, a
  test-only dynamic-library product located at runtime via `dladdr`).
- **The API client now has battery-save endpoints (step 2 done).**
  `RomMServerClient` conforms to `RomMSaveSyncing`: `listSaves(romID:)`
  (`GET /api/saves?rom_id=`), `downloadSave(saveID:)`
  (`GET /api/saves/{id}/content`), and `uploadSave(romID:emulator:fileName:data:overwrite:)`
  (`POST /api/saves` — `rom_id`/`emulator`/`overwrite` are **query** params;
  only the file rides the multipart body under field `saveFile`). Modeled by
  `RomMSave`, which decodes newer server fields (`content_hash`, `slot`,
  `download_path`) leniently so older RomM 5.x builds still parse.
  `/api/states` save-state sync is also implemented. Shapes were drafted from
  RomM `master` source, **not yet confirmed against a live server** — see the
  resolved/remaining questions below.
- **Layering constraint (binding, from `../coordination.md`).** EmulatorKit and
  cores must not import RomM networking. The app layer coordinates ROM
  acquisition, saves, and launch. So SRAM bytes cross the boundary as data:
  EmulatorKit exposes SRAM read/write; the app does all `/api/saves` I/O.

## Next step: battery-save (SRAM) → RomM sync

Agreed scope: battery saves first (save states deferred). Build in this order so
each step is independently testable:

1. **Expose SRAM from the host. — DONE (build 15, July 17, 2026).** Added
   `channel3_libretro_save_ram_size` / `_copy_save_ram` / `_load_save_ram` over
   `retro_get_memory_data(RETRO_MEMORY_SAVE_RAM)` / `retro_get_memory_size(...)`
   in `LibretroHostC`, surfaced on `LibretroSession` as `batterySave() -> Data?`
   and `loadBatterySave(_:) -> Bool`. Cores with no battery report size 0 →
   `batterySave()` returns nil; restore requires an exact SRAM-size match.
   Round-trip verified by `EmulatorKitTests/BatterySaveTests` against an in-tree
   fixture core. `swift test --package-path Packages/Channel3Shared` green.
2. **Add RomM save endpoints to the client. — DONE (drafted from source).**
   `listSaves(romID:)`, `downloadSave(saveID:)`, and
   `uploadSave(romID:emulator:fileName:data:overwrite:)` added to
   `RomMServerClient` (`RomMSaveSyncing`), covered by `Channel3APITests` with
   stubbed transports. Bearer token stays in the app/keychain layer. Shapes came
   from RomM `master` (`backend/endpoints/saves.py`), not a live capture —
   confirm request/response against the target server before the completion
   gate (start-now task 1 still owed as a live-fixture check).
3. **Pull-before-play. — DONE (build 22).** The app inventories all local SRAM,
   negotiates device-wide, executes every returned `autosave` download, confirms it,
   and stages the selected game's bytes before its first frame.
4. **Push-on-exit. — DONE (build 22).** Teardown writes SRAM atomically, computes
   its SHA-256 hash, negotiates, and uploads a device/session-bound slotted save.
   The local retry artifact remains until a later successful negotiation.
5. **Conflict = keep both. — DONE (build 22).** The local branch is copied to an
   on-device conflict file and uploaded to RomM as an archival null-slot save before
   the newer branch becomes the shared `autosave`; neither side is silently lost.
6. **Durability UI + retry. — DONE for the current lifecycle.** A transient banner in `LibraryView`
   surfaces `ServerConnectionCoordinator.batterySyncStatus`
   (syncing/synced/pending), and the gameplay view shows a launch-time
   confirmation ("Save loaded from RomM" / "Restored unsynced save") when a save
   is staged. Pending saves retry during the next device-wide negotiation, including
   when another game launches.

### Save-state (snapshot) sync — DONE, and now the primary save path

Battery saves only cover the subset of games with cartridge SRAM; **save states
(full snapshots) work for every game and are what the RomM web player uses**, so
they became the priority. Implemented and verified in the simulator (launching
Super Mario Bros. resumes the exact state saved in the web player):

- `RomMStateSyncing` on `RomMServerClient`: `listStates(romID:)`,
  `downloadState(stateID:)`, `uploadState(...)` over `/api/states` (parallel to
  saves; snapshot rides multipart under `stateFile`, no overwrite — states
  accumulate). `RomMState` model; `BatterySaveSync.remoteToPull` generalized
  over `RomMAssetRecord` for both saves and states.
- **RASTATE interop (key finding).** RomM states come from EmulatorJS, which
  wraps the raw `retro_serialize` blob in RetroArch's `RASTATE` container
  (magic `"RASTATE"`, a `MEM ` block + `END `, 8-byte aligned). Our host
  un/serializes the raw blob, so `EmulatorKit/RetroArchState` unwraps on load
  and wraps on save. Byte-exact against a real RomM `fceumm` state (13726-byte
  `MEM ` → 13752-byte container). Our `fceumm` proved snapshot-compatible with
  EmulatorJS's, so states round-trip both ways.
- App: `prepareStateResume` (pull latest snapshot) + `commitState` (upload a new
  snapshot); the launch path resumes the latest remote state (primes one frame,
  then unwraps + `loadState`), and each L+R save point uploads a RASTATE-wrapped
  snapshot. The durability banner was generalized from battery-only to any asset
  (`assetSyncStatus`).

Still owed for states: verify the reverse direction on a live server (a tvOS
save point loading in the web player — the wrap is unit-tested byte-exact but
not yet loaded by EmulatorJS), and a "start fresh" option since launch currently
auto-resumes the latest state.

### Play-history reporting — DONE (build 22)

Successful gameplay records immediate `last_played` for responsive heroes, then queues
a `/api/play-sessions` entry at exit with start/end timestamps and active duration.
Background time and the resume-choice prompt are excluded. The queue is stored in
UserDefaults, uploaded in batches of at most 100, and retained across network failure.

### Open questions — resolved from RomM source, pending live confirmation

Answered by reading RomM `master` (`backend/endpoints/saves.py`,
`backend/endpoints/responses/assets.py`); verify against the target server:

- **Request/response shape (resolved).** `POST /api/saves` takes
  `rom_id`/`emulator`/`slot`/`overwrite` (+ device-sync params) as **query**
  params and only `saveFile` (required) / `screenshotFile` (optional) as
  multipart file fields. `SaveSchema` fields are modeled by `RomMSave`.
- **`emulator` tag (resolved).** Free-form `str | None`; the server enforces
  nothing. For cross-device round-trips with the RomM web app it should still
  match RomM's EmulatorJS core name — decide the app's mapping when wiring
  step 4 (push-on-exit).
- **Keying (resolved).** Saves key on the **parent `rom_id`** (= `RomMGame.id`),
  not the rom-file id. `POST`/`GET` both take `rom_id`. (The `ROMs-v2`
  correction was about the download cache namespace — a separate concern.)

Still to confirm before the completion gate:

- Live capture of a real `/api/saves` upload + list round-trip on the target
  RomM 5.x server (the drafted shapes assume `master`; older 5.x may differ).
- Device-bound sync and screenshot behavior still need live qualification against the
  deployed RomM server/version and a second client, despite transport and coordinator
  regression coverage against the current upstream contract.
