# Commercial App Store license review

**Review date:** July 17, 2026<br>
**Repository state reviewed:** `main` at `9e849028dae1c0bae4be58d940510bab163e44ee`<br>
**Model reviewed:** paid app, or free app with a paid playback unlock, distributed
through Apple's iOS/iPadOS/tvOS App Store with source and build instructions
published separately<br>
**Decision:** **STOP SHIP — the current tvOS bundle is not cleared for paid App
Store or external TestFlight distribution**

This is an engineering license review, not legal advice. A lawyer specializing in
open-source distribution should approve the final binary, source archive, notices,
EULA, and Apple agreements before release.

## Bottom line

Charging for open-source software is not itself the problem. The GNU licenses
expressly permit charging for copies, while MPL 2.0 and zlib-style terms permit
commercial distribution. Publishing source and build instructions is necessary for
several romm5 components, but it does not resolve every restriction.

The current build has four independent stop-ship problems:

1. **Two embedded cores prohibit this business model.** The tvOS Release target
   embeds Snes9x and Genesis Plus GX. Snes9x grants redistribution only for
   non-commercial purposes; Genesis Plus GX says redistributions may not be sold or
   used in a commercial product or activity. A free download with a paid playback
   unlock is still a commercial product/activity. Allocating the price to the shell,
   support, or convenience is not a safe workaround.
2. **Apple's mandatory terms conflict with unexcepted GPL/AGPL rights.** Apple's
   current standard EULA and Media Services terms restrict transfer, redistribution,
   sublicensing, and use. A custom EULA must still use a non-transferable license and
   remain consistent with Apple's Usage Rules. GPLv2 section 6 and GPLv3/AGPLv3
   sections 7 and 10 prohibit downstream restrictions on licensed rights. The
   standard EULA now carves some open-source rights out of its reverse-engineering and
   modification restrictions, but it does not clearly remove the separate transfer
   and redistribution restrictions. The FSF previously enforced GPLv2 on this exact
   App Store issue. Do not treat a custom EULA as a cure without written advice or an
   App Store distribution exception from every relevant rightsholder.
3. **The bundle mixes incompatible copyleft generations without a documented
   exception or separateness conclusion.** romm5 is `AGPL-3.0-only`; several cores
   are `GPL-2.0-only`; other cores are GPLv3. GPLv2-only is not compatible with GPLv3
   or AGPLv3 if the components form one combined work. Dynamic framework loading is
   not automatically "mere aggregation." The app bundles the cores, selects them
   through a purpose-built libretro host, and exchanges more than command-line data.
   A qualified reviewer must conclude that every core is independent in an aggregate,
   or compatible permissions/licenses must cover each combination. Git history shows
   one apparent romm5 author, so the maintainer may be able to dual-license their
   original code; that does not relicense third-party code or prove every file's
   provenance.
4. **Present notice/source delivery is incomplete.** App resources include the root
   AGPL text and a summary, but not complete GPLv2, GPLv3, MPL, custom, and permissive
   notices for the actual binary closure. The GitHub repository is private. A future
   public `main` is not enough: each binary needs a durable, no-login location for its
   exact revision, submodules, changes, build/install scripts, and required notices.
   GPLv3/AGPLv3 builds also need a written section 6 Installation Information
   assessment for the selected Apple distribution method.

There is an independent branding gate: the AGPL on RomM source/assets does not grant
trademark rights in the RomM name or isotipo. Obtain written permission for the name,
icon, screenshots, and metadata, or rebrand and remove the mark before submission.

## Evidence from the current release target

- `Romm5TV.xcodeproj/project.pbxproj` lists all 23 core frameworks as Release build
  outputs, and `Scripts/embed-libretro-cores.sh` embeds Snes9x and Genesis Plus GX.
- `docs/current-status.md` says build 10 was uploaded to TestFlight with all 23
  frameworks. Upload/processing is not license clearance. If external testers can
  access it, expire it and stop external distribution until counsel confirms a cure;
  preserve recipient and exact-source records.
