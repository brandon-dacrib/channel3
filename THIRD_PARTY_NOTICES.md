# Third-party notices

> **Release status (July 17, 2026): STOP SHIP for paid App Store and external
> TestFlight distribution.** This file is a summary, not yet the complete notice set
> required by the actual binary closure. See
> [`docs/app-store-license-review.md`](docs/app-store-license-review.md) for exact
> pinned license links, Apple/GPL analysis, and required remediation, and
> [`docs/compiled-license-closure.md`](docs/compiled-license-closure.md) for the
> observed nested compiler inputs and their file-level terms.

## Project license

romm5 is licensed under the GNU Affero General Public License, version 3
(`AGPL-3.0-only`). The complete license text is in [`LICENSE`](LICENSE).
This project-level license does not replace the separate terms that apply to
individual third-party components.

## RomM isotipo

This app includes `Romm5TV/Assets.xcassets/RommIsotipo.imageset/romm-isotipo.png`,
the RomM isotipo copied from the RomM Project's tagged `5.0.0` source at
`.github/resources/isotipo.png`.

- Source: <https://github.com/rommapp/romm/tree/5.0.0>
- Project: <https://romm.app>
- License assumption directed for this project: `AGPL-3.0-only`
- SHA-256 of the bundled asset: `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f`

"RomM" and its visual marks remain attributable to the RomM Project. Their
inclusion here does not grant independent trademark rights.

## Gambatte libretro core

Gambatte is used from pinned source commit
`dfc165599f3f1068c40a0b7ad6fe5f161283d483` in `Vendor/Gambatte`. It is
GPL-2.0-only; the complete upstream license is retained in
`Vendor/Gambatte/COPYING`. The bundled module is built from this pinned source
for each Apple device and simulator platform.

## Snes9x libretro core

The current tvOS Release target embeds Snes9x from pinned source
commit `b5cc7651f9fc02189cb51b5a43848877db5aec42`. Its upstream license includes
non-commercial restrictions; therefore it is not release-approved and must not
be included in a commercial distribution. The complete upstream notice is
retained in `Vendor/Snes9x/LICENSE`.

## FCEUmm libretro core

FCEUmm is used from pinned source commit
`afe65ef1b4328c0bf2df05fb47a6b31a45bccf47` in `Vendor/FCEUmm`. It is GPL-2.0;
the complete upstream license is retained in `Vendor/FCEUmm/Copying`.

## Additional bundled libretro cores

The remaining bundled cores are each built from a pinned `Vendor/` git
submodule. Exact repositories, commits, license identifications, and artifact
names are recorded per core in the `LibretroCores/*-core.json` manifests, and
the license notices are summarized in
[`LibretroCores/NOTICE.md`](LibretroCores/NOTICE.md):

mGBA (MPL-2.0); PUAE, Stella 2014, Atari800, ProSystem, VICE x64sc, PrBoom,
DOSBox Pure, PCSX-ReARMed, and the Beetle/Mednafen NGP, PC-FX, PCE Fast,
Saturn, VB, and WonderSwan cores (GPL-2.0); Virtual Jaguar, Gearcoleco, and
melonDS (GPL-3.0); Handy (zlib-style).

The Genesis Plus GX (Sega Genesis/Master System/Game Gear) core carries
non-commercial license terms. Like Snes9x above, it is not release-approved
for any commercial distribution; see the compliance ledger in
[`docs/license.md`](docs/license.md). The Opera (3DO), MAME 2003-Plus
(Arcade), and PicoDrive (Sega CD/32X) cores were evaluated and then removed
from the bundle over the same concern; those platforms are currently
unsupported.

The maintainer confirmed on July 17, 2026 that the commercial product will remove
Snes9x and Genesis Plus GX and evaluate bsnes, BlastEm, and Gearsystem as
replacements. That decision is not yet implemented in `main`; this summary therefore
continues to describe the binaries currently embedded by the Release target.

## User-supplied content

No ROM, BIOS, save, or other user content is included in this repository or
application bundle. Local testing content remains in the app container only.
