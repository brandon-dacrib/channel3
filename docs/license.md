# Third-party licensing ledger

**Status:** living compliance record; current 25-core bundle (24 playable plus Mupen64Plus-Next, bundled for qualification only) is **STOP SHIP** for
commercial App Store and external TestFlight distribution\
**Last reviewed:** September 17, 2026 (Mupen64Plus-Next rows); July 31, 2026 (status)

> **Current legal package:** [`legal/`](legal/README.md). This ledger remains the file to
> update whenever a third-party dependency changes. The current gap list, the App Store
> submission material, and the record that external distribution is **already occurring**
> against the STOP-SHIP status live in
> [`legal/compliance-gap-register.md`](legal/compliance-gap-register.md) and
> [`legal/counsel-brief.md`](legal/counsel-brief.md). Known ledger gap: FCEUmm has no
> `LibretroCores/*-core.json` manifest (gap G10).

The commercial determination, exact pinned-license matrix, Apple terms analysis,
source/notice gaps, release checklist, and draft App Store copy are in
[`app-store-license-review.md`](app-store-license-review.md). Its stop-ship decision
takes precedence over older "shipping candidate" labels in this ledger. Observed
nested compiler inputs, file-level terms, and confirmed exclusions are recorded in
[`compiled-license-closure.md`](compiled-license-closure.md); that evidence is not a
substitute for the final signed-archive SBOM.

