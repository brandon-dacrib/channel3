# Third-party licensing ledger

**Status:** living compliance record; no emulator core is release-approved yet\
**Last reviewed:** July 15, 2026

This ledger tracks third-party code, build tooling, binary artifacts, generated assets, firmware, and reference projects considered by romm5. It is an engineering compliance checklist, not legal advice. A repository label or successful App Store appearance is not a license review.

## Release rule

No third-party source or binary may enter a shipping target until its row has:

- an immutable version/tag/full commit and source URL;
- hashes for the license files, source closure, patches, generated assets, and shipped artifact;
- a file-level dependency/asset inventory rather than only a repository-level license label;
- a written conclusion covering commercial distribution, linking/aggregation, modification, notice, source-availability, firmware/asset, patent, and trademark obligations;
- exact notice text and any source-offer URL included in the release inventory and in-app acknowledgements;
- an owner, reviewer, review date, and release sign-off.

The official libretro buildbot is a binary distribution service, not a license grant. Every downloaded core retains the licenses and obligations of its exact source/dependency closure. A mutable `latest/` URL, filename, or successful RetroArch build is insufficient production provenance.

## Status meanings

| Status | Meaning |
| --- | --- |
| Reference only | May inform design; no source, binary, asset, or substantial copied text ships |
| Build-only candidate | May be used to produce artifacts; pinning and notice duties remain open |
| Shipping candidate | Intended release input, but one or more compliance gates remain open |
| Blocked | Must not ship until the named question is resolved |
| Approved | Exact reviewed revision/closure may ship under the recorded conditions |

`Approved` applies only to the exact revision, closure, patch set, packaging, and distribution model recorded here. Any update reopens review.

## Current inventory

