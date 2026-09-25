# Core / license quick reference

This is a compact index of what's bundled and under what license. It is **derived
from, and subordinate to**, the actual sources of truth:

- [`platform-support.md`](platform-support.md) — platform-to-core mapping, RomM slugs, verification tier
- [`license.md`](license.md) — the per-core admission ledger (pinned commit, exact license finding, open review items)
- [`legal/README.md`](legal/README.md) — the counsel-ready package; **read this before quoting any conclusion below**

If this table and `license.md`/`platform-support.md` ever disagree, the other two win.

## Bundled cores (25, all source-built from pinned `Vendor/` submodules)

| Core | Platform(s) | License | Tier |
| --- | --- | --- | --- |
| Mupen64Plus-Next | N64 | GPL-2.0 | 1 (preview, bundled but not offered for play) |
| Gambatte | GB / GBC | GPL-2.0-only | 1 |
| mGBA | GBA | MPL-2.0 | 1 |
| melonDS | NDS | GPL-3.0-or-later | 2 |
| Beetle VB | Virtual Boy | GPL-2.0-or-later | 2 |
| FCEUmm | NES | GPL-2.0-only | 1 |
| bsnes | SNES | GPL-3.0-only | 1 |
| BlastEm | Genesis / Mega Drive | GPL-3.0-or-later | 1 |
| Gearsystem | Master System, Game Gear, SG-1000 | GPL-3.0-or-later | 1 / 1 / 2 |
| Stella 2014 | Atari 2600 | GPL-2.0-only | 1 |
| Atari800 | Atari 5200 / 8-bit | GPL-2.0-or-later | 2 |
| ProSystem | Atari 7800 | GPL-2.0-only | 2 |
| Virtual Jaguar | Atari Jaguar | GPL-3.0-only | 2 |
| Handy | Atari Lynx | zlib-style permissive | 2 |
| Beetle PCE Fast | TG16 / PC Engine / SuperGrafx | GPL-2.0-or-later | 1 |
| PCSX-ReARMed | PlayStation (HLE BIOS) | GPL-2.0-or-later | 1 |
| Beetle NGP | Neo Geo Pocket (Color) | GPL-2.0-or-later | 2 |
| Beetle WonderSwan | WonderSwan (Color) | GPL-2.0-or-later | 2 |
| PUAE | Amiga (embedded AROS Kickstart) | GPL-2.0-or-later | 2 |
| VICE x64sc | C64 (embedded KERNAL/BASIC) | GPL-2.0-or-later | 1 |
| DOSBox Pure | MS-DOS | GPL-2.0-or-later | 2 |
| PrBoom | DOOM | GPL-2.0-or-later | 2 |
| Gearcoleco | ColecoVision (needs BIOS in RomM) | GPL-3.0-only | — |
| Beetle Saturn | Sega Saturn (needs BIOS in RomM) | GPL-2.0-or-later | — |
| Beetle PC-FX | PC-FX (needs BIOS in RomM) | GPL-2.0-or-later | — |

Every core also carries nested file-level notices (MIT, BSD-3-Clause, zlib, public
domain, etc. — libchdr, libretro-common, miniz, and similar shared dependencies).
See [`compiled-license-closure.md`](compiled-license-closure.md) for the per-core
breakdown; those obligations don't change the parent copyleft license.

## Deliberately not bundled

Sega 32X/CD (PicoDrive), 3DO (Opera), Arcade (MAME 2003-Plus / FinalBurn Neo), Neo
Geo AES/MVS (FinalBurn Neo) — all removed or excluded for non-commercial license
terms, not technical reasons. Snes9x and Genesis Plus GX were replaced (July 17,
2026) with bsnes/BlastEm/Gearsystem for the same reason — do not reintroduce them.
N64 (full-speed) and PSP are blocked on hardware-rendering, not licensing. Full
detail and RomM slugs in `platform-support.md`.

## The open licensing question this table can't answer

Every GPL/AGPL row above is only a **shipping candidate**, not release-approved.
Two questions are explicitly open in `legal/counsel-brief.md` and unresolved as of
this writing:

1. Whether Apple's mandatory non-transferable EULA terms, FairPlay/DRM, and
   code-signing count as a "further restriction" prohibited by GPLv2 §6 or
   GPLv3/AGPLv3 §§7 and 10 — which would block App Store/TestFlight distribution
   outright regardless of source availability.
2. Whether each core framework is mere aggregation with the AGPLv3 app (in which
   case GPL-2.0-only cores need not be license-compatible with the app) or part of
   one combined work (in which case GPL-2.0-only cannot combine with GPLv3/AGPLv3
   material at all).

Neither has a counsel-reviewed answer yet. Treat "GPL means I can sell it if I
publish source" as necessary but **not sufficient** until those are resolved — see
`legal/counsel-brief.md` §5.1–5.2 for the full analysis.
