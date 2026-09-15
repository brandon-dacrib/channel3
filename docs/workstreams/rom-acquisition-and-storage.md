# ROM acquisition and storage workstream

## Mission

Safely turn an authorized RomM file into a validated local playable file while honoring different iOS and tvOS storage lifecycles.

## Owns

- Streaming transfer, progress, cancellation, retry, and resumability where supported.
- File selection validation, safe naming, hashing, and bundled-libretro-core compatibility checks.
- Bounded ZIP/7z extraction and archive attack defenses. ZIP is implemented
  (`Channel3Domain.ROMArchive`: streaming stored/DEFLATE expansion, CRC-32
  verification, traversal/symlink/bomb/limit defenses, core-aware entry
  selection, archive pass-through for MAME-family and DOSBox Pure). 7z and RAR
  are refused with an actionable message rather than expanded.
- iOS/iPadOS persistent download manifest, limits, repair, LRU eviction, and clear-cache behavior.
- tvOS session staging, file leases, end-of-flow cleanup, and startup orphan sweep.

## Required lifecycle

1. The application requests acquisition only after a user selects Play on tvOS.
2. Stream into a unique staging directory and never expose a partial file as playable.
3. Validate and prepare only formats required by the selected bundled libretro core.
4. Return a scoped playable-file lease to the emulator coordinator.
5. On tvOS, releasing or cancelling the lease deletes ROM, archive, and prepared artifacts. Startup removes leftovers after abnormal termination.
6. Save files live outside disposable ROM staging; unsynced saves are preserved for retry.

## Start-now tasks

1. Define the playable-file lease protocol and cleanup semantics.
2. Build a fake streaming server and interruption/resume fixtures.
3. ~~Add malicious archive fixtures for traversal, absolute paths, symlinks, entry count, and decompressed size.~~ Done for ZIP in `ROMArchiveTests`; fixtures are synthesized in-test so no archive is committed.
4. Specify manifest repair after external deletion on iOS and crash leftovers on tvOS.
5. Establish disk-space preflight and cleanup error behavior.

## Completion gate

- Memory overhead remains bounded independently of ROM size.
- Cancellation/failure leaves no playable partial file.
- Active files and pending saves cannot be evicted.
- No tvOS ROM or preparation artifact remains after normal exit, handled failure, or cancellation; startup cleanup handles forced termination.
