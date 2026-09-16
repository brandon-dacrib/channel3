# Platform support matrix

**Updated:** September 16, 2026 (build 43)

This is the one place that answers "does Channel 3 play platform X, and if not,
why not?" It is derived from three sources that must agree:

- **RomM's EmulatorJS catalogue** (`frontend/src/utils/index.ts`, `_EJS_CORES_MAP`
  in the RomM repository) — the source of truth for which libretro core a platform
  uses and for the platform `slug` values RomM sends. Channel 3 does not map a
  platform RomM's own web player cannot run.
- **`bundledCore(forRomMPlatformSlug:)`** in `Channel3/App/LibraryView.swift` — the
  resolver from RomM slug to core. `testCurrentRomMShortPlatformSlugsMapToBundledCores`
  in `Channel3Tests/BundledCoreSmokeTests.swift` pins every slug below.
- **`docs/license.md`** — the licensing ledger that decides which cores may ship.

RomM's slugs are IGDB's: short and mostly unhyphenated (`atari7800`, `jaguar`,
`virtualboy`). Build 27 fixed `atari2600`/`gamegear`/`sms`; build 42 found the same
mismatch had been hiding five more bundled cores behind "No bundled core" (Atari 7800,
Atari 5200, Jaguar, Lynx, Virtual Boy) and re-derived the whole table from RomM's
catalogue. The older hyphenated spellings (`atari-7800`) are kept as aliases so a
library organised by folder name still resolves through `fs_slug`.

## What the library shows

Since build 43 the library shows **only the platforms and games this build can
play**. `playablePlatforms(_:)` and `playableGames(_:)` in `LibraryView.swift`
filter every platform shelf and grid, the home shelves, the featured hero, search
results, and browse results down to `PlatformSupport.supported`, and Surprise Me
draws only from playable platform IDs. A system in any other state below is simply
absent from the Apple TV, not shaded. (Builds 32–42 showed it shaded and
unfocusable with the reason on the card; the maintainer reversed that on
September 16, 2026.)

The unplayable states still exist for the ROM detail screen and the launch guard,
which can be handed a game the filter never saw:

| State | Meaning |
| --- | --- |
| Supported | A bundled, licensed core is mapped; the game launches. **Shown.** |
| Core not in this build | RomM's catalogue names a core, but it is deliberately not bundled (see the unsupported table). Hidden. |
| Needs BIOS files | The core ships but cannot boot without console firmware Channel 3 does not distribute. Hidden. |
| No bundled core | Nothing is mapped for this slug: RomM's catalogue has no core (ScummVM), or the only core would need firmware (see "Unmapped on purpose"). Hidden. |

## Supported platforms

