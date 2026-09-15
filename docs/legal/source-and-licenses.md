# Source code and open-source notices — Channel 3

> September 12 update: build 35 adds an offline legal viewer, the FCEUmm manifest,
> Aptabase/miniz notices, and relative checksums. Publication remains open. The
> source archive's missing SDK/reconstruction steps are tracked in
> [`../distribution-readiness.md`](../distribution-readiness.md). The historical
> claims of a missing viewer and FCEUmm manifest below are superseded.

**Status:** draft page text plus the unresolved delivery decision.<br>
**Intended location:** `https://channel3.games/source` (or the repository's release pages,
depending on the route chosen in §2)<br>
**Current state: no public Corresponding Source exists for any shipped build.** The
repository is private and builds 27, 28, 29, and 33 have already been distributed to
external TestFlight testers. This is gap G1 in
[`compliance-gap-register.md`](compliance-gap-register.md).

---

## 1. What has to be delivered

For each **conveyed binary** — which includes every TestFlight build that reached a
tester outside the developer's own account team:

| Obligation | Source | Applies to |
| --- | --- | --- |
| Complete Corresponding Source for that exact binary | GPLv2 §3, GPLv3 §6, AGPLv3 §6 | The app (AGPL) and all 22 GPL-family cores |
| Scripts used to control compilation and installation | GPLv3 §1 "Corresponding Source" | All GPLv3-family components |
| Complete license texts | All GPL/MPL/permissive components | Everything |
| Prominent notices of modification, with dates | GPLv2 §2(a), GPLv3 §5(a) | Anything modified — notably the BlastEm tvOS shim |
| Copyright notices preserved | All | Everything, including source-header-only notices |
| MPL source availability and a notice of how to obtain it | MPL-2.0 §3.2 | mGBA |
| Installation Information | GPLv3 §6 | The six GPLv3-family cores, if Apple TV is a "User Product" — **unresolved**, see [`counsel-brief.md`](counsel-brief.md) §5.3 |

The repository already has the tooling: `Scripts/create-source-release.sh` packages every
tracked root and submodule file for a given tag and emits exact pins and a hash
manifest. What is missing is a **place to publish it** and the decision about which route
satisfies the obligation.

## 2. The three routes — decision left to counsel

| Route | How it works | Trade-off |
| --- | --- | --- |
| **A. Public repository + immutable per-build tags** | Make `github.com/brandon-dacrib/channel3` public; tag each shipped build (`tvos-1.0-build.NN`); attach the generated archive to a GitHub Release | Easiest to verify and to link from app metadata; exposes full development history; submodules must be initialized recursively by the recipient, so the archive matters more than the repo |
| **B. Per-build archives only** | Repository stays private; publish only the generated source archive per build at a stable no-login URL | Keeps history private; each release is a manual publication step; the URL must outlive the build |
| **C. Written offer** | Ship a written offer, valid three years, to supply the Corresponding Source on request | Least publication effort, heaviest recordkeeping; a narrower fit under GPLv3/AGPLv3 than under GPLv2 §3(b), and it must accompany the binary — which today it does not |

Whichever route is chosen, three properties are non-negotiable:

1. **Immutable.** A link to moving `main` is not the source for a specific binary.
2. **No login.** Verify from a logged-out browser, from outside the developer's network.
3. **Durable.** It must remain available for as long as the obligation runs.

## 3. Draft page text

Publish once the route is chosen and the URLs exist.

---

### Channel 3 — source code and open-source licenses

Channel 3 is free software. The application is licensed under the **GNU Affero General
Public License, version 3 (AGPL-3.0-only)**. It also includes emulator cores and
libraries from other open-source projects, each under its own license.

#### Source code for each released build

Every build distributed through TestFlight or the App Store has an exact, unmodified
source archive listed here. Each archive contains the complete application source, all
pinned emulator core sources, every local patch, the build scripts used to produce the
binary, and a hash manifest.

| Build | Version | Released | Source archive | Manifest |
| --- | --- | --- | --- | --- |
| 33 | 1.0 (33) | July 2026 | [TAG / ARCHIVE URL] | [HASH MANIFEST URL] |
| 29 | 1.0 (29) | July 2026 | [TAG / ARCHIVE URL] | [HASH MANIFEST URL] |
| 28 | 1.0 (28) | July 2026 | [TAG / ARCHIVE URL] | [HASH MANIFEST URL] |
| 27 | 1.0 (27) | July 2026 | [TAG / ARCHIVE URL] | [HASH MANIFEST URL] |

To rebuild a release: download the archive for that build, install Xcode 16.4 with the
tvOS 18 SDK, run the core build scripts in `Scripts/`, and build the `Channel 3` scheme.
Full instructions are in the archive's `README.md`.

#### Written offer

**[INCLUDE ONLY IF ROUTE C OR AS A BELT-AND-BRACES ADDITION:]** For any binary you
received from us, we will provide the complete corresponding machine-readable source
code on request, for a period of three years from the date we distributed that binary,
for no more than our cost of physically performing source distribution. Write to
**support@channel3.games** with the version and build number shown in the app's
settings.

#### Bundled emulator cores