This ledger tracks third-party code, build tooling, binary artifacts, generated assets, firmware, and reference projects considered by channel3. It is an engineering compliance checklist, not legal advice. A repository label or successful App Store appearance is not a license review.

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
| Channel 3 | Application and shared packages | This repository | AGPL-3.0-only; full text in root `LICENSE` | Shipping candidate | Project license selected by maintainer. This does not supersede each third-party core's separate terms; retain the source-offer and release-review gates below. |
| [RetroArch](https://github.com/libretro/RetroArch) | Apple/libretro implementation reference only | No code pin; documentation/repository references only | GPL-3.0 according to upstream `COPYING` and repository metadata | Reference only | Do not copy or link the frontend. Any proposed source reuse requires a new GPL compatibility and App Store distribution review first. Keep RetroArch out of the binary/SBOM unless this decision changes. |
| [`libretro-super`](https://github.com/libretro/libretro-super) | Reuse the official iOS/tvOS core fetch/build recipes | Full commit TBD | MIT; upstream `COPYING` is copyright 2020 The RetroArch team | Build-only candidate | Pin a full commit and the exact recipe files, record their hashes and local diff, preserve the MIT copyright/permission notice in the source/tooling distribution and third-party inventory, and enumerate every fetched core separately. The MIT license on the scripts does not license their build outputs. |
| [`libretro.h`](https://github.com/libretro/libretro-common/blob/7b65980289817843ec406bbab37ce2dc01864d7f/include/libretro.h) | Canonical C ABI shared by EmulatorKit and cores | `libretro-common` commit `7b65980289817843ec406bbab37ce2dc01864d7f` is the current candidate; not yet vendored (planned local path: `LibretroCores/API/libretro.h`) | **Permissively licensed**, using upstream's own license description | Shipping candidate | Capture and hash the complete pinned header, retain any file-level copyright/license notice it contains, and include that notice in the final attribution inventory. Do not narrow the classification to a specific SPDX license unless upstream identifies one. |
| [Gambatte](https://github.com/libretro/gambatte-libretro) libretro source closure | First GB/GBC shipping core | commit `dfc165599f3f1068c40a0b7ad6fe5f161283d483` | GPL-2.0-only according to the pinned `COPYING` file | Shipping candidate | Complete the source-closure inventory, record the `COPYING` hash and source-offer URL, and obtain a written review of GPL aggregation/linking obligations before release. |
| [`romm-ios-app`](https://github.com/ilyas-hallak/romm-ios-app) | Selective architecture/code donor | Exact copied-file commits TBD | MIT according to upstream `LICENSE`/repository metadata | Shipping candidate | Approve only individually logged files: record every copied file and originating commit, retain its copyright/MIT notice, mark Channel 3 modifications, and revalidate API/platform behavior. Its emulator submodules are separate dependencies and are not licensed by the parent MIT license. |
| [Provenance](https://github.com/Provenance-Emu/Provenance) | iOS/tvOS implementation reference | No code pin | Repository license is complex/not identified as one SPDX license by upstream metadata; dependency/core graph is mixed | Reference only | Do not copy code, resources, cores, branding, or project files without a separate file-level review and ledger rows for the complete dependency graph. |
| [RomM](https://github.com/rommapp/romm) isotipo | ~~App-library header asset~~ | Tag `5.0.0`, `.github/resources/isotipo.png`; SHA-256 `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f` | AGPL-3.0-only assumption directed by the project maintainer | **Removed September 14, 2026** | **No longer present in the product.** Replaced by original Channel 3 brand art generated by [`../Scripts/make-brand-art.swift`](../Scripts/make-brand-art.swift). The asset, its imageset, and the layered app-icon and top-shelf images derived from it were all deleted; nothing in the repository or the built app carries RomM's mark. Retained here as the historical evaluation record. |
| [Libretro documentation and core list](https://docs.libretro.com/guides/core-list/) | Research links and compatibility discovery | Web references only | Documentation license not yet recorded | Reference only | Link and paraphrase only. If documentation text, tables, images, or data are copied into the app/repository beyond a citation, identify the docs source revision/license and add a shipping row first. |
| [Aptabase Swift SDK](https://github.com/aptabase/aptabase-swift) | Anonymous usage analytics in the tvOS app (application layer only) | Tag `0.3.11`, commit `cfd67fac2a228d448d9d2ac92ffc71589cc3ef00`, pinned in `Package.resolved` | MIT according to upstream `LICENSE` | Shipping candidate | Retain the MIT copyright/permission notice in `THIRD_PARTY_NOTICES.md` (done) and the in-app/SBOM attribution set. Not linked into EmulatorKit or any core. Confirm the pinned notice hash in the release attribution inventory before an external/App Store release. |

## EmulatorJS default-core expansion (July 16, 2026)

Twenty-three additional cores were added as pinned `Vendor/` submodules to cover every platform in RomM's EmulatorJS catalogue that the software-rendered EmulatorKit frontend can host. Exact commits and artifact names are in the `LibretroCores/*-core.json` manifests; per-core notices are in `LibretroCores/NOTICE.md`. Every row below is a **shipping candidate at most**: no core is release-approved until its full admission record (below) is completed. None of these cores' optional BIOS/firmware files are distributed.

**Update, later on July 16, 2026:** the maintainer decided to drop 3DO (Opera), Arcade (MAME 2003-Plus), and Sega CD/32X (PicoDrive) support rather than carry their unresolved non-commercial terms. Those three cores were removed from the bundle, the build table, and the `Vendor/` submodules; their rows below are retained as the evaluation record with status downgraded to Reference only.

**Commercial replacement implementation, July 17, 2026:** Snes9x and Genesis Plus
GX were removed; bsnes (SNES), BlastEm (Genesis), and Gearsystem (SMS/GG) are their
pinned replacements. The replacements allow charging under GPLv3, but remain
unapproved for App Store distribution pending the Apple/GPL and complete-closure
review in [`app-store-license-review.md`](app-store-license-review.md).

| Project / artifact | Planned use | Candidate revision | License finding | Status | Required action before release |
| --- | --- | --- | --- | --- | --- |
| [mGBA](https://github.com/libretro/mgba) | GBA core | Manifest commit | MPL-2.0 per `LICENSE` | Shipping candidate | Complete admission record; MPL file-level notice inventory. |
| [PUAE](https://github.com/libretro/libretro-uae), [Stella 2014](https://github.com/libretro/stella2014-libretro), [Atari800](https://github.com/libretro/libretro-atari800), [ProSystem](https://github.com/libretro/prosystem-libretro), [VICE](https://github.com/libretro/vice-libretro), [PrBoom](https://github.com/libretro/libretro-prboom), [DOSBox Pure](https://github.com/schellingb/dosbox-pure), [PCSX-ReARMed](https://github.com/libretro/pcsx_rearmed), Beetle NGP/PC-FX/PCE-Fast/Saturn/VB/WonderSwan | Platform cores | Manifest commits | GPL-2.0 per each pinned `COPYING`/`LICENSE` | Shipping candidate | Same GPL aggregation/linking review and source-offer duties as the Gambatte closure decision. |
| [Virtual Jaguar](https://github.com/libretro/virtualjaguar-libretro), [Gearcoleco](https://github.com/drhelius/Gearcoleco), [melonDS](https://github.com/libretro/melonDS) | Platform cores | Manifest commits | GPL-3.0 per each pinned `LICENSE` | Shipping candidate | GPL-3.0 review including App Store anti-tivoization/terms analysis before store release. |
| [Handy](https://github.com/libretro/libretro-handy) | Atari Lynx core | Manifest commit | zlib-style permissive per source headers | Shipping candidate | Retain header notices in attribution inventory. |
| [bsnes](https://github.com/libretro/bsnes) | SNES core | `591b7e13b6914beffaa01084e4c0b7a5d9cc0673` | GPL-3.0-only; SameBoy subtree MIT | Shipping candidate | Resolve GPLv3/App Store and combined-work gates; reconcile libco/nall file-level notices. |
| [BlastEm](https://github.com/highscore-emu/blastem-highscore) | Genesis/Mega Drive core | `bcd8eed619e7eb3443ad52255753c9a0b0d4dba2` | GPL-3.0-or-later; bundled zlib notice | Shipping candidate | Resolve GPLv3/App Store and combined-work gates; ship exact fork, shim, generated inputs, and build recipe. |
| [Gearsystem](https://github.com/drhelius/Gearsystem) | Master System/Game Gear/SG-1000 core | `8f78e5045abc809ee8ff94034ffe8505a66655a3` | GPL-3.0-or-later; miniz MIT | Shipping candidate | Resolve GPLv3/App Store and combined-work gates; explicitly reproduce miniz's source-header MIT notice. |
| [Opera](https://github.com/libretro/opera-libretro) | Was: 3DO core | Evaluated at commit `1edda8a2a6c6b9ae259d5c7cd7d54dcba9ee7e32` | Modified LGPL with FreeDO non-commercial notes taking precedence ([pinned source header](https://github.com/libretro/opera-libretro/blob/1edda8a2a6c6b9ae259d5c7cd7d54dcba9ee7e32/libopera/opera_arm.c)) | Reference only — **removed from build July 16, 2026** | Re-adding requires owner approval for the FreeDO terms or a differently licensed 3DO core (none known). |
| [MAME 2003-Plus](https://github.com/libretro/mame2003-plus-libretro) | Was: Arcade core | Evaluated at commit `2cca4441706b952c2eaf8264713b53fd5452e0bd` | MAME 0.78 non-commercial license ([pinned LICENSE.md](https://github.com/libretro/mame2003-plus-libretro/blob/2cca4441706b952c2eaf8264713b53fd5452e0bd/LICENSE.md)); selling not allowed | Reference only — **removed from build July 16, 2026** | Candidate replacement: current MAME libretro core (GPL-2.0+ since 2016), pending size/performance/ROM-set review. |
| [PicoDrive](https://github.com/libretro/picodrive) | Was: Sega 32X/CD core | Evaluated at commit `f0d4a0118a9733a1f10bce5a4ac772c474f9300d` | Custom MAME-style non-commercial license ([pinned COPYING](https://github.com/libretro/picodrive/blob/f0d4a0118a9733a1f10bce5a4ac772c474f9300d/COPYING)) | Reference only — **removed from build July 16, 2026** | No differently licensed 32X/Sega CD libretro core is known; re-adding requires permission. |
| [Genesis Plus GX](https://github.com/libretro/Genesis-Plus-GX) | Was: Genesis/SMS/GG core | Evaluated manifest commit | Custom non-commercial license per [pinned LICENSE.txt](https://github.com/libretro/Genesis-Plus-GX/blob/fa4dca561e08d5be9077419f7b255e1da213ed21/LICENSE.txt) | Reference only — **removed July 17, 2026** | Do not reintroduce without commercial permission. |

For paid or otherwise commercial distribution (see `pricing-and-marketing.md`), the
Snes9x and Genesis Plus GX removal is complete in source. Their GPLv3 replacements
allow charging but do not themselves resolve
the separate App Store distribution conflict.

## Nintendo 64 core admission (September 17, 2026)

Mupen64Plus-Next was added as the twenty-fifth pinned `Vendor/` submodule to start
[`n64-support-plan.md`](n64-support-plan.md) Phase 0. It is **bundled but not
offered for play**: `BundledLibretroCore.requiresHardwareRenderer` keeps the library
reporting "Core not in this build" for `n64` / `ique-player` until the host can drive
its OpenGL ES renderer. The build compiles out the ParaLLEl RDP (Vulkan) and ParaLLEl
RSP (GNU lightning JIT) plugins (`HAVE_PARALLEL_RDP=0 HAVE_PARALLEL_RSP=0`; `LLE=1` keeps the CC0 CXD4 RSP that Angrylion needs),
which removes the only LGPL component and the Vulkan surface from the closure;
`nm` on the built dylib confirms no `parallel_rdp`, `jit_`, or `vk*` symbols.

| Project / artifact | Planned use | Candidate revision | License finding | Status | Required action before release |
| --- | --- | --- | --- | --- | --- |
| [Mupen64Plus-Next](https://github.com/libretro/mupen64plus-libretro-nx) | Nintendo 64 core | `6752836de8b224febfd5708444755b77712ac939` (September 12, 2026) | Top-level `LICENSE` GPL-2.0 (SHA-256 `8177f97513213526…`); `mupen64plus-core/LICENSES` and `mupen64plus-rsp-hle/LICENSES` state GPL-2.0 (`9965cd2096de0bf9…`, `d159cdbd6f440146…`); `mupen64plus-rsp-cxd4` CC0-1.0 (`a2010f343487d3f7…`, compiled in with `LLE=1` from build 50: Angrylion requires an LLE RSP); `xxHash` BSD-2-Clause per file headers; `libretro-common` MIT per file headers; bundled zlib 1.2.8 (zlib) and libpng 1.6.34 (libpng) under `custom/dependencies` | Shipping candidate, **two open findings below** | Complete the admission record; resolve the Angrylion and gles2n64 findings; GPL-2.0/App Store review shared with the other GPL cores. |
| GLideN64 (subtree of the above) | OpenGL ES RDP plugin (compiled in; unusable until Phase 1 of the plan) | Same commit | `GLideN64/LICENSE` says GPL-2.0 (`7cbdf16d66376d39…`). Sub-licenses under `GLideN64/licenses`: `gles2n64/LICENSE` is the **GPL-3.0** text; `GlideHQ/gpl-2.0.txt` GPL-2.0; `Glow/LICENSE` copyright Nathaniel Meyer (permissive, verify wording); `GLSL-FXAA/LICENSE.md` MIT; `readerwriterqueue/LICENSE.md` zlib | **Open finding** | GLideN64 declares GPLv2 while carrying gles2n64 under GPLv3 text; confirm whether GLideN64 is GPL-2.0-or-later (which would make the combination GPL-3.0) and record the answer. This is the same GPLv3/App Store question already open for bsnes, BlastEm, Gearsystem, Virtual Jaguar, Gearcoleco, and melonDS. |
| Angrylion RDP Plus (subtree `mupen64plus-video-angrylion`) | Software RDP; the only renderer the current host can present | Same commit | **No license text anywhere in the vendored directory** (no file-level headers either). Upstream [angrylion-rdp-plus](https://github.com/ata4/angrylion-rdp-plus) is MIT, but that notice is not reproduced in this tree | **Open finding** | Before any build that ships this core to testers: either reproduce upstream's MIT notice and copyright line in `LibretroCores/NOTICE.md` with the upstream commit it was taken from, or build with `HAVE_THR_AL=0` (which removes the software renderer and with it the Phase 0 proof path). |

### Admission record: Mupen64Plus-Next

| Field | Value |
| --- | --- |
| Core ID / systems | `mupen64plus_next` / Nintendo 64 (`n64`, `ique-player`) |
| Owner / legal reviewer / review date | Maintainer / counsel review pending / September 17, 2026 |
| Upstream repository / tag / full commit | `https://github.com/libretro/mupen64plus-libretro-nx.git` / no tag / `6752836de8b224febfd5708444755b77712ac939` |
| Official iOS artifact URL / zip / Mach-O SHA-256 | Not used; source-built |
| Official tvOS artifact URL / zip / Mach-O SHA-256 | Not used; source-built. Local device slice SHA-256 recorded by `Scripts/build-libretro-cores.sh` at build time |
| `libretro-super` recipe commit / files / hashes | Not used; upstream `Makefile` `tvos-arm64` target with the overrides in the build table |
| Source closure and file-list hash | Pending: generate from the pinned submodule at release time |
| Dependency and generated-asset closure | mupen64plus-core, rsp-hle, GLideN64 (+ gles2n64, GlideHQ, Glow, GLSL-FXAA, readerwriterqueue), angrylion, xxHash, libretro-common, bundled zlib 1.2.8 and libpng 1.6.34, `custom/ios/compat.c`. Compiled out: rsp-paraLLEl (+ GNU lightning), video-paraLLEl (+ parallel-rdp). rsp-cxd4 (CC0) is compiled in from build 50 |
| License(s), exceptions, and license-file hashes | See table above; hashes are SHA-256 prefixes of the files at the pinned commit |
| Commercial distribution conclusion | No non-commercial clause in any component; same GPL/App Store gate as the other GPL cores |
| Dynamic/static linking and copyleft conclusion | Built as a dynamic framework loaded by the AGPL-3.0 host, as every other core |
| Required copyright/notices | Every `LICENSE`/`LICENSES`/`COPYING` file above is embedded by `Scripts/embed-license-notices.sh`; Angrylion's is missing (open finding) |
| Corresponding-source/source-offer plan | Same as the other cores: pinned submodule in the public repository |
| Local modifications and patch hashes | None. Build-time flags only: `-Dfdopen=fdopen -D__cmath__=1`, make variables above |
| Firmware/BIOS/keys/fonts/data policy | None required; the core uses HLE for the PIF/RSP. No 64DD IPL is shipped |
| Patent/trademark/name restrictions | "Nintendo 64" is a Nintendo trademark and is used only as a platform name, as elsewhere in the app |
| App Store/TestFlight compatibility sign-off | Pending. Note the core links `OpenGLES.framework` (deprecated since tvOS 12, still shipping in tvOS 26.5) |
| In-app notice and SBOM evidence | `LibretroCores/mupen64plus-next-core.json`, `LibretroCores/NOTICE.md`, `THIRD_PARTY_NOTICES.md` |
| Final status and approval signature | Not approved. Bundled for qualification only; hidden from the library |

## Aptabase analytics SDK (July 21, 2026)

The tvOS app gained anonymous, privacy-first usage analytics via the Aptabase
Swift SDK, added as a Swift Package pinned to tag `0.3.11`
(commit `cfd67fac2a228d448d9d2ac92ffc71589cc3ef00`, recorded in
`Channel3.xcodeproj/.../swiftpm/Package.resolved`). Upstream license is MIT; the
notice is retained in `THIRD_PARTY_NOTICES.md`. The SDK is linked only into the
`Channel 3` application target — never EmulatorKit or a bundled core — so it does
not enter the GPL/AGPL core closure. What the app sends and never sends is
documented in [`analytics.md`](analytics.md) and enforced by
`Channel3Tests/AnalyticsPrivacyTests.swift`. Before any external/App Store
release, capture the pinned `LICENSE` hash in the final attribution inventory.

## Gambatte closure decision

The present plan uses Gambatte's libretro source directly from its pinned
repository revision. The GPL-2.0-only source and module remain a shipping
candidate—not release-approved—until the source closure, linkage/aggregation
conclusion, source-offer, notice hash, and Apple-device qualification are
reviewed. Optional external BIOS files remain excluded from Channel 3 distribution.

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
- [Pinned Gambatte source](https://github.com/libretro/gambatte-libretro/tree/dfc165599f3f1068c40a0b7ad6fe5f161283d483)
- [Pinned Gambatte license](https://github.com/libretro/gambatte-libretro/blob/dfc165599f3f1068c40a0b7ad6fe5f161283d483/COPYING)
- [Official libretro Apple compilation/bundling guide](https://docs.libretro.com/development/retroarch/compilation/ios/)
- [Official iOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/ios-arm64/latest/)
- [Official tvOS arm64 buildbot inventory](https://buildbot.libretro.com/nightly/apple/tvos-arm64/latest/)
- [GitHub license metadata caveats](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository)
