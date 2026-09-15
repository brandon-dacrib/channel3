# App Store release gates after core replacement

> **Superseded (July 31, 2026)** by
> [`legal/compliance-gap-register.md`](legal/compliance-gap-register.md), which covers
> build 33 and adds the gaps discovered since: external distribution already occurring
> against these gates, no published source, no privacy policy, no in-app legal surface,
> and the analytics consent question. This document is preserved as the build-11 record;
> its combined-work fact list and exact-source procedure are still cited by the current
> package.

**Prepared:** July 17, 2026<br>
**Scope:** engineering compliance preparation for build 11<br>
**Status:** **STOP SHIP for external TestFlight and App Store distribution**

This is issue-spotting and release preparation, not legal advice. It is designed to
let specialist counsel answer narrow questions against a concrete binary and source
package instead of reconstructing the product.

## Gate register

| Gate | What is complete | What remains | Exit evidence |
| --- | --- | --- | --- |
| Express commercial-use restrictions | Snes9x and Genesis Plus GX are removed from submodules, builds, embed allowlist, resolver, manifests, tests, and Xcode outputs. GPL replacements build for device and simulator. | Inspect the signed build 11 archive and preserve an absence search for both old core names and bundle IDs. | Archive inventory, signatures, and hashes. |
| Apple terms versus GPL/AGPL | Current Apple and GNU terms and the known conflict are collected in `app-store-license-review.md`. | Counsel must decide whether Apple's mandatory transfer/Usage Rules and platform signing impose prohibited further restrictions. A custom EULA alone is not assumed to cure them. | Written opinion or explicit App Store exceptions/direct licenses from every necessary rightsholder. |
| GPLv2-only/GPLv3/AGPL combined work | The app and each core are separate Mach-O frameworks communicating through the public libretro C ABI. No core source is linked into the Swift app executable. | The app is purpose-built to select and host the cores, and they are signed/distributed together. Counsel must classify this as an aggregate or combined work. If combined, GPL-2.0-only cores cannot simply be relicensed under AGPLv3/GPLv3. | Written separateness conclusion or compatible permissions for every combination. |
| Notices | Build 11 packages the root license, notice summary, every discoverable license/copying/notice/authors file from the 24 pinned source trees, manifests, pins, and hashes under `Legal/`. | Reconcile the final compiler/linker/resource inputs, especially licenses located only in source headers (for example Gearsystem's miniz notice and bsnes/libco). Add an in-app acknowledgements surface or prove bundled-file access is sufficient. | Counsel-approved notice manifest matched to the signed archive. |
| Exact source | `create-source-release.sh` packages every tracked root and submodule file and emits pins and a hash manifest. Build scripts and the BlastEm tvOS shim are tracked. | The repository is private. Publish a durable, no-login archive for the exact accepted commit and include build logs, local changes, notices, and any required installation material. | Immutable public URL verified while logged out and referenced by app metadata/notice UI. |
| GPLv3 Installation Information | Source pins and build recipes are prepared. | Determine whether Apple TV is a GPLv3 “User Product,” whether App Store/platform signing prevents installation of modified builds, who possesses required authorization material, and whether section 6 can be satisfied for this channel. | Written counsel conclusion and, if required, reproducible installation/signing information. |
| channel3/AGPL provenance | Git history has two author identities, both apparently the maintainer: Brandon Price `<brandon@price.consulting>` and Brandon P. `<brandon@dacrib.net>`. No contrary source-header ownership was found in app/package/scripts paths. | Confirm both identities are the same person, identify copied/generated contributions and assets, and execute an ownership declaration. Relicensing the app shell does not relicense cores. | Signed provenance schedule and, if chosen, a separate App Store license for wholly owned code. |
| RomM trademark/isotipo | Source tag, asset hash, attribution, and independent-client disclaimer are recorded. | Copyright permission under AGPL does not itself grant trademark permission. Obtain written authorization covering the product name, icon, screenshots, metadata, paid distribution, territories, attribution, and non-endorsement—or rebrand and replace the isotipo. | Stored written grant or completed rebrand archive. |

## Exact-source release procedure

After App Store Connect accepts the final build commit:

1. Tag that exact commit (for example `tvos-1.0-build.11`) and initialize every
   submodule recursively.
2. Run `Scripts/create-source-release.sh tvos-1.0-build.11` from a clean tree.
3. Preserve the archive, manifest, compiler/linker logs, archive framework inventory,
   shipped `Legal/` tree, and App Store Connect build identifier together.
4. Publish them at a stable no-login URL. A private repository or a link to moving
   `main` is not sufficient for the planned compliance method.
5. Verify the URL from a logged-out browser and put the immutable URL in the app's
   acknowledgements and App Store metadata before external distribution.

## Facts for the combined-work opinion

- Cores are separate signed dynamic frameworks with their own bundle identifiers.
- The Swift executable opens only its compile-time allowlist; users and ROM files
  cannot select arbitrary executable modules.
- Communication uses libretro callbacks and data buffers for video, audio, input,
  paths, serialization, and lifecycle—not a command-line or process boundary.
- The app remains useful as a RomM browser without cores, but its playback feature is
  specifically designed around them.
- App and frameworks ship in one signed `.app`, under one App Store transaction and
  Apple's platform controls.
- Each core can be removed without changing the host ABI; the resolver then reports
  that platform as unsupported.

Those facts support both sides of the aggregate/combined-work question. Do not encode
one conclusion in the EULA or notices until counsel resolves it.

## Practical release strategies for counsel to compare

1. **Permission/exception strategy:** keep the 24-core product and obtain explicit
   App Store, Apple-as-distributor, signing, payment, linkage, and downstream-rights
   permission from every relevant GPL/AGPL rightsholder. This offers the broadest
   product but has the largest rightsholder surface.
2. **Reduced permissive/weak-copyleft strategy:** ship only independently cleared
   components (the present research identifies Handy and mGBA as starting candidates)
   and separately license maintainer-owned app code for App Store use. Re-audit their
   exact nested closure and MPL source offer before relying on this route.
3. **Different distribution strategy:** distribute a source-buildable client or cores
   through a channel whose mandatory terms preserve copyleft rights. Runtime core
   downloading is not an assumed App Store workaround and needs a separate current
   App Review analysis.

## Questions to send counsel

1. On the documented ABI and one-bundle facts, is each framework mere aggregation or
   part of one combined work with the AGPL app?
2. If separate, can GPLv2-only, GPLv3, AGPLv3, MPL, and permissive components coexist
   in this signed bundle without cross-licensing the host?
3. Do the current Apple standard terms, Usage Rules, minimum EULA terms, FairPlay,
   code signing, or non-transferability impose “further restrictions” prohibited by
   GPLv2 section 6 or GPLv3/AGPLv3 sections 7 and 10?
4. Can a custom EULA and prominent open-source carve-out cure every relevant Apple
   restriction, or are direct rightsholder exceptions required?
5. What Corresponding Source, object/relink material, written offer, network-source,
   and GPLv3 Installation Information must accompany this exact build?
6. Is internal TestFlight limited to the account team a distribution event requiring
   the same cure, and what records should be retained for builds 7–11?
7. Is the proposed app-shell ownership evidence sufficient for dual licensing, and
   what contributor declaration should be executed?
8. What form of RomM trademark authorization is sufficient for the name and isotipo?
