# Observed Apple core compiler-input license closure

> **Still the reference for nested per-core license terms**, but frozen at build 11. The
> current package is [`legal/`](legal/README.md); the notice defects this appendix
> identified are tracked as gaps G9–G11 in
> [`legal/compliance-gap-register.md`](legal/compliance-gap-register.md).

**Review date:** July 17, 2026<br>
**Application source state:** replacement implementation for build 11<br>
**Result:** useful notice inventory, but **not a release-final binary closure**

This appendix records which nested third-party source families appeared in the
Apple core build evidence, including the build 11 replacements. It supplements the commercial
decision in
[`app-store-license-review.md`](app-store-license-review.md); it does not approve
the current bundle. Snes9x and Genesis Plus GX have been removed. The express
non-commercial prohibition is therefore resolved in source, while GPL/AGPL versus
App Store and combined-work questions still block external distribution.

## Method and limits

- The 20 table-built cores were inspected through the device and simulator compiler
  invocations in `.build/corelogs/*-cores.log` and
  `.build/corelogs/*-appletvsimulator.log`. DOSBox Pure's own `Compiling ...`
  records were used because its log suppresses full compiler commands.
- Gambatte and FCEUmm were inspected with dry-run make plans using the same
  pinned submodules and tvOS variables as their dedicated build scripts.
- Device and simulator source lists are not identical for every core. The table uses
  the union of both observed slices and records license families rather than claiming
  that one slice proves the other.
- A compiler log cannot prove the complete linker/resource closure. It may miss
  header-only code, generated code/data, assembler or prebuilt objects, linker-only
  inputs, SDK/runtime components, and files removed by dead stripping. The logs are
  ignored build artifacts rather than immutable release evidence.
- “Not observed” means absent from these compiler inputs/make plans. It does not mean
  that the directory can never enter another configuration or future build.

Before release, generate machine-readable compiler, linker, asset, framework, and
signed-archive manifests from a clean final build; preserve them with the exact source
archive and hash the manifests. The current app also still lacks the complete notice
set described below.

## Per-core findings

The parent-core license links remain in the commercial review. These are the nested
licenses and file-level terms confirmed by the observed Apple inputs.

