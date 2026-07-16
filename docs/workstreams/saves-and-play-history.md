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