- The project includes only `LICENSE` and `THIRD_PARTY_NOTICES.md` as legal resources.
  The latter is a summary, not the complete required notice set.
- `gh repo view` reported `brandon-dacrib/romm5` as `PRIVATE` on the review date.

## License-by-license commercial matrix

"Commercially allowed" answers only whether charging is permitted. It does not clear
the current Apple bundle. Links target each exact pinned upstream license.

| Component and pinned license | Commercially allowed? | App Store conclusion and principal obligations |
| --- | --- | --- |
| romm5 — [AGPL-3.0-only](../LICENSE), [official text](https://www.gnu.org/licenses/agpl-3.0.html) | Yes | Stop pending Apple-terms and combined-work review. Supply exact Corresponding Source and notices. A separately documented App Store license for wholly maintainer-owned code may be possible after provenance review. |
| RomM 5.0.0 isotipo — [asset source](https://github.com/rommapp/romm/blob/5.0.0/.github/resources/isotipo.png), [project AGPL-3.0-only](https://github.com/rommapp/romm/blob/5.0.0/LICENSE) | Copyright license permits commercial use | Stop pending written trademark/brand permission. The copyright license does not grant rights to present the app name, icon, or metadata as official or endorsed. Bundled asset SHA-256: `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f`. |
| Gambatte `dfc1655` — [GPL-2.0-only](https://github.com/libretro/gambatte-libretro/blob/dfc165599f3f1068c40a0b7ad6fe5f161283d483/COPYING) | Yes | Stop pending GPL/App Store and combination review. Complete source, build scripts, GPL text, copyright, and modification notices are required. |
| Snes9x `b5cc765` — [custom non-commercial](https://github.com/snes9xgit/snes9x/blob/b5cc7651f9fc02189cb51b5a43848877db5aec42/LICENSE) | **No** | Remove from every commercial build or obtain written commercial/App Store permission from all necessary rightsholders. JMA/filter code has additional terms. |
| FCEUmm `afe65ef` — [GPL-2.0-only](https://github.com/libretro/libretro-fceumm/blob/afe65ef1b4328c0bf2df05fb47a6b31a45bccf47/Copying) | Yes | Same stop and duties as Gambatte. Preserve the [NTSC filter notice](https://github.com/libretro/libretro-fceumm/blob/afe65ef1b4328c0bf2df05fb47a6b31a45bccf47/src/ntsc/license.txt) if compiled. |
| mGBA `6dce57e` — [MPL-2.0](https://github.com/libretro/mgba/blob/6dce57eef127dc4cc292644f38196e0e7c58590c/LICENSE) | Yes | Potential candidate. Make exact MPL-covered source available, tell recipients how to get it, retain notices, and do not restrict rights in the MPL source. Audit compiled third parties. |
| PUAE `6dec430` — [GPL-2.0-or-later](https://github.com/libretro/libretro-uae/blob/6dec430be96028c4f85dde817c2ae23607d2de3c/COPYING) | Yes | Stop pending GPL/App Store review. Inventory libchdr, libmpeg2, zstd, and slirp if compiled. |
| Stella 2014 `4a7da82` — [GPL-2.0-only](https://github.com/libretro/stella2014-libretro/blob/4a7da82595d27b8df7af1ecb467a64b642a41bc9/stella/license.txt) | Yes | Stop pending GPLv2/App Store and combination review. |
| Atari800 `9d3bcf2` — [GPL-2.0-or-later](https://github.com/libretro/libretro-atari800/blob/9d3bcf283502512052e21c6f1453fbdf7aa3122b/atari800/COPYING) | Yes | Stop pending GPL/App Store review and exact source/notice delivery. |
| ProSystem `363b6df` — [GPL-2.0-only](https://github.com/libretro/prosystem-libretro/blob/363b6dfbd3e240762e022c2b4897b4fe55722be3/License.txt) | Yes | Stop pending GPLv2/App Store review. Preserve the [BupBoop zlib notice](https://github.com/libretro/prosystem-libretro/blob/363b6dfbd3e240762e022c2b4897b4fe55722be3/bupboop/License.txt) if compiled. |
| Virtual Jaguar `1882804` — [GPL-3.0-only](https://github.com/libretro/virtualjaguar-libretro/blob/18828045f76a803206ebffc9b8d57842287b7552/LICENSE) | Yes | Stop pending GPLv3 Apple-terms and Installation Information review. |
| Handy `bc55d46` — [zlib-style](https://github.com/libretro/libretro-handy/blob/bc55d462f0b2d6b073ea93dc552ebd73cec60fd1/lynx/license.txt) | Yes | Potential candidate. Retain the full notice; do not misrepresent origin or claim authorship of altered source. |
| VICE x64sc `7946cfa` — [GPL-2.0-or-later](https://github.com/libretro/vice-libretro/blob/7946cfa0d3775e958616d4d107de867a4616ae6c/COPYING) | Yes | Stop pending GPL/App Store review. Audit ReSID/ReSIDfp and compiled utility notices. |
| Gearcoleco `95f6ee7` — [GPL-3.0-only](https://github.com/drhelius/Gearcoleco/blob/95f6ee7e7cd71736401813a1afe73fad4d42cf6d/LICENSE) | Yes | Stop pending GPLv3 Apple-terms and Installation Information review. |
| PrBoom `bd6da91` — [GPL-2.0-or-later](https://github.com/libretro/libretro-prboom/blob/bd6da9131418007839f0aeb5a2feb37f9e220163/COPYING) | Yes | Stop pending GPL/App Store review. Audit FluidLite, libmad, and miniz. No engine license grants Doom WAD rights. |
| DOSBox Pure `a4a0bab` — [GPL-2.0-or-later](https://github.com/schellingb/dosbox-pure/blob/a4a0bab7f8931433588f2fcad9045c85b277373d/LICENSE) | Yes | Stop pending GPL/App Store review and exact source/notice delivery. |
| Beetle NGP `a50d5ac` — [GPL-2.0-or-later](https://github.com/libretro/beetle-ngp-libretro/blob/a50d5ac288a81f2104ddf43195a4efdd15c72227/COPYING) | Yes | Stop pending GPL/App Store review. |
| melonDS `c9550d1` — [GPL-3.0-or-later](https://github.com/libretro/melonDS/blob/c9550d18923fe86a5ad9faa159399b55c12b47f1/LICENSE) | Yes | Stop pending GPLv3 Apple/Installation Information review. Audit Dolphin-derived code, FatFs, and Teakra. |
| Beetle PC-FX `650c30e` — [GPL-2.0-or-later](https://github.com/libretro/beetle-pcfx-libretro/blob/650c30ea2203636a1716675854d11c608ed6eacc/COPYING) | Yes | Stop pending GPL/App Store review. Audit libchdr, LZMA, and Tremor. |
| PCSX-ReARMed `050981b` — [GPL-2.0-or-later](https://github.com/libretro/pcsx_rearmed/blob/050981b6eeb715f142854f57c68086f62921f027/COPYING) | Yes | Stop pending GPL/App Store review. Audit libchdr/LZMA/zlib/zstd and whether lightrec/GNU Lightning enter the Apple build. |
| Genesis Plus GX `fa4dca5` — [custom non-commercial and component licenses](https://github.com/libretro/Genesis-Plus-GX/blob/fa4dca561e08d5be9077419f7b255e1da213ed21/LICENSE.txt) | **No** | Remove from every commercial build or obtain written permission. Complete source does not override its no-sale/no-commercial-product clause. |
| Beetle PCE Fast `0bc6c86` — [GPL-2.0-or-later](https://github.com/libretro/beetle-pce-fast-libretro/blob/0bc6c86928343ca4202c5b6ef33fa4387c47fc12/COPYING) | Yes | Stop pending GPL/App Store review. Audit libchdr, LZMA, zstd, and Tremor. |
| Beetle Saturn `6f0cb9d` — [GPL-2.0-or-later](https://github.com/libretro/beetle-saturn-libretro/blob/6f0cb9d1b9689601cd7dbf08e992d232304f50f7/COPYING) | Yes | Stop pending GPL/App Store review. Audit libchdr, LZMA, zstd, and Tremor. |
| Beetle VB `38e7a0e` — [GPL-2.0-or-later](https://github.com/libretro/beetle-vb-libretro/blob/38e7a0ec9ac7079ca1c1e3dd9aaf5b56f527efca/COPYING) | Yes | Stop pending GPL/App Store review. |
| Beetle WonderSwan `da6d0d9` — [GPL-2.0-or-later](https://github.com/libretro/beetle-wswan-libretro/blob/da6d0d9acb8d4e9bd6725ab44225a275325d8352/COPYING) | Yes | Stop pending GPL/App Store review. |

### Evaluated cores that must stay out

- Opera/FreeDO — [pinned non-commercial evidence](https://github.com/libretro/opera-libretro/blob/1edda8a2a6c6b9ae259d5c7cd7d54dcba9ee7e32/libopera/opera_arm.c)
- MAME 2003-Plus — [pinned non-commercial license](https://github.com/libretro/mame2003-plus-libretro/blob/2cca4441706b952c2eaf8264713b53fd5452e0bd/LICENSE.md)
- PicoDrive — [pinned non-commercial license](https://github.com/libretro/picodrive/blob/f0d4a0118a9733a1f10bce5a4ac772c474f9300d/COPYING)

## Transitive-license closure still required

Additional license files below the pinned submodules show that repository-level labels
are not a release inventory. File presence does not prove compilation. Generate the
compiler/linker input list for the exact Release archive and resolve at least:

- libchdr, LZMA, zstd, Tremor, libFLAC, zlib, and NTSC filter families;
- GNU Lightning/lightrec in PCSX-ReARMed; libmpeg2/slirp in PUAE;
- FluidLite/libmad/miniz in PrBoom; Dolphin/FatFs/Teakra in melonDS;
- ReSID/ReSIDfp and utilities in VICE; JMA/optional filters in Snes9x;
- mGBA's vendored libpng, zlib, inih, and other third-party directories; and
- Genesis Plus GX's LGPL, BSD, CC0, zlib, LZMA, zstd, Tremor, libFLAC, minimp3,
  and libchdr materials in addition to its controlling non-commercial license.

Record each compiled path/revision, notice, local change, and obligation. Preserve the
build-generated file list as release evidence.

## Paths to a commercial release

The 23-core product cannot be cleared merely by publishing source:

1. **Lowest licensing risk:** retain only permissive or weak-copyleft candidates
   (currently Handy and mGBA), after their compiled dependency audits. Separately
   license maintainer-owned app code for App Store distribution while keeping source
   under AGPL if desired. First prove all app code/assets can be dual-licensed.
2. **Permission path:** obtain explicit commercial/App Store permission or exceptions
   from every necessary GPL, AGPL, and non-commercial rightsholder, covering Apple as
   distributor, mandatory Apple terms, signing/security controls, payment, and the
   linkage model. This may be impractical for multi-author cores.
3. **Different distribution channel/architecture:** use a reviewed channel where users
   retain all copyleft rights, or independently distributed cores only if Apple's live
   rules and counsel approve that design. Do not download executable cores at runtime
   under the current App Review rules.

## Release checklist

- [ ] Snes9x and Genesis Plus GX are absent, or signed permissions cover the exact use.
- [ ] Every GPL/AGPL component has an exception/direct license or a written specialist
      conclusion addressing Apple restrictions.
- [ ] The libretro host/framework combined-work analysis resolves GPL-2.0-only versus
      GPLv3/AGPLv3 compatibility.
- [ ] A build-generated inventory proves every compiler/linker/resource input.
- [ ] Complete license/copyright texts—not summaries alone—ship as required.
- [ ] A public, no-login release contains the exact app commit, submodules, patches,
      interface definitions, and build/install scripts. It is tagged per shipped build.
- [ ] In-app acknowledgements and metadata link to exact immutable source/notices; the
      links work logged out.
- [ ] GPLv3/AGPLv3 Installation Information and signing restrictions have a written
      conclusion.
- [ ] Any custom EULA is reviewed against component licenses and Apple's minimum terms.
- [ ] Written RomM naming/isotipo permission is stored, or the app is rebranded.
- [ ] No ROM, BIOS, keys, commercial artwork/screenshots, or game data ships.
- [ ] App Review notes explain the user-owned server, content rights, embedded-core
      list, no runtime core downloads, and age/content controls.
- [ ] The final signed archive matches the approved SBOM, notices, and source release.

## Draft App Store description

**Do not submit until every release gate is complete.** The final app name and RomM
references also depend on trademark permission. Apple allows 4,000 plain-text
characters; use one consolidated notice page rather than pasting every dependency URL.

```text
romm5 is an independent native client for a RomM 5 server you operate.

Browse your personal game library from iPhone, iPad, and Apple TV, connect to your server with device pairing, and play supported titles using a compatible controller. Game files come only from the RomM server you configure and are handled locally by the app.

REQUIRES
• Your own reachable RomM 5 server
• Games and any required firmware that you are legally entitled to use
• A compatible controller for gameplay on Apple TV

romm5 does not include games, ROMs, firmware, encryption keys, or a public game catalog. It does not sell or provide game content. Compatibility varies by platform, title, controller, device, and server configuration.

This is an independent third-party client and is not an official RomM app. RomM and the names of emulated systems belong to their respective owners.

Source code and exact-version build instructions:
https://github.com/brandon-dacrib/romm5

Open-source licenses and third-party notices:
https://github.com/brandon-dacrib/romm5/blob/main/THIRD_PARTY_NOTICES.md

Release-specific source and notices:
[PUBLIC, IMMUTABLE RELEASE URL — REQUIRED BEFORE SUBMISSION]
```

Do not claim save sync, persistent downloads, universal purchase, supported platforms,
or privacy behavior until the cleared binary verifies them. The GitHub URLs are unusable
while the repo is private. Replace the placeholder with an immutable tag/release, not
`main`.

## Draft App Review notes

```text
romm5 is a client for a private RomM 5 server controlled by the reviewer/user. It contains no games, ROMs, BIOS/firmware, keys, or public content catalog. The app downloads only a game selected from the authenticated user's own server and does not download executable emulator cores; every cleared core is embedded in the submitted binary.

Review access: [stable review server], [non-expiring account/device-code instructions]. All review-server games and artwork are original, public-domain, or licensed for review; evidence: [URL].

Business model: [paid up front / free plus named non-consumable IAP]. Payment is for client functionality and does not sell games or third-party cores.

Exact source, build instructions, core list, licenses, and notices for build [NUMBER]: [IMMUTABLE PUBLIC RELEASE URL]. RomM brand authorization and third-party content authorization can be supplied on request.
```

## Primary legal and policy sources

- [GNU FAQ: charging and source-download duties](https://www.gnu.org/licenses/gpl-faq.en.html#DoesTheGPLAllowMoney)
- [GNU FAQ: GPLv2/GPLv3 incompatibility](https://www.gnu.org/licenses/gpl-faq.en.html#v2v3Compatibility)
- [GNU FAQ: dynamic linking](https://www.gnu.org/licenses/gpl-faq.en.html#GPLStaticVsDynamic)
- [GNU FAQ: exact source revision](https://www.gnu.org/licenses/gpl-faq.en.html#SourceInCVS)
- [GNU FAQ: Installation Information](https://www.gnu.org/licenses/gpl-faq.en.html#InstInfo)
- [FSF App Store GPL enforcement](https://www.fsf.org/news/2010-05-app-store-compliance/)
- [AGPLv3](https://www.gnu.org/licenses/agpl-3.0.html), [GPLv3](https://www.gnu.org/licenses/gpl-3.0.html), and [GPLv2](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html)
- [MPL 2.0](https://www.mozilla.org/MPL/2.0/) and [Mozilla executable-distribution FAQ](https://www.mozilla.org/MPL/2.0/FAQ/)
- [Apple standard EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)
- [Apple Media Services terms/Usage Rules](https://www.apple.com/legal/internet-services/itunes/)
- [Apple custom EULA instructions](https://developer.apple.com/help/app-store-connect/manage-app-information/provide-a-custom-license-agreement)
- [Apple Developer Program License Agreement/minimum EULA terms](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [App Store description/support URL requirements](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information)

Recheck live Apple and GNU terms on submission day and retain a dated copy/hash.

## Hashes of reviewed top-level notices

These identify the notices examined; they do **not** prove compiled-source closure.

| File(s) | SHA-256 |
| --- | --- |
| `LICENSE` | `0d96a4ff68ad6d4b6f1f30f713b18d5184912ba8dd389f86aa7710db079abcb0` |
| `Vendor/Gambatte/COPYING` | `ab15fd526bd8dd18a9e77ebc139656bf4d33e97fc7238cd11bf60e2b9b8666c6` |
| `Vendor/Snes9x/LICENSE` | `70efeee282d82a6e9d26aeed5466d08c632369858371dc6a4644c8dcedc2be78` |
| `Vendor/FCEUmm/Copying` | `a6996dcf0c334281f734560926e079b2dbbd5b78e81c0ca00a413ec01e1cd2fb` |
| `Vendor/MGBA/LICENSE` | `fab3dd6bdab226f1c08630b1dd917e11fcb4ec5e1e020e2c16f83a0a13863e85` |
| `Vendor/PUAE/COPYING` | `dcc100d4161cc0b7177545ab6e47216f84857cda3843847c792a25289852dcaa` |
| `Vendor/Stella2014/stella/license.txt` | `310782e1abd43c4de6217c513e328bddf999d39302d67c6e05b10a59959827af` |
| `Vendor/Atari800/atari800/COPYING` | `e6d6a009505e345fe949e1310334fcb0747f28dae2856759de102ab66b722cb4` |
| `Vendor/ProSystem/License.txt` | `9fae8c2ae211ea4b3515621484bb0a558a0ca62d05c9534265c7e223bdf981b0` |
| `Vendor/VirtualJaguar/LICENSE`, `Vendor/MelonDS/LICENSE` | `8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903` |
| `Vendor/Handy/lynx/license.txt` | `c75a7fed8afe9d6a5a70a48c0b52bf37207e8dee49dfa664b0b73819248db671` |
| `Vendor/VICE/COPYING` | `b8a2f73f743dc1a51aff23f1aacbca4b868564db52496fa3c0caba755bfd1eaf` |
| `Vendor/Gearcoleco/LICENSE` | `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986` |
| `Vendor/PrBoom/COPYING` | `1cba07ce0f6d1366d84b7cc62b76966ba79075e5f379c1e230c3ff0635fa789f` |
| `Vendor/DOSBoxPure/LICENSE` | `61e0922747762a12e88a47ab66ef4ed026148361900440086b4863145973a374` |
| Beetle-family GPLv2 notices (six files) | `a6996dcf0c334281f734560926e079b2dbbd5b78e81c0ca00a413ec01e1cd2fb` |
| `Vendor/PCSXReARMed/COPYING` | `0efb4db8000c609bd2f06e61fcbc59af05519d122f5b3597b7c493224946c61d` |
| `Vendor/GenesisPlusGX/LICENSE.txt` | `642c163624269243d1f6b29d759d4e3a2d161bdc272c90d82ecbeec82ae26755` |
