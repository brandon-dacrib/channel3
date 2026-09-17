# Third-party notices

> **Release status (July 31, 2026): STOP SHIP for paid App Store distribution.** The
> express non-commercial cores have been removed, but Apple/GPL/AGPL, combined-work,
> exact-source, notice-closure, and trademark gates remain open. External TestFlight
> distribution has nevertheless occurred for builds 27–33 at the maintainer's explicit
> direction, which makes the corresponding-source obligation live now — see
> [`docs/legal/compliance-gap-register.md`](docs/legal/compliance-gap-register.md) G1.
>
> **This file is a summary, not the complete notice set** required by the actual binary
> closure. Build 35 adds an offline Privacy & Legal viewer; public source and
> policy details remain open ([gap register](docs/legal/compliance-gap-register.md)). Current analysis:
> [`docs/legal/`](docs/legal/README.md). Exact pinned license links and the per-component
> matrix: [`docs/app-store-license-review.md`](docs/app-store-license-review.md).
> Observed nested compiler inputs and file-level terms:
> [`docs/compiled-license-closure.md`](docs/compiled-license-closure.md).

## Project license

Channel 3 is licensed under the GNU Affero General Public License, version 3
(`AGPL-3.0-only`). The complete license text is in [`LICENSE`](LICENSE).
This project-level license does not replace the separate terms that apply to
individual third-party components.

## Channel 3 brand art

Channel 3's app icon, top shelf images, and in-app mark are original work by the
Channel 3 project, generated from primitives by `Scripts/make-brand-art.swift`,
with a vector master at `Design/channel3-mark.svg`. They are covered by this
project's `AGPL-3.0-only` license and incorporate no third-party material —
nothing is traced, sampled, or derived from third-party artwork. The top shelf
wordmark is set in Avenir Next Demi Bold, a system font that is rendered rather
than redistributed.

Earlier builds (through build 38) instead used the RomM isotipo, copied from the
RomM Project's tagged `5.0.0` source at `.github/resources/isotipo.png`
(SHA-256 `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f`). It
was removed on September 14, 2026 and no longer appears in the repository or any
build produced from it.

"RomM" and its visual marks remain attributable to the RomM Project
(<https://romm.app>). Channel 3 is an independent client and claims no rights in
them; the name is used only to state, factually, which server Channel 3 connects to.

## Gambatte libretro core

Gambatte is used from pinned source commit
`dfc165599f3f1068c40a0b7ad6fe5f161283d483` in `Vendor/Gambatte`. It is
GPL-2.0-only; the complete upstream license is retained in
`Vendor/Gambatte/COPYING`. The bundled module is built from this pinned source
for each Apple device and simulator platform.

## SNES, Genesis, Master System, and Game Gear replacements

The commercial build uses bsnes commit
`591b7e13b6914beffaa01084e4c0b7a5d9cc0673` (GPL-3.0-only) for SNES,
BlastEm commit `bcd8eed619e7eb3443ad52255753c9a0b0d4dba2`
(GPL-3.0-or-later) for Genesis/Mega Drive, and Gearsystem commit
`8f78e5045abc809ee8ff94034ffe8505a66655a3` (GPL-3.0-or-later) for
Master System, Game Gear, and SG-1000. Snes9x and Genesis Plus GX are no
longer submodules, build inputs, embedded frameworks, or runtime choices.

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
melonDS, bsnes, BlastEm, and Gearsystem (GPL-3.0 family); Handy (zlib-style);
Mupen64Plus-Next (GPL-2.0, with GLideN64 and its MIT/zlib/GPL sub-components,
BSD-2-Clause xxHash, MIT libretro-common, and bundled zlib/libpng) — embedded
for qualification only and not yet offered for play.

Snes9x and Genesis Plus GX were removed from the commercial build because their
licenses prohibit commercial use. The Opera (3DO), MAME 2003-Plus
(Arcade), and PicoDrive (Sega CD/32X) cores were evaluated and then removed
from the bundle over the same concern; those platforms are currently
unsupported.

At build time `Scripts/embed-license-notices.sh` also places every discoverable
`LICENSE`, `COPYING`, `NOTICE`, and `AUTHORS` file from the 25 bundled source trees,
their provenance manifests, and hashes inside `Legal/` in the app bundle. File-level
and generated-input notice closure still requires final review.

## Aptabase Swift SDK

The Apple TV target links the [Aptabase Swift SDK](https://github.com/aptabase/aptabase-swift)
for anonymous, privacy-first usage analytics, added as a Swift Package pinned
exactly to tag `0.3.11` (commit `cfd67fac2a228d448d9d2ac92ffc71589cc3ef00`). It is
licensed under the MIT License (upstream `LICENSE`, copyright the Aptabase authors).
The SDK is used only in the application layer; it is not linked into EmulatorKit or
any bundled core. What the app collects and never collects is documented in
[`docs/analytics.md`](docs/analytics.md).

## User-supplied content

No ROM, BIOS, save, or other user content is included in this repository or
application bundle. Local testing content remains in the app container only.
# Build 35 notice delivery update

The tvOS Privacy & Legal screen displays the bundled `Legal/` inventory offline.
It includes the full Aptabase MIT license and the opening MIT notices from the
pinned Gearsystem and Gearcoleco miniz sources. MIT is the selected license for
those miniz copies. The pinned bsnes `LICENSE.txt` also contains the complete
ISC notice for libco/nall. These additions address known delivery gaps; the
final compiled-input license review remains open in `docs/distribution-readiness.md`.
