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

## Current state (as of build 14, July 17, 2026)

Nothing in this workstream is implemented yet. What exists and what's missing:

- **Local storage is now writable on device.** Build 14 fixed the on-device
  crash by moving the libretro system directory and save points into
  `Library/Caches` (`LibraryView.emulatorStorageDirectory`). Caches is the only
  persistent-writable location on real tvOS, but it is **purgeable** — fine for
  emulator scratch and save-state convenience, but per the safety boundary
  above, unsynced battery saves must not be left there as their only copy. See
  the `tvos-writable-storage` learning and [`../core-build-learnings.md`].
- **The host exposes save STATES but not battery SRAM.**
  `LibretroSession.saveState()/loadState()` wrap `retro_serialize`/
  `retro_unserialize` (full snapshots). There is **no** access to
  `retro_get_memory_data(RETRO_MEMORY_SAVE_RAM)` / `retro_get_memory_size`,
  which is where cartridge battery saves live. Battery-save sync needs this
  added to `LibretroHostC` first.
- **The API client has no save endpoints.** `RomMServerClient` implements
  heartbeat, device auth, platforms, collections, roms, rom-file content, and
  artwork only. RomM 5 exposes `/api/saves` and `/api/states` (per-rom, keyed by
  `rom_id`, optionally tagged with an `emulator`), which are not called yet.
- **Layering constraint (binding, from `../coordination.md`).** EmulatorKit and
  cores must not import RomM networking. The app layer coordinates ROM
  acquisition, saves, and launch. So SRAM bytes cross the boundary as data:
  EmulatorKit exposes SRAM read/write; the app does all `/api/saves` I/O.

## Next step: battery-save (SRAM) → RomM sync

Agreed scope: battery saves first (save states deferred). Build in this order so
each step is independently testable:

1. **Expose SRAM from the host.** Add `romm5_libretro_save_ram()` /
   `romm5_libretro_save_ram_size()` (and a write-back for restore) over
   `retro_get_memory_data(RETRO_MEMORY_SAVE_RAM)` /
   `retro_get_memory_size(...)` in `LibretroHostC`, surfaced on
   `LibretroSession` as `batterySave() -> Data?` and
   `loadBatterySave(_:)`. Cores with no battery back size 0 → treat as
   "no save." Add an `EmulatorKitTests` check that a core reporting SRAM
   round-trips bytes through write→read.
2. **Add RomM save endpoints to the client.** `listSaves(romId:)`,
   `downloadSave(...)`, and `uploadSave(romId:emulator:fileName:data:)`
   (multipart) on `RomMServerClient`, with fixtures pinned from a real RomM 5
   server (start-now task 1). Bearer token stays in the app/keychain layer.
3. **Pull-before-play.** In the launch path (`LibraryView` /
   `ServerConnectionCoordinator`), before creating the session, fetch the latest
   remote save for the rom, compare against the local Caches copy by
   hash/mtime, and stage the chosen bytes via `loadBatterySave`. Record the
   known remote version for conflict detection.
4. **Push-on-exit.** On teardown, read `batterySave()`, write it atomically to
   the local staging path (temp write → hash → atomic replace), then upload to
   RomM. Only mark durable once RomM accepts; otherwise keep the smallest retry
   artifact and surface "sync pending."
5. **Conflict = keep both.** If the remote changed since the recorded version,
   never overwrite — preserve both and expose a recovery choice.
6. **Durability UI + retry.** Show pending/durable/failed status and retry at the
   next foreground opportunity.

Deferred to a later increment: save-state (`/api/states`) sync and play-history
reporting.

### Open questions to resolve before step 2

- Exact `/api/saves` request/response shape and multipart field names in RomM 5
  (pin fixtures from a live server; do not guess).
- What `emulator` tag RomM expects, and whether it must match RomM's EmulatorJS
  core names or is free-form (affects cross-device round-trip with the web app).
- Whether battery saves should key on the parent rom id or the rom-file id
  (mirror the `ROMs-v2` cache-namespace correction already made for downloads).
