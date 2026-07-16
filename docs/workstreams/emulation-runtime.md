# Emulation runtime workstream

## Mission

Prove and implement the reusable on-device libretro frontend/host shared across iOS, iPadOS, and tvOS. Building and qualifying individual cores is a separate workstream.

## Owns

- `EmulatorKit` as the Swift facade over the libretro frontend and `retro_*` lifecycle.
- Libretro environment, video, audio, input, VFS/file, core-option, save-memory, and teardown callbacks.
- Metal-backed video, audio, timing, pause/resume, interruption, and teardown.
- Gameplay presentation and application-level launch coordination.
- Battery-save hooks, without owning RomM synchronization.

## Does not own

- Fetching, pinning, patching, compiling, symbol-isolating, licensing, or qualifying Gambatte or any later libretro core.
- Per-core firmware/content policy beyond consuming a core descriptor through the shared frontend contract.

## Dependencies

- A validated playable-file lease from ROM acquisition.
- A qualified, build-time bundled core and descriptor from the libretro-core-integration workstream. The core may be an allowlisted app-bundle `.dylib` or a static fallback; EmulatorKit receives the same typed vtable either way.
- Controller events and ownership policy from the controller-support workstream.
- Save preflight/exit contracts from saves and play history.

## Start-now tasks

1. Define the C/Swift boundary by which a descriptor supplies a core vtable to the frontend, using a stub/test core until the first qualified artifact is available. Prove both the preferred app-bundled-module loader and a static test registration without exposing packaging details above EmulatorKit.
2. Validate environment negotiation, frame/audio callbacks, input polling, core options, save RAM, ROM unload, and `retro_deinit` behavior.
3. Measure video, audio, input latency, thermal behavior, and teardown across repeated launches with the first qualified core.
4. Define small application-facing capability/lifecycle protocols; keep `retro_*` calls internal to EmulatorKit.
5. Establish lifecycle events for launched, paused, resumed, stopping, save-flushed, and terminated.
6. Prove the frontend contains no networking knowledge and cannot retain a ROM lease after teardown.

## Completion gate

- Sustained full-speed GB/GBC play with stable audio on the oldest supported Apple TV.
- Twenty launch/exit cycles release video, audio, controller handlers, and playable-file leases.
- Backgrounding, interruption, controller disconnect, and audio-route changes fail safely.
- The same frontend contract hosts the qualified Gambatte libretro artifact on iOS and tvOS without platform-specific frontend forks.
- A stub core and Gambatte both pass the frontend lifecycle suite, demonstrating that application code is not core-specific.
- The frontend loads only compile-time-allowlisted cores from the signed, read-only app bundle. It exposes no executable-core download/update, writable plugin directory, server-selected implementation, dynamic marketplace, or JIT path.