Verification tier is from [`current-status.md`](current-status.md#core-verification-tiers):
Tier 1 means a real game from the paired server rendered frames on the Apple TV 4K;
Tier 2 means the core loads and initialises on device but no real game has been run.

| Platform | RomM slug(s) | Core | License | Verified |
| --- | --- | --- | --- | --- |
| Game Boy / Game Boy Color | `gb`, `gbc`, `game-boy-pocket`, `game-boy-light` | Gambatte | GPL-2.0-only | Tier 1 |
| Game Boy Advance | `gba`, `game-boy-adavance-sp` (RomM's spelling), `game-boy-micro` | mGBA | MPL-2.0 | Tier 1 |
| Nintendo DS | `nds`, `nintendo-ds-lite` | melonDS (bundled FreeBIOS) | GPL-3.0-or-later | Tier 2 |
| Virtual Boy | `virtualboy` | Beetle VB | GPL-2.0-or-later | Tier 2 |
| NES / Famicom | `nes`, `famicom`, `game-televisison` (RomM's spelling), `new-style-nes` | FCEUmm | GPL-2.0-only | Tier 1 |
| SNES / Super Famicom | `snes`, `sfam`, `super-nintendo-original-european-version`, `super-famicom-shvc-001`, `super-famicom-jr-model-shvc-101`, `new-style-super-nes-model-sns-101` | bsnes | GPL-3.0-only | Tier 1 |
| Genesis / Mega Drive | `genesis`, `sega-mega-drive-2-slash-genesis`, `sega-mega-jet`, `mega-pc`, `tera-drive`, `sega-nomad` | BlastEm | GPL-3.0-or-later | Tier 1 |
| Master System | `sms`, `sega-mark-iii`, `sega-master-system-ii`, `master-system-super-compact`, `master-system-girl` | Gearsystem | GPL-3.0-or-later | Tier 1 |
| Game Gear | `gamegear`, `sega-game-box-9` | Gearsystem | GPL-3.0-or-later | Tier 1 |
| SG-1000 | `sg1000` | Gearsystem | GPL-3.0-or-later | Tier 2 |
| Atari 2600 | `atari2600`, `atari-2600-plus` | Stella 2014 | GPL-2.0-only | Tier 1 |
| Atari 5200 / Atari 8-bit | `atari5200`, `atari800`, `atari8bit` | Atari800 | GPL-2.0-or-later | Tier 2 |
| Atari 7800 | `atari7800` | ProSystem | GPL-2.0-only | Tier 2 |
| Atari Jaguar | `jaguar` | Virtual Jaguar | GPL-3.0-only | Tier 2 |
| Atari Lynx | `lynx`, `atari-lynx-mkii` | Handy | zlib-style permissive | Tier 2 |
| TurboGrafx-16 / PC Engine / SuperGrafx | `tg16`, `turbografx16--1`, `supergrafx` | Beetle PCE Fast | GPL-2.0-or-later | Tier 1 |
| PlayStation | `psx` | PCSX-ReARMed (HLE BIOS) | GPL-2.0-or-later | Tier 1 (build 33) |
| Neo Geo Pocket / Color | `neo-geo-pocket`, `neo-geo-pocket-color` | Beetle NGP | GPL-2.0-or-later | Tier 2 |
| WonderSwan / Color | `wonderswan`, `wonderswan-color`, `swancrystal` | Beetle WonderSwan | GPL-2.0-or-later | Tier 2 |
| Commodore Amiga | `amiga` | PUAE (embedded AROS Kickstart) | GPL-2.0-or-later | Tier 2 |
| Commodore 64 | `c64`, `commodore-64c` | VICE x64sc (embedded KERNAL/BASIC) | GPL-2.0-or-later | Tier 1 (build 33) |
| MS-DOS | `dos` | DOSBox Pure | GPL-2.0-or-later | Tier 2 |
| DOOM | `doom` | PrBoom | GPL-2.0-or-later | Tier 2 |

Cores with a built-in replacement for console firmware (melonDS, PCSX-ReARMed, PUAE,
VICE) stay playable with reduced compatibility rather than being blocked.

## Bundled but blocked: needs BIOS files

The core ships, loads, and initialises, but cannot boot a game without firmware
Channel 3 neither distributes nor lets the user supply. `PlatformSupport.requiresBIOS`
refuses the launch so the platform does not look playable and then render black.

| Platform | RomM slug(s) | Core | Firmware it needs |
| --- | --- | --- | --- |
| ColecoVision | `colecovision` | Gearcoleco (GPL-3.0-only) | `colecovision.rom` or `coleco.rom` |
| Sega Saturn | `saturn` | Beetle Saturn (GPL-2.0-or-later) | `sega_101.bin` or `mpr-17933.bin` |
| PC-FX | `pc-fx` | Beetle PC-FX (GPL-2.0-or-later) | `pcfx.rom` |

## Not supported: core deliberately not bundled

RomM's catalogue names a core, so the library shows "Core not in this build" and the
explanation names it. Each row is a decision, not an oversight.

| Platform | RomM slug(s) | EmulatorJS core | Why it is not bundled |
| --- | --- | --- | --- |
| Sega 32X | `sega32` | PicoDrive | **Licensing.** Custom MAME-style non-commercial license. Built and qualified, then removed July 16, 2026. No differently licensed 32X core exists. [`license.md`](license.md) |
| Sega CD / Mega CD | `segacd` | PicoDrive (also Genesis Plus GX) | **Licensing.** Same PicoDrive terms; Genesis Plus GX is also non-commercial. [`license.md`](license.md) |
| 3DO | `3do` | Opera | **Licensing.** Modified LGPL with FreeDO non-commercial notes taking precedence. Removed July 16, 2026. |
| Arcade | `arcade` | MAME 2003-Plus (also FinalBurn Neo, FBAlpha) | **Licensing.** MAME 0.78 non-commercial license, "selling not allowed". Removed July 16, 2026. FinalBurn Neo's license also forbids commercial use. |
| Neo Geo AES / MVS | `neogeoaes`, `neogeomvs` | FinalBurn Neo | **Licensing.** FinalBurn Neo's license forbids commercial use; never evaluated for bundling. |
| Nintendo 64 | `n64`, `ique-player` | Mupen64Plus-Next / ParaLLEl N64 | **Technical.** Needs OpenGL/Vulkan hardware rendering; the CGImage-based software frontend cannot host it. |
| PlayStation Portable | `psp` | PPSSPP | **Technical.** Same hardware-rendering requirement as N64. |

Snes9x and Genesis Plus GX were RomM's default SNES and Sega 8/16-bit cores; both
carry non-commercial licenses and were replaced by bsnes, BlastEm, and Gearsystem on
July 17, 2026. Do not reintroduce them.

## Not supported: unmapped on purpose

These slugs resolve to nothing, so the card reads "No bundled core".

| Platform | RomM slug(s) | Why it is unmapped |
| --- | --- | --- |
| ScummVM | `scummvm` | **Not in RomM's EmulatorJS catalogue.** RomM has no web-player core for it, so per the layering rules it is out of scope. The libretro ScummVM core has never been evaluated for licensing or the tvOS build, and ScummVM titles are directories of data files rather than a single ROM, which the launch path does not model. |
| Famicom Disk System | `fds` | **Firmware.** FCEUmm would run it but needs `disksys.rom`. The BIOS gate is per core, and FCEUmm must stay playable for NES, so the platform is left unmapped instead. |
| TurboGrafx-CD | `turbografx-cd` | **Firmware.** Beetle PCE Fast needs `syscard3.pce`; same per-core gate reasoning as FDS. |
| Amiga CD32 | `amiga-cd32` | **Firmware.** Needs the CD32 extended ROM, which PUAE's embedded AROS does not cover. |
| Nintendo DSi | `nintendo-dsi`, `nintendo-dsi-xl` | **Firmware.** melonDS's FreeBIOS has no DSi mode; DSi titles need the real DSi firmware and NAND. |
| Amstrad CPC, Commodore Plus/4, PET, 128, VIC-20, ZX Spectrum, Philips CD-i, Nintendo 3DS, Intellivision | `acpc`, `c-plus-4`, `cpet`, `c128`, `commmodore-128`, `vic-20`, `zxs`, `philips-cd-i`, `3ds`, `intellivision` | **Never evaluated.** RomM maps these to cores (cap32, the VICE variants, fuse, same_cdi, azahar, freeintv) that Channel 3 has not licensed, built, or qualified. Each would need a `license.md` row, a pinned submodule, a build-table entry, and on-device qualification. |
| Anything else | — | Not in RomM's catalogue. |

## Maintaining this table

- Adding a platform: add the slug case in `bundledCore(forRomMPlatformSlug:)`, the
  row in `testCurrentRomMShortPlatformSlugsMapToBundledCores`, and the row here.
- Adding a core: follow [`core-build-learnings.md`](core-build-learnings.md) and
  record it in [`license.md`](license.md) in the same change.
- When RomM renames or adds a slug, the test fails first; update all three sources.
- Re-check RomM's `_EJS_CORES_MAP` on each RomM major release; the last diff was
  against `master` on September 16, 2026.