Each core is built from an exact upstream commit recorded in the archive's
`LibretroCores/` manifests.

| Core | Systems | License |
| --- | --- | --- |
| Gambatte | Game Boy, Game Boy Color | GPL-2.0-only |
| FCEUmm | NES / Famicom | GPL-2.0-only |
| bsnes | SNES / Super Famicom | GPL-3.0-only |
| BlastEm | Sega Genesis / Mega Drive | GPL-3.0-or-later |
| Gearsystem | Master System, Game Gear, SG-1000 | GPL-3.0-or-later |
| Gearcoleco | ColecoVision | GPL-3.0-only |
| mGBA | Game Boy Advance | MPL-2.0 |
| melonDS | Nintendo DS | GPL-3.0-or-later |
| PCSX-ReARMed | PlayStation | GPL-2.0-or-later |
| Beetle/Mednafen Saturn | Sega Saturn | GPL-2.0-or-later |
| Beetle/Mednafen PCE Fast | TurboGrafx-16 / PC Engine | GPL-2.0-or-later |
| Beetle/Mednafen PC-FX | PC-FX | GPL-2.0-or-later |
| Beetle/Mednafen NGP | Neo Geo Pocket / Color | GPL-2.0-or-later |
| Beetle/Mednafen VB | Virtual Boy | GPL-2.0-or-later |
| Beetle/Mednafen WonderSwan | WonderSwan / Color | GPL-2.0-or-later |
| Stella 2014 | Atari 2600 | GPL-2.0-only |
| ProSystem | Atari 7800 | GPL-2.0-only |
| Atari800 | Atari 800, Atari 5200 | GPL-2.0-or-later |
| Handy | Atari Lynx | zlib-style permissive |
| Virtual Jaguar | Atari Jaguar | GPL-3.0-only |
| PUAE | Commodore Amiga | GPL-2.0-or-later |
| VICE x64sc | Commodore 64 | GPL-2.0-or-later |
| PrBoom | DOOM engine | GPL-2.0-or-later |
| DOSBox Pure | MS-DOS | GPL-2.0-or-later |

Each core also includes components under other licenses — LGPL-2.1-or-later,
BSD-3-Clause, MIT, MIT-0, zlib, ISC, and public-domain terms among them. The complete
per-component inventory, with the exact text of every license, is in the notices
included with each source archive and inside the app.

#### Other components

- **Aptabase Swift SDK** (MIT) — anonymous usage analytics, in the Apple TV app only.
  Not linked into the emulator layer or any core.
- **libretro API header** — the C ABI shared by the emulator host and every core.

#### Modifications we made

- **BlastEm**: a tvOS build shim disabling desktop terminal, UI-debug, and render-thread
  hooks that do not apply on tvOS. The shim is in `Scripts/BlastEmTVOSShims.c` in every
  source archive.
- All other cores are built from unmodified upstream source at the pinned commit; any
  build-configuration differences are visible in the build scripts.

#### Trademarks

**[BRAND-DEPENDENT — see `trademark.md`]** RomM and the RomM logo belong to the RomM
project. The names of emulated systems and games belong to their respective owners. This
is an independent client and is not sponsored or endorsed by the RomM project or by any
console manufacturer.

#### Contact

Source requests and license questions: **support@channel3.games**

---

## 4. What the in-app surface must show

There is currently **no** in-app legal surface. `Scripts/embed-license-notices.sh` copies
licenses into `Legal/` inside the app bundle, but nothing displays them and a tvOS user
cannot open bundle files — so in practice recipients receive no license text at all.

The Settings section in `Channel3/App/LibraryView.swift` already hosts Server and
Controller rows and is where this belongs. Minimum contents:

1. **Licenses / Acknowledgements** — the Channel 3 license, every core with its license, and
   the complete license texts rendered from the bundled `Legal/` tree (including
   source-header-only notices such as Gearsystem's miniz and bsnes's libco).
2. **Source code** — the immutable URL for *this* build, ideally with the build number
   shown so a user can match it, plus the written offer text if that route is chosen.
3. **Privacy policy** — required to be accessible within the app by Guideline 5.1.1(i).
4. **EULA**, if a custom one is adopted.

This is tracked as gap G3 in [`compliance-gap-register.md`](compliance-gap-register.md).
It is a small, well-scoped piece of UI work that closes an Apple requirement and a
copyleft requirement at once.

## 5. Known notice defects to fix before publishing

- **Source-header-only notices are missed** by filename-based discovery: Gearsystem's
  compiled `miniz.c` (MIT — RAD Game Tools, Valve, Rich Geldreich, Tenacious Software)
  and bsnes's libco (ISC). Both must be reproduced explicitly.
- **FCEUmm has no `LibretroCores/*-core.json` manifest** while the other 23 cores do, so
  it is absent from the machine-readable provenance inventory.
- **Dual-licensed components need an elected branch** recorded in the notices: MIT for
  miniz and stb_vorbis, MIT-0 for dr_flac, BSD-3-Clause for zstd.
- The shipped notice set should be **generated from the final build manifest**, then
  compared against [`../compiled-license-closure.md`](../compiled-license-closure.md) —
  not hand-maintained.
