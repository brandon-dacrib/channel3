# Bundled libretro core notices

Every bundled core is built from a pinned `Vendor/` git submodule by
`Scripts/build-gambatte-core.sh`, `Scripts/build-snes9x-core.sh`,
`Scripts/build-fceumm-core.sh`, or the table-driven
`Scripts/build-libretro-cores.sh`. Each script asserts the pinned source
revision, the Apple target and architecture, and the libretro entry point.
Per-core provenance (repository, exact commit, license identification, systems,
and shipped artifact names) is recorded in this directory's `*-core.json`
manifests. Compliance review status for every core lives in
[`../docs/license.md`](../docs/license.md); a manifest here is provenance, not
release approval.

## Per-core license notices

- **Gambatte** (GB/GBC) — GPL-2.0-only; notice at `Vendor/Gambatte/COPYING`.
- **Snes9x** (SNES) — Snes9x non-commercial license; notice at `Vendor/Snes9x/LICENSE`.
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
- **Genesis Plus GX** (Genesis/SMS/Game Gear) — custom non-commercial
  license; notice at `Vendor/GenesisPlusGX/license.txt`; redistributions may
  not be sold or used in a commercial product.

Cores whose licenses restrict commercial use (Snes9x, Genesis Plus GX) must
not enter any paid or commercial distribution. The maintainer confirmed on July 17,
2026 that the commercial product will remove them and evaluate bsnes, BlastEm, and
Gearsystem as replacements. That decision is not yet implemented; this file describes
the current bundle. See [`../docs/license.md`](../docs/license.md). The Opera (3DO),
MAME 2003-Plus (Arcade), and PicoDrive (Sega CD/32X) cores were evaluated,
built, and then **removed from the bundle on July 16, 2026** because their
non-commercial license terms are unresolved; their evaluation record remains
in the ledger.