| Core | Confirmed nested inputs and pinned terms | Important exclusion or action |
| --- | --- | --- |
| Gambatte | Compiled libretro-common files carry file-level [MIT terms](https://github.com/libretro/gambatte-libretro/blob/dfc165599f3f1068c40a0b7ad6fe5f161283d483/libgambatte/libretro-common/file/file_path.c). | Reproduce the notices for every compiled libretro-common file; the parent remains GPL-2.0-only. |
| Snes9x (historical; removed) | The old build compiled the LGPL-2.1-or-later SNES NTSC filter. | Not present in build 11; retain this row only as a reintroduction warning. |
| bsnes | GPL-3.0-only parent; the compiled tree contains SameBoy code under MIT (`bsnes/gb/LICENSE`) and libco identifies ISC terms in its source header. | Package GPL and MIT texts. Reconcile libco/nall and all compiled file-level notices before external release. |
| FCEUmm | NES NTSC is [LGPL-2.1-or-later](https://github.com/libretro/libretro-fceumm/blob/afe65ef1b4328c0bf2df05fb47a6b31a45bccf47/src/ntsc/license.txt); its vendored compression code uses the [zlib license](https://github.com/libretro/libretro-fceumm/blob/afe65ef1b4328c0bf2df05fb47a6b31a45bccf47/src/drivers/libretro/deps/zlib/zlib.h); libretro-common files carry MIT notices. | Parent remains GPL-2.0-only. Preserve all component notices and source. |
| mGBA | `src/third-party/inih/ini.c` is [BSD-3-Clause](https://github.com/libretro/mgba/blob/6dce57eef127dc4cc292644f38196e0e7c58590c/src/third-party/inih/LICENSE.txt). | No libpng, zlib, Discord RPC, or other `src/third-party` compiler input was observed. Include the inih notice in binary materials; parent remains MPL-2.0. |
| PUAE | 7-Zip/LZMA C files state [public domain](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/7zip/7z.h); libchdr is [BSD-3-Clause](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/libchdr/LICENSE.txt), with dr_flac offered as [public domain or MIT-0](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/libchdr/include/dr_libs/dr_flac.h); libmpeg2 is [GPL-2.0-or-later](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/libmpeg2/src/decode.c); libz is [zlib](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/libz/zlib.h); zstd is [BSD-3-Clause](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/deps/zstd/LICENSE); libretro-common files carry MIT notices. | slirp was not observed. Select and document MIT-0 for dr_flac and BSD-3-Clause for zstd rather than relying on public-domain or GPL alternatives. Parent and libmpeg2 are GPL-2.0-or-later. |
| Stella 2014 | Compiled libretro-common files carry file-level [MIT terms](https://github.com/libretro/stella2014-libretro/blob/4a7da82595d27b8df7af1ecb467a64b642a41bc9/libretro-common/file/file_path.c). | Parent remains GPL-2.0-only. |
| Atari800 | Atari NTSC is [LGPL-2.1-or-later](https://github.com/libretro/libretro-atari800/blob/9d3bcf283502512052e21c6f1453fbdf7aa3122b/atari800/src/atari_ntsc/atari_ntsc.c); compression uses the [zlib license](https://github.com/libretro/libretro-atari800/blob/9d3bcf283502512052e21c6f1453fbdf7aa3122b/deps/zlib/zlib.h); libretro-common files carry MIT notices. | Parent remains GPL-2.0-or-later. |
| ProSystem | BupBoop/coretone uses the [zlib license](https://github.com/libretro/prosystem-libretro/blob/363b6dfbd3e240762e022c2b4897b4fe55722be3/bupboop/License.txt); libretro-common files carry MIT notices. | Parent remains GPL-2.0-only. |
| Virtual Jaguar | Compiled libretro-common files carry file-level MIT terms. | No other separately licensed nested directory was identified in the observed compiler paths; parent remains GPL-3.0-only. |
| Handy | Compiled libretro-common files carry file-level MIT terms. | Preserve both Handy's zlib-style notice and libretro-common notices. This remains a permissive candidate, not an approved release artifact. |
| VICE x64sc | 7-Zip/LZMA C files state [public domain](https://github.com/libretro/vice-libretro/blob/7946cfa0d3775e958616d4d107de867a4616ae6c/deps/7zip/7z.h); libz uses the [zlib license](https://github.com/libretro/vice-libretro/blob/7946cfa0d3775e958616d4d107de867a4616ae6c/deps/libz/zlib.h); both ReSID [source](https://github.com/libretro/vice-libretro/blob/7946cfa0d3775e958616d4d107de867a4616ae6c/vice/src/resid/wave.cc) and ReSIDfp [source](https://github.com/libretro/vice-libretro/blob/7946cfa0d3775e958616d4d107de867a4616ae6c/vice/src/residfp/builders/residfp-builder/residfp/Filter.cpp) say GPL-2.0-or-later; libretro-common files carry MIT notices. | Earlier uncertainty is resolved: both SID implementations enter the observed build. Use the file headers, not the mismatched nested `COPYING` version alone, for SPDX conclusions. Parent remains GPL-2.0-or-later. |
| Gearcoleco | miniz offers [MIT or Unlicense](https://github.com/drhelius/Gearcoleco/blob/95f6ee7e7cd71736401813a1afe73fad4d42cf6d/platforms/shared/dependencies/miniz/miniz.c). | Select MIT and reproduce its notice. Parent remains GPL-3.0-only. |
| PrBoom | libmad is [GPL-2.0-or-later](https://github.com/libretro/libretro-prboom/blob/bd6da9131418007839f0aeb5a2feb37f9e220163/deps/libmad/bit.c); miniz is [MIT](https://github.com/libretro/libretro-prboom/blob/bd6da9131418007839f0aeb5a2feb37f9e220163/deps/miniz/LICENSE); stb_vorbis offers [MIT or Unlicense](https://github.com/libretro/libretro-prboom/blob/bd6da9131418007839f0aeb5a2feb37f9e220163/deps/stb/stb_vorbis.c); libretro-common files carry MIT notices. | FluidLite was not observed. Select MIT for stb_vorbis and reproduce both MIT notices. Parent and libmad remain GPL-2.0-or-later. |
| DOSBox Pure | Two compiled MAME-derived sound files are labeled BSD-3-Clause: [SAA1099](https://github.com/schellingb/dosbox-pure/blob/a4a0bab7f8931433588f2fcad9045c85b277373d/src/hardware/mame/saa1099.cpp) and [SN76496](https://github.com/schellingb/dosbox-pure/blob/a4a0bab7f8931433588f2fcad9045c85b277373d/src/hardware/mame/sn76496.cpp). `drive_zip.cpp` also embeds code marked public domain. | Ship the complete [BSD-3-Clause terms](https://spdx.org/licenses/BSD-3-Clause.html) with the named copyright holders; parent remains GPL-2.0-or-later. |
| Beetle NGP | Compiled libretro-common files carry file-level MIT terms. | Parent remains GPL-2.0-or-later. |
| melonDS | FatFs uses a [1-clause BSD-style license](https://github.com/libretro/melonDS/blob/c9550d18923fe86a5ad9faa159399b55c12b47f1/src/fatfs/LICENSE.txt); Teakra is [MIT](https://github.com/libretro/melonDS/blob/c9550d18923fe86a5ad9faa159399b55c12b47f1/src/teakra/LICENSE); libretro-common files carry MIT notices. | `src/dolphin` was not observed. Parent remains GPL-3.0-or-later. FatFs does not require a binary notice, but its notice must remain in distributed source. |
| Beetle PC-FX | libchdr is [BSD-3-Clause](https://github.com/libretro/beetle-pcfx-libretro/blob/650c30ea2203636a1716675854d11c608ed6eacc/deps/libchdr/LICENSE.txt); LZMA SDK is [public domain](https://github.com/libretro/beetle-pcfx-libretro/blob/650c30ea2203636a1716675854d11c608ed6eacc/deps/lzma-19.00/LICENSE); zlib 1.2.11 is [zlib](https://github.com/libretro/beetle-pcfx-libretro/blob/650c30ea2203636a1716675854d11c608ed6eacc/deps/zlib-1.2.11/zlib.h); Tremor is [BSD-3-Clause](https://github.com/libretro/beetle-pcfx-libretro/blob/650c30ea2203636a1716675854d11c608ed6eacc/mednafen/tremor/COPYING); libretro-common files carry MIT notices. | libchdr also compiles dr_flac code offered as public domain/MIT-0; select MIT-0 and include its notice. Parent remains GPL-2.0-or-later. |
| PCSX-ReARMed | libchdr is BSD-3-Clause; LZMA SDK is [public domain](https://github.com/libretro/pcsx_rearmed/blob/050981b6eeb715f142854f57c68086f62921f027/deps/libchdr/deps/lzma-24.05/LICENSE); zlib 1.3.1 is [zlib](https://github.com/libretro/pcsx_rearmed/blob/050981b6eeb715f142854f57c68086f62921f027/deps/libchdr/deps/zlib-1.3.1/LICENSE); zstd is [BSD-3-Clause](https://github.com/libretro/pcsx_rearmed/blob/050981b6eeb715f142854f57c68086f62921f027/deps/libchdr/deps/zstd-1.5.6/LICENSE); libretro-common files carry MIT notices. | The device log reports `DYNAREC: 0` and `-DDRC_DISABLE`; neither lightrec nor GNU Lightning was observed. This exclusion must be rechecked for every release configuration. Parent remains GPL-2.0-or-later. |
| Genesis Plus GX (historical; removed) | The old build had LGPL, BSD, zlib, zstd, LZMA, and MIT nested terms under a controlling non-commercial license. | Not present in build 11; retain this row only as a reintroduction warning. |
| BlastEm | GPL-3.0-or-later parent; bundled zlib is under its zlib notice (`zlib/LICENSE`). The local tvOS shim disables desktop terminal, UI-debug, and render-thread hooks but does not add third-party code. | Package GPL and zlib texts, the exact fork pin, shim, generated-source inputs, and build recipe. Counsel must review GPLv3/Apple and combined-work treatment. |
| Gearsystem | GPL-3.0-or-later parent; the compiled miniz source includes an MIT notice for RAD Game Tools, Valve, Rich Geldreich, and Tenacious Software. | The automatic filename scan does not discover a license embedded only in `miniz.c`; reproduce that complete notice explicitly before external release. |
| Beetle PCE Fast | The observed families are libchdr BSD-3-Clause, LZMA public domain, zlib, zstd BSD-3-Clause, Tremor BSD-3-Clause, and libretro-common MIT; the pinned [libchdr license](https://github.com/libretro/beetle-pce-fast-libretro/blob/0bc6c86928343ca4202c5b6ef33fa4387c47fc12/deps/libchdr/LICENSE.txt) anchors that snapshot. | Include every family notice, including dr_flac MIT-0. Parent remains GPL-2.0-or-later. |
| Beetle Saturn | The observed families are libchdr BSD-3-Clause, LZMA public domain, zlib, zstd BSD-3-Clause, Tremor BSD-3-Clause, and libretro-common MIT; the pinned [libchdr license](https://github.com/libretro/beetle-saturn-libretro/blob/6f0cb9d1b9689601cd7dbf08e992d232304f50f7/deps/libchdr/LICENSE.txt) anchors that snapshot. | Include every family notice, including dr_flac MIT-0. Parent remains GPL-2.0-or-later. |
| Beetle VB | Compiled libretro-common files carry file-level MIT terms. | Parent remains GPL-2.0-or-later. |
| Beetle WonderSwan | Compiled libretro-common files carry file-level MIT terms. | Parent remains GPL-2.0-or-later. |

## Notice consequences

The final distribution materials need more than one top-level license per core:

- reproduce BSD-3-Clause, MIT, MIT-0, zlib, and Tremor notices wherever their
  binary-distribution clauses require it;
- preserve file-level libretro-common notices and all source-only notices in the
  corresponding source archive;
- provide the exact GPL/LGPL/MPL covered source, modifications, build material, and
  license texts required by the selected compliance method;
- for LGPL filters statically incorporated into a core, obtain a written conclusion
  on the required relinking mechanism/object files and on Apple's restrictions;
- name the selected branch of every dual license (MIT for miniz/stb_vorbis, MIT-0 for
  dr_flac, BSD-3-Clause for zstd) in the SBOM and notice generator; and
- never treat a nested permissive license as replacing a parent core's copyleft or
  non-commercial terms.

The checked-in `THIRD_PARTY_NOTICES.md` remains only a summary. Do not turn this
research appendix into the shipped notice file by hand. Generate the release notice
set from the final manifest, compare it with this appendix, and have counsel approve
the result.
