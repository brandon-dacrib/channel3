# Libretro core integration workstream

**Scope:** build-time bundled libretro cores for on-device emulation on iOS, iPadOS, and tvOS 18.0 or later\
**First core:** SameBoy for Game Boy and Game Boy Color\
**Status:** actionable implementation plan\
**Research snapshot:** July 15, 2026

## Mission

Make every on-device emulator in Channel 3 a reproducible, licensed, build-time bundled libretro core that can be selected through a typed registry and hosted by the shared EmulatorKit frontend. Reuse the official libretro Apple artifacts and build recipes wherever their provenance and release properties meet Channel 3's gates.

SameBoy is the first proving core. Success means a physical iPhone, iPad, and Apple TV can run a staged `.gb` or `.gbc` file through SameBoy, accept the normalized controller snapshot, restore and flush battery/RTC memory, stop cleanly, and release the tvOS playable-file lease so all disposable ROM artifacts are deleted.

Libretro is mandatory for on-device emulation. A native SameBoy frontend, a second emulator abstraction, runtime-downloaded core, writable plugin directory, dynamic core marketplace, or JIT path is not an acceptable substitute.

## Decisions fixed for implementation

- Use the libretro API, not the RetroArch frontend. RetroArch is a separate reference frontend under GPLv3; Channel 3 does not copy or link it. The reusable work is the per-core libretro port, official Apple artifacts, and MIT-licensed `libretro-super` build pipeline. The frontend/core split and canonical [`libretro.h`](https://docs.libretro.com/development/cores/developing-cores/) interface remain explicit.
- Treat the [libretro core list](https://docs.libretro.com/guides/core-list/) as a discovery catalog, not proof that every listed core works on every Apple platform. Require the core to appear in the official arm64 [iOS](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/) and [tvOS](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/) inventories and then pass Channel 3's own device qualification. At this research snapshot, both inventories publish SameBoy.
- Prefer an app-bundled, code-signed `.dylib` using the same packaging model documented for RetroArch on Apple platforms. Apple's libretro guide says cores must be built into the application and cannot be installed or updated at runtime; it also provides separate iOS and tvOS build flows through [`libretro-super`](https://github.com/libretro/libretro-super) ([Apple compilation guide](https://docs.libretro.com/development/retroarch/compilation/ios/)).
- A shipping core is immutable executable code inside the signed app bundle. `dlopen`/`dlsym` are permitted only inside EmulatorKit's allowlisted bundle-module loader and only for descriptor-named resources under `Bundle.main`; the app has no downloader/updater, writable executable/plugin directory, arbitrary path loader, JIT entitlement, writable/executable memory path, or server-selected native implementation. A reproducible statically linked product remains the fallback when the module route fails provenance, licensing, integration, or App Review gates. This keeps the architecture within App Review Guideline 2.5.2's prohibition on downloading/installing/executing code that changes functionality ([Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)).
- Host all cores through the shared EmulatorKit frontend. Feature and application code never calls `retro_*` directly.
- Run at most one libretro session in the process at a time. The API makes no thread-safety guarantee and cores are designed as single instances; all calls for one session stay on one serial emulation executor ([libretro lifecycle and thread-safety notes](https://docs.libretro.com/development/cores/developing-cores/)).
- SameBoy normal content loading is single-cartridge, single-player v1. Link cable, subsystem loading, SGB multiplayer, core cheats, rewind, run-ahead, save states as a user feature, rumble, camera, and achievements are not v1 commitments.
- The selected core is known before ROM acquisition. On tvOS, controller preflight succeeds first, Play starts acquisition, the app passes a scoped playable-file lease to EmulatorKit, and release after teardown deletes the ROM/archive/preparation directory.

## Ownership boundary

The frontend and core integration are separate workstreams even though they meet in `Packages/EmulatorKit/`.

| Concern | Libretro core integration owns | EmulatorKit frontend owns | Other owner |
| --- | --- | --- | --- |
| Cores | Official artifact/recipe discovery, source provenance, vendoring, patches, reproducible Apple products, per-core registration and qualification | Loading an allowlisted bundled module or selecting a static vtable, then enforcing one active session | — |
| Libretro ABI | The pinned header input, exported-entry audit, per-core command/capability inventory, compatibility tests | Generic lifecycle driver and callback implementations | — |
| Video/audio | Declared pixel formats, geometry/timing limits, core output fixtures | Metal presentation, audio buffering/rate control, interruption handling | Emulation runtime |
| Input | Per-core RetroPad port/device/action map and contract tests | `retro_input_poll`/`retro_input_state` bridge | Controller support produces a normalized, non-UI `GameBoyInputSnapshot` |
| Content | Extensions, `need_fullpath`, firmware, maximum tested size, and load behavior in the descriptor | Building `retro_game_info` and retaining the lease through teardown | ROM acquisition validates/extracts/stages and owns cleanup |
| Saves | Declared memory regions, restore/snapshot rules, size/version tests | Pausing and copying core memory on the emulation executor; lifecycle hooks | Saves/history owns atomic persistence, RomM negotiation/sync, conflict handling, and unsynced retention |
| Options | Supported keys, allowed values, defaults, reload requirements, migrations | Generic option store, libretro environment responses, and UI-neutral option APIs | Gameplay UI decides what settings to expose |
| Files/VFS | Per-core file-access inventory and manifest policy | Sandboxed VFS and directory callbacks | Acquisition owns ROM files; saves owns durable save files |
| Licensing | Dependency/source closure, SPDX data, notices, source revision, patch record | No core-specific licensing logic | Quality/release assembles the app-wide attribution screen and release inventory |

Core-specific conditionals are allowed only in a descriptor/adapter in `LibretroCores/`. They must not spread through the generic frame loop, Metal, audio, input ownership, acquisition, or RomM networking code.

## Proposed repository outputs

The implementation agent should keep the paths narrow so it does not collide with the frontend agent:

```text
LibretroCores/
  API/
    libretro.h
    LibretroCoreVTable.h
    LibretroCoreDescriptor.schema.json
  Build/
    import-buildbot-core.sh
    reproduce-libretro-super-core.sh
    build-static-fallback.sh
    verify-core.sh
    generate-symbol-prefix.py
  Vendor/BuildRecipes/
    libretro-super.lock.json
  Vendor/SameBoy/
    upstream.lock.json
    LICENSE
    Core/...
    BootROMs/...
    libretro/...
  Patches/SameBoy/
    series
    # empty unless the qualification or static-fallback path requires a patch
  Artifacts/SameBoy/
    iOS/sameboy_libretro_ios.dylib
    tvOS/sameboy_libretro_tvos.dylib
  Generated/SameBoy/
    boot-rom-arrays/...
    sameboy-core.json
  Tests/SameBoy/...
```

`Artifacts/` represents release inputs; repository policy may keep the exact hashed zips in Git/LFS or an immutable internal artifact store. It must never point at a mutable buildbot URL during an Xcode/CI build. `Packages/EmulatorKit/` consumes `LibretroCoreVTable` and generated descriptors but remains owned by the frontend workstream. If project-generation files are Foundation-owned, submit the core resources/targets and generated artifacts as a small handoff instead of editing shared project files without coordination.

## Source, revision, and update policy

### Reuse ladder

Apply this order for SameBoy and every later core:

1. Use the core list to identify candidates, then require an exact artifact in both Apple buildbot inventories. Record the URLs, fetch time, zip and uncompressed Mach-O SHA-256 values, architecture, minimum OS, load commands, linked libraries, exported libretro entries, and runtime system info.
2. Use that artifact for the first frontend/device feasibility proof. It is already compiled for the target and avoids spending the first spike recreating solved Apple port work.
3. Pin the `libretro-super` commit/Apple recipe, its core fetch mapping, the resolved upstream core commit, `libretro.h`, compiler/Xcode profile, patches, generated assets, and licenses. The buildbot's mutable `latest/` location and timestamp alone are not provenance.
4. Ship the official artifact directly only if it can be mapped to those exact inputs, its redistribution obligations are satisfied, and the release archive/signing tests pass. Otherwise, reproduce the official `.dylib` recipe from the pinned inputs and compare ABI, exports, dependencies, system info, AV behavior, saves, and fixtures with the official artifact.
5. Add a channel3-specific wrapper or static build only when steps 1–4 cannot satisfy an explicit gate. Document the failed gate and keep the divergence from the official recipe minimal and reviewable.

Official Apple availability is evidence of portability, not automatic release admission. A core still needs per-core licensing, firmware/content, save compatibility, performance, lifecycle, and App Review qualification.

### Initial pins

Use these as spike candidates, then commit their hashes to the lock files:

- SameBoy release `v1.0.3`, resolved to full commit [`208ba4afabffab9edde416f2dbb8ae459e34adb8`](https://github.com/LIJI32/SameBoy/commit/208ba4afabffab9edde416f2dbb8ae459e34adb8). It was the current release at this research snapshot ([release notes](https://github.com/LIJI32/SameBoy/releases/tag/v1.0.3)). Never pin only a mutable branch or abbreviated SHA.
- Canonical frontend header candidate: `libretro-common` commit [`7b65980289817843ec406bbab37ce2dc01864d7f`](https://github.com/libretro/libretro-common/blob/7b65980289817843ec406bbab37ce2dc01864d7f/include/libretro.h). SameBoy may compile against the header vendored in its pinned source if changing it is unsafe, but the lock must hash both headers and an ABI test must prove `RETRO_API_VERSION` and all used structures/commands agree.
- Resolve and pin a full `libretro-super` commit before the spike imports or reproduces a production candidate. Record the iOS/tvOS entry scripts, shared build recipe, core fetch mapping, local adaptations, and MIT license hash. Do not record `master` as a revision.

`upstream.lock.json` must record repository URL, release/tag, full commit, source archive SHA-256, vendored file-list SHA-256, license-file SHA-256, libretro-header commit/SHA-256, boot-ROM generator/tool versions, applied patch IDs/SHA-256, official artifact URLs/hashes, reproduced product hashes, and the date/reviewer of the license review. `libretro-super.lock.json` records its full commit, recipe files/hashes, resolved core mapping, license hash, and any local diff.

### Vendoring rule

Production products build offline from checked-in, reviewable source or consume an already imported immutable artifact that passed the direct-reuse gate. Vendor only the pinned source closure needed by SameBoy's libretro target plus upstream license and changelog/provenance files. Do not run a network checkout or fetch a buildbot `latest/` artifact from Xcode, CI archive jobs, or app startup.

The source closure for the pinned libretro Makefile is `Core/`, `libretro/`, generated boot-ROM arrays derived from `BootROMs/`, and root version/license inputs. Record the precise file list instead of copying the entire repository. Start from the pinned `libretro-super` Apple recipe and SameBoy's [libretro source list and Apple build rules](https://github.com/LIJI32/SameBoy/blob/208ba4afabffab9edde416f2dbb8ae459e34adb8/libretro/Makefile); record any difference instead of silently replacing the official pipeline.

### Update rule

Core updates are normal source changes reviewed in a PR, never runtime updates. An update PR must:

1. Change the full upstream commit and all content hashes.
2. Change the imported artifact and/or `libretro-super` recipe hashes and show how they resolve to the new source/toolchain inputs.
3. Show upstream release/security changes since the old pin.
4. Rebase or remove every local patch, with a patch-range diff.
5. Regenerate descriptors, generated boot arrays, notices, SBOM/provenance, and golden fixtures.
6. Run all artifact inspection, build, ABI, save-compatibility, deterministic-output, lifecycle, and physical-device gates.
7. Explicitly test old `.srm` and `.rtc` fixtures before the pin can move.

## Licensing and attribution gate

SameBoy's repository license is Expat/MIT for all files except `iOS/` and `HexFiend/`; the `iOS/` directory has an additional condition requiring written permission for digital-marketplace distribution ([pinned SameBoy LICENSE](https://github.com/LIJI32/SameBoy/blob/208ba4afabffab9edde416f2dbb8ae459e34adb8/LICENSE)). Therefore:

- Compile the `libretro/` port and its `Core/`/`BootROMs/` dependencies only. Do not compile, copy code from, or link SameBoy's native `iOS/` frontend. Do not use upstream's `ios` application target.
- `libretro-super` is MIT-licensed and may be pinned/adapted with its notice. RetroArch's GPLv3 frontend is reference material only and is not a Channel 3 dependency.
- An official buildbot binary retains the core's own license obligations. Do not assume the zip contains adequate notices or corresponding-source provenance; direct redistribution is blocked until the dependency closure and required source/notice offer are known.
- Make CI emit the compiler input list and fail if a path begins with `Vendor/SameBoy/iOS/` or `Vendor/SameBoy/HexFiend/`.
- Include SameBoy's copyright and Expat text, the pinned libretro header identified as **Permissively licensed** using upstream's terminology, any file-level notice found in that exact header, boot-ROM source attribution, patch list, upstream URL, full revision, and build configuration in the app's third-party notices. Track the final header hash and notice in [`../license.md`](../license.md).
- Generate an SPDX/CycloneDX-compatible dependency record from the descriptor. The quality/release workstream owns the combined user-facing notice, but a core cannot cross the license gate until its own record is complete.
- Do not bundle proprietary Nintendo boot ROMs. SameBoy includes reverse-engineered open boot ROMs; its core documentation confirms external BIOS files are optional ([SameBoy libretro core documentation](https://docs.libretro.com/library/sameboy/)).

The release gate requires a human review of the actual linked source closure and notices, recorded in [`../license.md`](../license.md). A repository-level license label is not sufficient evidence.

## Apple artifact and build design

### Device products

The preferred shipping inputs are separate thin dynamic modules already built for each platform:

- iOS/iPadOS device: `sameboy_libretro_ios.dylib`, arm64 Mach-O built with the `iphoneos` SDK.
- tvOS device: `sameboy_libretro_tvos.dylib`, arm64 Mach-O built with the `appletvos` SDK.

Import an exact official buildbot zip for the feasibility spike, not an unrecorded file copied out of a RetroArch installation. Before it enters an app target, inspect the uncompressed Mach-O with `file`, `lipo -info`, `otool -l/-L`, `nm`, and `codesign`; reject a wrong platform, unsupported minimum OS, simulator slice, unexpected dependency/rpath, missing entry, JIT/dynarec dependency, or unexpected executable initializer. Xcode embeds and code-signs the accepted module as part of the application archive.

The official buildbot inventories are device-only evidence. Build separate iOS Simulator and tvOS Simulator modules from the pinned recipe for automated integration tests, or use a stub core where a core cannot support Simulator. Never combine device and Simulator slices with `lipo`. If the fallback produces an XCFramework/static archive, keep its per-platform variants separate ([creating a multiplatform binary framework](https://developer.apple.com/documentation/Xcode/creating-a-multi-platform-binary-framework-bundle?language=objc)).

### Compiler baseline

When direct binary reuse does not cross the provenance gate, reproduce the official `libretro-super` Apple recipe with the selected Xcode's `xcrun clang`, SDK path, linker, and `libtool`. Record `xcodebuild -version`, clang version, SDK build/version, target triple, flags, recipe commit/diff, and input hashes. Preserve official flags unless a measured/documented requirement changes them; the following hardening flags are desired where compatible:

```text
-target <platform triple>
-isysroot <xcrun SDK path>
-O2 -DNDEBUG
-std=gnu11
-D__LIBRETRO__
-DGB_DISABLE_TIMEKEEPING
-DGB_DISABLE_REWIND
-DGB_DISABLE_DEBUGGER
-DGB_DISABLE_CHEATS
-fvisibility=hidden
-fno-common
-ffunction-sections -fdata-sections
```

Do not add `-march=native`, host-derived Git metadata, timestamps, absolute checkout paths, or an unpinned RGBDS tool. Disable LTO for the first source-rebuild comparison so symbol and dependency audits remain transparent; enable it later only with equivalent gates.

The implementation baseline is the pinned `libretro-super` iOS/tvOS entry scripts plus SameBoy's upstream libretro Makefile/source list. First reproduce their `.dylib` output with no Channel 3 source patch. If that is impossible, capture the command transcript and exact recipe diff before introducing a wrapper. A static wrapper using deterministic `libtool -static -D` is the last fallback, not the starting assumption.

### Boot-ROM generation

Upstream generates C arrays from boot-ROM binaries and may invoke RGBDS. App builds must not depend on an unpinned package-manager tool:

1. Pin RGBDS and every generator input by version and SHA-256 in the lock.
2. Commit the generated C arrays used by ordinary offline builds.
3. Provide a separate regeneration command that builds from the pinned assembly and fails unless regenerated bytes match the committed arrays.
4. Record the SHA-256 of every generated boot binary/array and include its source/license attribution.

If deterministic regeneration cannot be demonstrated, stop at the source/reproducibility gate.

## Core packaging, loading, and registration

Every libretro core exports the same public names (`retro_init`, `retro_run`, and so on). Separate bundled Mach-O modules naturally keep those symbols in separate loader images, which is one of the main reasons to reuse the official Apple artifacts instead of immediately inventing static symbol rewriting.

For the preferred bundled-module path:

1. Compile a registry of approved descriptors into the app. A descriptor names a platform-specific bundle resource; neither RomM metadata nor user input supplies a library filename or path.
2. Resolve the resource strictly beneath `Bundle.main` in the signed app bundle. Reject symlinks, writable locations, missing resources, unexpected Mach-O platform/architecture/load commands, and anything absent from the release allowlist.
3. Call `dlopen` only in this loader and retain the returned module handle. Resolve the complete required `retro_*` entry set with `dlsym(handle, ...)`; never use `RTLD_DEFAULT`, scan directories, or fall back to a bare filename/search path.
4. Build `LibretroCoreVTable` from those handle-scoped entries and validate `retro_api_version` and runtime system info against the descriptor before content acquisition/launch continues.
5. Retain one handle for the complete session. After `retro_unload_game`, `retro_deinit`, callback teardown, and save handoff, invalidate the vtable and close the handle before releasing the playable-file lease.
6. Test two fixture modules exporting identical unprefixed `retro_*` names and prove each handle resolves and runs its own implementation.

The final Xcode archive step must prove every shipped core module is embedded, signed by the app's signing identity, immutable in the installed bundle, declared in the release inventory, and inaccessible through any updater or arbitrary-path API.

If a core must be statically linked, then—and only then—generate a forced-include prefix header from pinned `libretro.h`, map every entry to `channel3_<core>_retro_*`, hide/localize non-entry globals, create one vtable registration shim, and audit with `nm`. The static path must still pass a fake-second-core collision test. Do not post-process the final app binary.

## Per-core manifest and compiled descriptor

Every core has one human-reviewable JSON manifest validated against `LibretroCoreDescriptor.schema.json`. Generation must fail if required fields are missing, and the same data must produce the compiled registry entry, loader/static vtable metadata, and app attribution inventory.

Minimum schema:

```json
{
  "schemaVersion": 1,
  "id": "tv.channel3.libretro.sameboy",
  "displayName": "SameBoy",
  "upstream": {
    "repository": "https://github.com/LIJI32/SameBoy",
    "tag": "v1.0.3",
    "commit": "208ba4afabffab9edde416f2dbb8ae459e34adb8",
    "license": "MIT"
  },
  "libretro": {
    "apiVersion": 1,
    "entryNamespace": "standard",
    "singleInstance": true,
    "requiresJIT": false,
    "requiredVFSVersion": 0
  },
  "packaging": {
    "kind": "bundledDylib",
    "recipe": "libretro-super",
    "iosResource": "sameboy_libretro_ios.dylib",
    "tvosResource": "sameboy_libretro_tvos.dylib"
  },
  "platforms": {
    "ios": { "minimumOS": "18.0", "architectures": ["arm64"] },
    "tvos": { "minimumOS": "18.0", "architectures": ["arm64"] }
  },
  "systems": ["gb", "gbc"],
  "content": {
    "extensions": ["gb", "gbc"],
    "needFullpath": false,
    "blockExtract": false
  },
  "video": { "pixelFormats": ["XRGB8888"] },
  "input": {
    "ports": 1,
    "device": "RETRO_DEVICE_JOYPAD",
    "map": "gameBoyToRetroPadV1"
  },
  "firmware": {
    "required": [],
    "externalOverridesEnabled": false,
    "embedded": ["SameBoy open DMG/GBC boot ROMs"]
  },
  "saveMemory": [
    { "id": "RETRO_MEMORY_SAVE_RAM", "suffix": ".srm", "required": false },
    { "id": "RETRO_MEMORY_RTC", "suffix": ".rtc", "required": false }
  ],
  "features": {
    "reset": true,
    "serialization": "qualification-only",
    "subsystems": false,
    "rumble": false,
    "achievements": false
  }
}
```

The final SameBoy manifest must additionally contain official zip/Mach-O hashes, artifact source and fetch date, pinned build-recipe commit/hash, upstream source/archive/header/license hashes, packaging kind, resource names, expected Mach-O platform/minimum OS/dependencies/exports, compiler profile ID, supported and locked core options, environment-command inventory, firmware filenames/hashes, audio rate and geometry ranges observed in qualification, save-region compatibility version, fixture hashes, notice paths, and test evidence IDs. Values reported by `retro_get_system_info` at runtime must match the manifest or launch fails with a typed compatibility error. A static fallback changes `packaging.kind`, resource fields, and entry namespace without changing the application-facing descriptor/vtable contract.

## Libretro contract required of the shared frontend

This section is the handoff to the EmulatorKit frontend agent. Core integration supplies a fake core contract suite that verifies these behaviors; it does not implement a second frontend.

### Lifecycle and execution

Use one serial executor for all core calls and memory access. The baseline order is:

1. Resolve the compiled descriptor, acquire the process-wide core-session lock, and load its allowlisted bundle module or static registration into a `LibretroCoreVTable`.
2. Verify the complete required entry set and `retro_api_version() == RETRO_API_VERSION`.
3. Install environment, video, batch-audio, input-poll, and input-state callbacks.
4. Call `retro_init()`, then `retro_get_system_info()` and validate it against the manifest.
5. Configure core options and port 0 as `RETRO_DEVICE_JOYPAD`.
6. Construct `retro_game_info` from the validated lease and call `retro_load_game()`.
7. Query AV information, restore declared save regions, then begin `retro_run()` frame calls.
8. Pause at a frame boundary for backgrounding, interruption, save snapshots, controller-owner transitions, and stop.
9. On stop: neutralize input; snapshot/hand off save regions; call `retro_unload_game()` if load succeeded; call `retro_deinit()` if init succeeded; release callbacks and buffers; invalidate the vtable and close a dynamic module handle if present; release the session lock; then release the playable-file lease.

Every partial failure unwinds the successful prefix of this sequence. `retro_deinit()` still runs after an initialized core whose content load failed. No `retro_*` call or memory-region copy may race `retro_run()`.

### Environment callback baseline

Unknown commands return `false` and are logged with core ID, command number, and lifecycle phase. Never crash or claim support without implementing the command.

| Command family | Frontend behavior | SameBoy v1.0.3 use |
| --- | --- | --- |
| Pixel format | Accept descriptor-approved software formats and reject others. SameBoy launch requires `RETRO_ENVIRONMENT_SET_PIXEL_FORMAT` with `XRGB8888`. | Required for load |
| System/save directories | Return stable, sandboxed, per-core paths for the session. Never return `.`. System is read-only from the core's perspective; durable writes go through save hooks. | Gets system directory during init; does not request save directory |
| Core options | Implement v2 registration, English language fallback, `GET_VARIABLE`, update notification, and visibility changes. Retain v1/v0 parsing in the fake-core suite only if the frontend advertises those versions. | Registers v2/v2-intl with fallbacks and polls variables/update |
| Logging | Supply a bounded logger that strips paths/secrets and is safe on the emulation executor. | Optional upstream fallback exists; Channel 3 should supply it |
| Input | Advertise bitmask input, record controller/input descriptors, and answer port 0 RetroPad state from one immutable normalized snapshot per poll. | Required; bitmask has scalar fallback |
| Geometry | Validate against descriptor maxima and atomically reconfigure presentation on `SET_GEOMETRY`. | Used after model/option changes |
| Subsystems | Parse and record metadata but reject subsystem launch in v1 product policy. | SameBoy registers two-player link metadata |
| Memory maps/achievements | May record maps for diagnostics; do not expose achievements or remote memory inspection in v1. Return accurately. | SameBoy submits maps and support flag |
| Rumble | Return `false` in v1; do not install a dummy function pointer. | SameBoy degrades safely when unavailable |
| VFS | Return an interface only if the requested version and sandbox operations are fully supported. | Not requested by pinned SameBoy |

SameBoy's pinned libretro implementation is the primary source for this exact inventory ([`libretro.c`](https://github.com/LIJI32/SameBoy/blob/208ba4afabffab9edde416f2dbb8ae459e34adb8/libretro/libretro.c)); the pinned [canonical header](https://github.com/libretro/libretro-common/blob/7b65980289817843ec406bbab37ce2dc01864d7f/include/libretro.h) defines command and structure semantics.

### Core options policy

The frontend stores raw key/value strings scoped by core ID and descriptor option-schema version. The core manifest owns the allowlist, allowed values, upstream default, Channel 3 default override, whether a value is live or reload-required, and migrations when upstream renames a key/value.

For the SameBoy spike:

- Start from upstream defaults and prove them; do not infer UI labels as stable values.
- Keep normal single-cart load. Do not call `retro_load_game_special` or expose dual/link options.
- Lock rumble to `never` while controller rumble is deferred.
- Use `sameboy_rtc=accurate` for deterministic tests. The product default may remain upstream's `sync to system clock` only after `.rtc` restore/flush behavior passes device tests.
- Initially expose only model, monochrome palette, color correction, light temperature, border, high-pass filter, and interference options. A product UI is not required for the first playable spike; defaults must work without one.
- Apply restart-required values before load. Live changes set the variable-update latch exactly once and are consumed on the emulation executor.

### Content and firmware

The core descriptor is the source of compatibility truth used by acquisition. SameBoy reports `gb|gbc`, `need_fullpath=false`, and loads content bytes from `retro_game_info.data`; libretro documents the full-path versus in-memory modes in its [content-loading contract](https://docs.libretro.com/development/cores/developing-cores/).

Requirements:

- Acquisition performs safe archive extraction, extension/header validation, size limits, and hashing. Pass only a complete `.gb`/`.gbc` payload; never pass a ZIP/7z stream or partial download to SameBoy.
- The content buffer remains immutable through `retro_load_game`. Keep the playable-file lease until full teardown even if the core copies the bytes, preserving a uniform ownership contract.
- The core has no networking and receives no RomM token, URL, client, or server metadata.
- SameBoy has embedded open boot ROMs and requires no firmware. It nevertheless checks the frontend system directory for optional overrides. In v1, give it an existing empty per-core system directory and set `externalOverridesEnabled=false`, forcing the licensed embedded fallback.
- A future external-firmware feature requires a product/legal decision plus manifest filename, size, hashes, required/optional status, provenance, and a read-only app-managed installation path. It may not search the ROM staging directory or the process working directory.

### VFS policy

The shared frontend should implement a versioned, deny-by-default libretro VFS before admitting a core that requests it. The pinned header's [VFS interface](https://github.com/libretro/libretro-common/blob/7b65980289817843ec406bbab37ce2dc01864d7f/include/libretro.h) is the contract.

- Normalize libretro `/` separators without allowing `..`, absolute-path escape, symlink escape, or URL/network schemes.
- Bind virtual roots to the active read-only content lease, per-core read-only system directory, bounded disposable scratch directory, and an explicitly writable save scratch directory if a future core needs native file saves.
- Implement and test the complete advertised version: open/close, size/tell/seek/read/write/flush, remove/rename/truncate, stat/mkdir, and directory iteration as applicable. Never return a higher interface version than is complete.
- Track handles per session, reject use after stop, and prove teardown closes them before the tvOS lease is released.
- SameBoy's initial manifest declares VFS version 0 because the pinned core does not request the interface. Its native optional-boot-ROM read is constrained by the system-directory path above and must be covered by a filesystem-access test.

### Firmware manifest rules

Every core declares firmware even when the required list is empty. Each item includes canonical filename, alternate filenames if any, required/optional status, size, accepted cryptographic hashes, license/provenance classification, source policy, and failure text. Missing required firmware fails before content load; optional firmware produces a deterministic chosen-path record.

SameBoy v1 declares no required external firmware. Upstream documents optional `dmg_boot.bin` and `cgb_boot.bin`, but Channel 3 v1 disables overrides and qualifies the embedded boot ROMs instead ([SameBoy BIOS documentation](https://docs.libretro.com/library/sameboy/)).

### Save-memory contract

After successful content load and before the first frame, query each manifest region with `retro_get_memory_size` and `retro_get_memory_data`. A nonzero size with a null pointer, a size outside the descriptor's qualified range, or an incompatible stored length is a typed launch error; never truncate or partially apply a save.

For SameBoy single-cart mode:

- Persist `RETRO_MEMORY_SAVE_RAM` as the `.srm` payload when present.
- Persist `RETRO_MEMORY_RTC` independently as the `.rtc` payload when present. Upstream's SameBoy core documentation names both files and treats them as frontend save-directory artifacts ([save layout](https://docs.libretro.com/library/sameboy/)).
- Copy into/out of these pointers only while the core is paused on its serial executor. The pointers become invalid at unload.
- The core adapter supplies region IDs, suffixes, size constraints, and core/save compatibility version. The saves workstream supplies stable RomM file identity, atomic storage, conflict handling, upload/retry, and retention.
- Battery and RTC data live outside the tvOS ROM staging directory. Unsynced data survives exit, cleanup failure, app relaunch, and offline operation.
- Stop ordering is: pause, neutralize input, copy both regions, atomically hand them to durable save storage, unload/deinit, then release the ROM lease. A save-sync network failure must not retain the ROM staging directory.

Also qualify `retro_serialize`/`retro_unserialize` in the core harness because it is valuable for lifecycle diagnostics and future features, but do not make save states or rewind part of v1 product scope.

### Normalized input handoff

The controller workstream supplies `GameBoyInputSnapshot`; it never passes `GCController`, UIKit, SwiftUI, or callbacks into the core. On `retro_input_poll`, the frontend latches one immutable snapshot. `retro_input_state` exposes it on port 0 as `RETRO_DEVICE_JOYPAD`, supporting the bitmask query and scalar fallback.

The SameBoy map is exact:

| Normalized Game Boy action | Libretro ID |
| --- | --- |
| Up, Down, Left, Right | `RETRO_DEVICE_ID_JOYPAD_UP/DOWN/LEFT/RIGHT` |
| A | `RETRO_DEVICE_ID_JOYPAD_A` |
| B | `RETRO_DEVICE_ID_JOYPAD_B` |
| Start | `RETRO_DEVICE_ID_JOYPAD_START` |
| Select | `RETRO_DEVICE_ID_JOYPAD_SELECT` |

Pause, resume, reset confirmation, exit, controller claiming, touch presentation, Siri Remote control-plane input, remapping, and focus ownership stay outside the core. Pause/disconnect/owner changes neutralize the snapshot before any subsequent frame. Libretro's RetroPad abstraction and polling contract are documented in its [input API](https://docs.libretro.com/development/input-api/).

## SameBoy first-core spike

The spike is a release-blocking integration proof, not throwaway code. It should land in these increments:

1. **Official artifact proof:** confirm SameBoy in both official Apple inventories; import exact iOS/tvOS zips; hash and inspect the Mach-O products; load them on physical devices through a minimal handle-scoped libretro harness.
2. **Provenance decision:** pin `libretro-super`, its Apple recipe/core mapping, SameBoy source, header, toolchain, source closure, generated assets, and licenses. Decide direct official-artifact reuse versus a reproduced `.dylib`; record why the chosen path crosses the release gate.
3. **Reproduction/fallback:** reproduce device and Simulator modules from pinned inputs and compare them with the official artifact. Only if required, generate the smallest static fallback with entry prefix/localization and a deterministic archive.
4. **Registry:** generate `sameboy-core.json`, compiled registry metadata, loader/static vtable adapter, environment-command inventory, and a two-module/static fake-core isolation test.
5. **Contract harness:** execute the complete lifecycle with synthetic callbacks, a licensed homebrew ROM fixture, deterministic normalized input, AV hashes, save RAM, RTC, serialization, option changes, load failure, and repeated teardown.
6. **Frontend integration:** hand the descriptor/vtable to EmulatorKit; show frames and play audio through the shared frontend; no SameBoy-specific loop or platform branch and no packaging knowledge above EmulatorKit.
7. **App lifecycle:** connect Play/acquisition, controller preflight, save hooks, stop, module close, and tvOS lease cleanup. Induce cancel, network failure, core-load failure, backgrounding, controller disconnect, and forced termination.
8. **Physical qualification:** run the matrix below and capture evidence in the descriptor/release inventory.

Specific SameBoy assertions:

- `retro_api_version` matches the pinned frontend header.
- Runtime system info reports SameBoy, extensions `gb|gbc`, and `need_fullpath=false`.
- `XRGB8888` is the only required first-release pixel format.
- Audio batch callback, reported sample rate, and frame timing stay stable for a 30-minute run.
- A known GB and GBC homebrew fixture produces deterministic frame/audio hashes under fixed options and scripted input. Tests using wall-clock RTC use an injected fixture policy, not flaky current-time hashes.
- Battery RAM survives launch/play/flush/exit/relaunch byte-for-byte. RTC advances according to the chosen option and restores from `.rtc` without corrupting `.srm`.
- Twenty init/load/run/unload/deinit cycles in one process leave no growing heap, stale callback, open file, retained content lease, or stuck `initialized`/dual-device state. The pinned implementation's global state makes this a mandatory regression test.
- Failure after init or during load still deinitializes and releases the lease.
- SameBoy uses embedded boot arrays when the isolated system directory is empty and cannot read a similarly named file from content staging or the working directory.

## Test strategy and device matrix

### Automated on every core change

- Lock/schema/hash/patch/source-closure/license validation.
- Imported-artifact inspection for both Apple platforms: zip/Mach-O hashes, arm64 platform/minimum OS, load commands, dependencies/rpaths, libretro export completeness, code-signing state, size, and runtime system info. The mutable buildbot index is never consulted by an archive build.
- When source-rebuilding, run two clean builds from different checkout paths and compare generated inputs, modules or static core units after approved normalization, symbol allowlists, and build manifests. Any irreducible SDK metadata is documented field-by-field rather than ignored wholesale.
- Device-archive compile/link for `generic/platform=iOS` and `generic/platform=tvOS` plus Simulator unit/integration tests.
- `nm`, architecture/load-command, dependency, signature, and final archive scans proving that every core `.dylib` is allowlisted and signed, or every static core is registered/isolated, with no unknown plugin or executable resource.
- Source/binary scan allows `dlopen`/`dlsym` only in the reviewed Bundle-only loader and fails on directory scanning, arbitrary/writable paths, bare-name fallback, core-updater endpoints, `MAP_JIT`, executable-memory allocation, or enabled dynarec/JIT flags. Release entitlement inspection must show no JIT entitlement.
- Fake-core tests for every advertised environment callback, unsupported command behavior, lifecycle unwind, malformed geometry/audio, invalid option values, VFS escape attempts, save size mismatch, and callbacks after teardown.
- SameBoy golden GB/GBC frame/audio/input fixtures, save RAM/RTC round trips, serialization round trip, option reload/update, empty firmware directory, malformed content, and 20-cycle leak/handle checks.
- tvOS integration fixture proving the lease is retained during play and released on normal exit, cancel, handled failure, and disconnect exit; startup cleanup removes only orphaned ROM/preparation artifacts and preserves save files.

Use only redistributable homebrew/test ROMs with a recorded license and SHA-256. Do not put commercial ROMs, proprietary BIOS, user saves, account data, or RomM credentials in the repository or CI artifacts.

### Physical-device release matrix

| Class | Minimum coverage | Required evidence |
| --- | --- | --- |
| Oldest supported iPhone | One device at the lower supported performance tier | 30-minute GB and GBC runs; audio underruns, frame pacing, input latency, thermal/memory, background/resume, 20-cycle teardown |
| Current iPhone | One current arm64 device | Same functional suite; touch and physical-controller normalized input parity |
| Oldest supported iPad | One device at the lower supported tier | Same functional suite; rotation/window interruption if supported by app UI |
| Oldest supported Apple TV | Apple TV model that product/release policy actually permits on tvOS 18 | 30-minute GB/GBC runs; controller preflight/disconnect; pause/exit; memory pressure; 20 play/download/cleanup cycles |
| Current Apple TV 4K | Current target hardware | Same suite; repeated streamed Play and startup-orphan cleanup |

The quality workstream must name exact device models/OS builds before the physical gate starts. Simulators do not satisfy module loading/signing (or static-link), audio, thermal, input latency, memory-pressure, or tvOS cleanup acceptance.

## Agent-sized implementation packages

Each package should be independently reviewable and avoid shared application paths until its stated handoff.

| Package | Work | Deliverable / gate | Dependency |
| --- | --- | --- | --- |
| LC-1 Reuse/provenance | Inventory/import official Apple artifacts; pin SameBoy, libretro-super recipe, header and tools; vendor source closure; license review | Artifact report, locks, notices, source list, no restricted-folder inputs | None |
| LC-2 Descriptor schema | Define JSON schema, C vtable/descriptor ABI, generator and validator | Fake descriptors compile and invalid manifests fail | Coordinate public C types with frontend |
| LC-3 Apple products | Bundle-loader proof; reproduce official iOS/tvOS `.dylib` products and Simulator variants; add static/prefix fallback only if gated | Signed device modules or justified static products; two-core isolation test | LC-1, LC-2 |
| LC-4 SameBoy profile | Environment inventory, options, content, firmware, input, save regions, notices | Valid generated SameBoy descriptor and registration | LC-1, LC-2 |
| LC-5 Contract harness | Fake frontend/callback recorder, golden ROM fixtures, lifecycle/save/RTC tests | Green Simulator suite and device harness build | LC-3, LC-4 |
| LC-6 EmulatorKit handoff | Connect vtable/descriptor to shared frontend without core-specific loop code | Physical frame/audio/input proof | Frontend baseline, LC-5 |
| LC-7 Storage/save integration | Lease retention/release, `.srm`/`.rtc` handoff, failure unwind | tvOS cleanup and relaunch save proof | Acquisition and saves contracts, LC-6 |
| LC-8 Qualification | Performance, leaks, binary/entitlement scans, notices, exact device evidence | All acceptance gates signed | LC-7, quality/release |

Do not combine LC-1 through LC-5 into an opaque “add SameBoy” change. The build/symbol machinery must be reviewable before application integration.

## Acceptance gates

### Gate 1 — provenance and legal

- Full immutable revisions and hashes are committed.
- License review covers every compiler input and generated asset.
- No SameBoy `iOS/` or `HexFiend/` source is compiled or copied.
- Notices/SBOM/patch provenance are complete; no proprietary firmware or ROM fixture is present.

### Gate 2 — qualified Apple products

- Exact official iOS and tvOS artifacts are hashed/inspected and run in the spike; no release build reads mutable buildbot state.
- The selected shipping product is either mapped to complete official artifact provenance or produced by clean offline builds from the recorded recipe/source/Xcode profile.
- Device and Simulator variants remain separate.
- Boot arrays regenerate from pinned inputs.
- A bundled module exposes the complete standard libretro entry set and only expected additional symbols/dependencies; a static fallback exposes its unique descriptor and complete prefixed entries.
- Two cores with identical original `retro_*` names resolve through the correct module handles, or through unique static registrations, without cross-resolution.

### Gate 3 — libretro contract

- ABI version and runtime info match the manifest.
- Every advertised environment command, option, directory, input, video, audio, VFS level, firmware rule, and memory region has a passing contract test.
- Unsupported commands/features return accurate failures.
- All failure points unwind without calls after teardown.

### Gate 4 — SameBoy correctness

- Licensed GB and GBC fixtures render/play at stable full speed with deterministic fixed-condition hashes.
- Normalized A/B/directions/Start/Select mapping is exact and neutralizes on pause/disconnect.
- `.srm` and `.rtc` restore/flush/relaunch pass; old-version fixtures remain compatible for any proposed update.
- Twenty same-process cycles pass leak, handle, callback, global-state, and lease checks.

### Gate 5 — platform lifecycle

- Physical iPhone, iPad, and Apple TV evidence passes the named matrix.
- Background, audio interruption, controller disconnect, memory pressure, cancel, load failure, and exit are safe.
- tvOS Play-time staging is retained only while required and deleted after stop/cancel/failure; startup removes crash leftovers while durable unsynced saves remain.

### Gate 6 — release compliance

- Release archive contains only descriptor-allowlisted, app-signed bundled core modules and/or audited static core products. It contains no downloaded/updatable/writable/arbitrary-path core mechanism and has no JIT entitlement/path.
- Attribution is visible and matches the exact linked revision.
- App Review notes describe bundled on-device emulation accurately if the release owner chooses to include such notes.
- Quality/release signs the binary, license, performance, and device evidence.

## Risks and mitigations

| Risk | Mitigation / trigger |
| --- | --- |
| A mutable buildbot binary cannot be traced to exact source/toolchain inputs | Use it for feasibility only; pin `libretro-super` and upstream source; reproduce the module for release unless complete provenance is available |
| A general-purpose module loader accidentally accepts user/server code | Compile the descriptor allowlist; resolve only canonical `Bundle.main` resources; handle-scoped `dlsym`; no scan/search/fallback/update API; archive tests |
| SameBoy native iOS licensing condition accidentally enters the app | Minimal source closure, compiler-input audit, restricted-path CI failure, human license gate |
| Imported module has a wrong platform/minimum OS, dependency, rpath, or signature behavior | Inspect each exact Mach-O before integration and the signed archive after Xcode; physical-device gate on both platforms |
| Duplicate core/internal symbols | Preferred modules use handle-scoped `dlsym`; static fallback uses generated complete API prefix, hidden/local symbols, `nm` allowlist, and fake second core |
| Upstream header drift | Pin/hash both headers, generated entry list, compile-time structure assertions, runtime API check, update PR gate |
| Boot-ROM generation depends on mutable host tools | Pin RGBDS/generators, commit deterministic arrays, regeneration/hash CI |
| Core globals leak state across sessions | One active session, serial executor, 20-cycle tests; carry a minimal upstreamable reset patch if the spike proves it is needed |
| RTC/save layout changes across core revisions | Separate `.srm`/`.rtc`, descriptor compatibility version, byte fixtures from every shipped pin, block update on mismatch |
| Core reads outside sandbox through native stdio rather than VFS | Dedicated system-directory path, source/file-access inventory, empty-dir/decoy-file test, reject cores whose native access cannot be contained |
| Product metadata requests an unbundled core/system | Registry allowlist before download; typed unsupported-system error; server never supplies executable identifiers or paths |
| tvOS cleanup races a core file handle/save copy | Stop on serial executor, copy saves, unload/deinit, prove handles closed, then release lease |
| Device performance differs from Simulator | Oldest-device physical gates and 30-minute telemetry; no Simulator-only acceptance |

## Open questions requiring explicit decisions or spikes

1. Which exact Xcode release/build and SDK builds are the reproducible release profile? Record them in LC-3; do not silently use “latest.”
2. Can the exact official SameBoy iOS/tvOS artifacts be mapped to immutable source, `libretro-super` recipe, toolchain, and license inputs? If yes, direct reuse remains eligible; if not, they are feasibility/reference artifacts and Channel 3 ships a reproduced module.
3. Does the preferred app-bundled `.dylib` loader, embedding, signing, and review path pass on physical iOS/tvOS and the release archive? If not, use the documented static fallback; do not broaden the loader.
4. If static fallback is needed, does `ld -r` on the selected Xcode preserve the generated default-visible prefixed entries and localize every hidden SameBoy global exactly as expected for both device platforms? The `nm` gate decides; if not, evaluate a pinned LLVM `objcopy --redefine-syms`/localization step rather than weakening isolation.
5. Does SameBoy v1.0.3 fully reset `initialized`, device-count, option, AV, and callback-related globals across 20 init/deinit cycles? If not, make the smallest documented/upstreamable patch and add a regression fixture.
6. What exact `.rtc` payload and compatibility metadata does the RomM server accept alongside `.srm`? Until saves answers, preserve both locally and never discard an unrecognized RTC region.
7. Should the product default `sameboy_rtc` to upstream `sync to system clock` or deterministic `accurate`? Decide after restore/offline/time-change tests.
8. Are optional user-supplied boot ROM overrides ever a product feature? v1 says no; enabling them later requires firmware UX, provenance/legal policy, hashes, and sandbox work.
9. Which exact Apple TV models are supported by product policy, and is the oldest tvOS 18-capable model performant enough? Quality/release must name and test the floor before launch claims.
10. Should per-game core options ship in v1, or only fixed reviewed defaults? Either choice uses the same descriptor; gameplay UI owns exposure.
11. Does the final App Store review package need additional emulator/content authorization notes? Product/legal/release owns that decision; it does not change the no-downloaded-code architecture.

## Definition of done

This workstream is complete only when the official Apple SameBoy work has been reused to the maximum extent its provenance permits; the chosen bundled module or justified static fallback is pinned, licensed, reproducible, and isolated through a typed descriptor/vtable; the same shared EmulatorKit frontend hosts it on physical iOS/iPadOS and tvOS devices; controller input arrives solely through the normalized RetroPad bridge; battery and RTC memory survive relaunch and failed sync; twenty lifecycle cycles are clean; tvOS session ROM artifacts disappear after teardown; and release inspection proves there is no downloaded/updatable/writable-path executable core, server-selected implementation, arbitrary loader, or JIT path.