| Project / artifact | Planned use | Candidate revision | License finding | Status | Required action before release |
| --- | --- | --- | --- | --- | --- |
| romm5 | Application and shared packages | This repository | AGPL-3.0-only; full text in root `LICENSE` | Shipping candidate | Project license selected by maintainer. This does not supersede each third-party core's separate terms; retain the source-offer and release-review gates below. |
| [RetroArch](https://github.com/libretro/RetroArch) | Apple/libretro implementation reference only | No code pin; documentation/repository references only | GPL-3.0 according to upstream `COPYING` and repository metadata | Reference only | Do not copy or link the frontend. Any proposed source reuse requires a new GPL compatibility and App Store distribution review first. Keep RetroArch out of the binary/SBOM unless this decision changes. |
| [`libretro-super`](https://github.com/libretro/libretro-super) | Reuse the official iOS/tvOS core fetch/build recipes | Full commit TBD | MIT; upstream `COPYING` is copyright 2020 The RetroArch team | Build-only candidate | Pin a full commit and the exact recipe files, record their hashes and local diff, preserve the MIT copyright/permission notice in the source/tooling distribution and third-party inventory, and enumerate every fetched core separately. The MIT license on the scripts does not license their build outputs. |
| [`libretro.h`](https://github.com/libretro/libretro-common/blob/7b65980289817843ec406bbab37ce2dc01864d7f/include/libretro.h) | Canonical C ABI shared by EmulatorKit and cores | `libretro-common` commit `7b65980289817843ec406bbab37ce2dc01864d7f` is the current candidate; not yet vendored (planned local path: `LibretroCores/API/libretro.h`) | **Permissively licensed**, using upstream's own license description | Shipping candidate | Capture and hash the complete pinned header, retain any file-level copyright/license notice it contains, and include that notice in the final attribution inventory. Do not narrow the classification to a specific SPDX license unless upstream identifies one. |
| [Official SameBoy iOS buildbot artifact](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/) | Device feasibility; possible direct bundled binary | `sameboy_libretro_ios.dylib.zip` from mutable `latest/`; exact dated URL/hash TBD | No independent buildbot license; inherits SameBoy plus every linked/generated input | Blocked | Import an exact immutable copy, hash zip and Mach-O, map it to source/recipe/toolchain/dependency licenses, and verify corresponding notice/source duties. If that mapping is incomplete, use it only for feasibility and ship a reproduced build. |
| [Official SameBoy tvOS buildbot artifact](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/) | Device feasibility; possible direct bundled binary | `sameboy_libretro_tvos.dylib.zip` from mutable `latest/`; exact dated URL/hash TBD | No independent buildbot license; inherits SameBoy plus every linked/generated input | Blocked | Same gate as the iOS artifact, recorded independently because the products and toolchain inputs may differ. |
| [SameBoy](https://github.com/LIJI32/SameBoy) libretro/Core closure | First GB/GBC shipping core | `v1.0.3`, commit `208ba4afabffab9edde416f2dbb8ae459e34adb8` | Top-level license grants the Expat/MIT terms to everything except `iOS/` and `HexFiend/`. The `iOS/` directory adds a written-permission requirement for digital-marketplace distribution. | Shipping candidate | Compile only the audited `libretro/`, `Core/`, allowed `BootROMs/`, and root inputs. CI must reject `iOS/` and `HexFiend/`. Preserve the copyright and Expat text, upstream URL/revision, patch list, and modification notice. Verify every compiler input before changing this row to Approved. |
| SameBoy `BootROMs/` and generated boot arrays | Embedded open boot ROM fallback | Same SameBoy commit; exact source/generated hashes TBD | Covered by SameBoy's top-level Expat grant because `BootROMs/` is not an excluded directory; this conclusion still depends on a file-level asset/source audit | Shipping candidate | Inventory every assembly/tool/input file, confirm no separately licensed or proprietary binary enters the closure, pin the generator, record source and generated hashes, and include attribution. Never bundle Nintendo boot ROM dumps. |
| [RGBDS](https://github.com/gbdev/rgbds) | Optional build-time regeneration of SameBoy boot arrays | Version/full commit TBD | MIT according to upstream repository license metadata | Build-only candidate | Pin the exact version/commit and license hash, preserve its notice if vendored/distributed, and prove ordinary app builds do not fetch a mutable package-manager copy. RGBDS does not enter the app binary unless the closure audit proves otherwise. |
| [`romm-ios-app`](https://github.com/ilyas-hallak/romm-ios-app) | Selective architecture/code donor | Exact copied-file commits TBD | MIT according to upstream `LICENSE`/repository metadata | Shipping candidate | Approve only individually logged files: record every copied file and originating commit, retain its copyright/MIT notice, mark romm5 modifications, and revalidate API/platform behavior. Its emulator submodules are separate dependencies and are not licensed by the parent MIT license. |
| [Provenance](https://github.com/Provenance-Emu/Provenance) | iOS/tvOS implementation reference | No code pin | Repository license is complex/not identified as one SPDX license by upstream metadata; dependency/core graph is mixed | Reference only | Do not copy code, resources, cores, branding, or project files without a separate file-level review and ledger rows for the complete dependency graph. |
| [RomM](https://github.com/rommapp/romm) isotipo | App-library header asset | Tag `5.0.0`, `.github/resources/isotipo.png`; SHA-256 `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f` | AGPL-3.0-only assumption directed by the project maintainer | Shipping candidate | Preserve the asset provenance and visible attribution in `THIRD_PARTY_NOTICES.md`; confirm trademark permission before a public store release. |
| [Libretro documentation and core list](https://docs.libretro.com/guides/core-list/) | Research links and compatibility discovery | Web references only | Documentation license not yet recorded | Reference only | Link and paraphrase only. If documentation text, tables, images, or data are copied into the app/repository beyond a citation, identify the docs source revision/license and add a shipping row first. |

## SameBoy closure decision

The present plan is eligible for review because romm5 uses SameBoy's `libretro/` port, not its native `iOS/` frontend. The following are hard gates:

- No path under `SameBoy/iOS/` or `SameBoy/HexFiend/` may be copied, compiled, linked, or used to generate a shipping asset.
- An official buildbot binary is not assumed to satisfy that condition. Its compiler/source closure must be proven, or romm5 must reproduce the core from the restricted source allowlist.
- SameBoy's full Expat copyright/permission text must appear in the shipped third-party notices.
- The license review must explicitly cover embedded boot-ROM sources/generated arrays, the exact libretro header, all local patches, compiler support libraries, and every Mach-O dependency.
- Optional external/proprietary BIOS files remain excluded from romm5 distribution.

Current conclusion: suitable as a first-core candidate, not yet release-approved.

## New-core admission record

Copy this table into a new subsection for every added core. One core can contain several independently licensed upstream projects, libraries, fonts, firmware files, or generated assets; add rows until the whole compiler/linker/resource closure is represented.

| Field | Required value |
| --- | --- |
| Core ID / systems |  |
| Owner / legal reviewer / review date |  |
| Upstream repository / tag / full commit |  |
| Official iOS artifact URL / zip / Mach-O SHA-256 |  |
| Official tvOS artifact URL / zip / Mach-O SHA-256 |  |
| `libretro-super` recipe commit / files / hashes |  |
| Source closure and file-list hash |  |
| Dependency and generated-asset closure |  |
| License(s), exceptions, and license-file hashes |  |
| Commercial distribution conclusion |  |
| Dynamic/static linking and copyleft conclusion |  |
| Required copyright/notices |  |
| Corresponding-source/source-offer plan |  |
| Local modifications and patch hashes |  |
| Firmware/BIOS/keys/fonts/data policy |  |
| Patent/trademark/name restrictions |  |
| App Store/TestFlight compatibility sign-off |  |
| In-app notice and SBOM evidence |  |
| Final status and approval signature |  |

## Update and release process

1. Update this ledger in the same change that adds or changes third-party source, recipe, binary, asset, or copied documentation.
2. Generate an SPDX/CycloneDX-compatible inventory from the exact release inputs and compare it with this human-reviewed ledger.
3. Fail CI if a compiler/linker/resource input, bundled `.dylib`, license file, source-offer entry, or artifact hash is missing from the approved inventory.
4. Render the in-app acknowledgements and source-availability page from the approved inventory; manually compare them with the signed archive.
5. Reopen review on any version, source-closure, patch, packaging/linking, license-text, or distribution-model change.
6. Before TestFlight and App Store submission, have a qualified reviewer resolve every Blocked/Shipping candidate row and confirm current Apple terms. Preserve the signed release inventory and notices with the release record.

## Primary evidence

- [RetroArch repository and GPL-3.0 license](https://github.com/libretro/RetroArch)
- [`libretro-super` repository and MIT license](https://github.com/libretro/libretro-super)
- [Pinned SameBoy license](https://github.com/LIJI32/SameBoy/blob/208ba4afabffab9edde416f2dbb8ae459e34adb8/LICENSE)
- [Pinned SameBoy libretro Makefile](https://github.com/LIJI32/SameBoy/blob/208ba4afabffab9edde416f2dbb8ae459e34adb8/libretro/Makefile)
- [Official libretro Apple compilation/bundling guide](https://docs.libretro.com/development/retroarch/compilation/ios/)
- [Official iOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/)
- [Official tvOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/)
- [GitHub license metadata caveats](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository)
