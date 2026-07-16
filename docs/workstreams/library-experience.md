# Library experience workstream

## Mission

Build a responsive, permission-aware RomM library with native navigation patterns for touch devices and Apple TV.

## Owns

- Platform, ROM, collection, search, favorite, and detail repositories/use cases.
- Pagination, filtering, metadata merge, stale/offline presentation, and artwork loading.
- iPhone tabs, iPad sidebar/detail, and tvOS focus-driven shelves/grids.
- Focus and scroll restoration after details and gameplay.
- File selection UI based on compatibility with libretro cores bundled in the app.

## Platform boundary

- iPhone/iPad may expose Downloads and manual Download actions.
- tvOS exposes neither. A supported ROM detail presents Play; Play hands selection to acquisition and displays inline progress.

## Start-now tasks

1. Define lightweight list/card models separately from full ROM details.
2. Create a 10,000-ROM paginated fixture and partial-permission variants.
3. Specify independent loading/error/empty states for Home shelves.
4. Prototype tvOS focus restoration and large-library grid behavior.
5. Define the selected-ROM/file handoff consumed by ROM acquisition.

## Interfaces consumed

- Authenticated capability snapshot.
- Foundation repository and paging protocols.
- Bundled libretro core compatibility query exposed by EmulatorKit.
- Acquisition launch state: checking, downloading, preparing, ready, cancelled, failed.

## Completion gate

- Large-library browsing stays bounded and does not instantiate every detail model.
- Hidden resources and partial scopes never leave broken controls.
- Navigation state survives refresh, detail navigation, and return from gameplay.
- tvOS has no persistent-download affordance or storage-management burden.
