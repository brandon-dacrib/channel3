# Bundled libretro core notices

Every bundled core is built from a pinned `Vendor/` git submodule by
`Scripts/build-gambatte-core.sh`, `Scripts/build-fceumm-core.sh`,
`Scripts/build-blastem-core.sh`, or the table-driven
`Scripts/build-libretro-cores.sh`. Each script asserts the pinned source
revision, the Apple target and architecture, and the libretro entry point.
Per-core provenance (repository, exact commit, license identification, systems,
and shipped artifact names) is recorded in this directory's `*-core.json`
manifests. Compliance review status for every core lives in
[`../docs/license.md`](../docs/license.md); a manifest here is provenance, not
release approval.

## Per-core license notices

- **Gambatte** (GB/GBC) — GPL-2.0-only; notice at `Vendor/Gambatte/COPYING`.
- **bsnes** (SNES) — GPL-3.0-only; notice at `Vendor/Bsnes/LICENSE.txt`.
- **FCEUmm** (NES) — GPL-2.0; notice at `Vendor/FCEUmm/Copying`.
- **mGBA** (GBA) — MPL-2.0; notice at `Vendor/MGBA/LICENSE`.
- **PUAE** (Amiga) — GPL-2.0; notice at `Vendor/PUAE/COPYING`.
- **Stella 2014** (Atari 2600) — GPL-2.0; notice at `Vendor/Stella2014/stella/license.txt`.
- **Atari800** (Atari 800/5200) — GPL-2.0; notice at `Vendor/Atari800/atari800/COPYING`.
- **ProSystem** (Atari 7800) — GPL-2.0; notice at `Vendor/ProSystem/license.txt`.
- **Virtual Jaguar** (Atari Jaguar) — GPL-3.0; notice at `Vendor/VirtualJaguar/LICENSE`.
- **Handy** (Atari Lynx) — zlib-style license in source headers (see
  `Vendor/Handy/lynx/system.h`).
- **VICE x64sc** (Commodore 64) — GPL-2.0; notice at `Vendor/VICE/COPYING`.
- **Gearcoleco** (ColecoVision) — GPL-3.0; notice at `Vendor/Gearcoleco/LICENSE`.
- **PrBoom** (DOOM) — GPL-2.0; notice at `Vendor/PrBoom/COPYING`.
- **DOSBox Pure** (MS-DOS) — GPL-2.0; notice at `Vendor/DOSBoxPure/LICENSE`.
- **Beetle NGP / PC-FX / PCE Fast / Saturn / VB / WonderSwan** (Mednafen
  family) — GPL-2.0; notices at `Vendor/Beetle*/COPYING`.
- **melonDS** (Nintendo DS) — GPL-3.0; notice at `Vendor/MelonDS/LICENSE`.
- **PCSX-ReARMed** (PlayStation) — GPL-2.0; notice at `Vendor/PCSXReARMed/COPYING`.
- **BlastEm** (Genesis/Mega Drive) — GPL-3.0-or-later; notice at
  `Vendor/BlastEm/COPYING`.
- **Gearsystem** (Master System/Game Gear/SG-1000) — GPL-3.0-or-later;
  notice at `Vendor/Gearsystem/LICENSE`.
- **Mupen64Plus-Next** (Nintendo 64; bundled for qualification, not yet
  playable) — GPL-2.0; notices at `Vendor/Mupen64PlusNext/LICENSE`,
  `Vendor/Mupen64PlusNext/mupen64plus-core/LICENSES`,
  `Vendor/Mupen64PlusNext/mupen64plus-rsp-hle/LICENSES`, and
  `Vendor/Mupen64PlusNext/GLideN64/LICENSE` with its `GLideN64/licenses/`
  subtree (gles2n64, GlideHQ, Glow, GLSL-FXAA MIT, readerwriterqueue zlib).
  xxHash is BSD-2-Clause and libretro-common MIT per their file headers; the
  bundled zlib and libpng carry their own licenses in their headers. The
  Angrylion software RDP subtree has no license file in the pinned tree; see
  the open finding in `../docs/license.md`.

Cores whose licenses restrict commercial use (Snes9x and Genesis Plus GX) were
removed on July 17, 2026 and must not be reintroduced. See
[`../docs/license.md`](../docs/license.md). The Opera (3DO),
MAME 2003-Plus (Arcade), and PicoDrive (Sega CD/32X) cores were evaluated,
built, and then **removed from the bundle on July 16, 2026** because their
non-commercial license terms are unresolved; their evaluation record remains
in the ledger.
