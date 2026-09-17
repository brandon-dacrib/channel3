# Compliance gap register — build 33

## September 12, 2026 engineering update (build 35)

September 13 owner follow-up: repository visibility stays private pending history
review. Public support/privacy/security contact is support@channel3.games. G8 now has
maintainer-reported permission on Discord; preserve the actual message and verify
scope. Six-month Aptabase retention is tentative and conflicts with the provider's
published up-to-five-year period, so no shorter deletion promise is made.

This update takes precedence over the historical findings below. External
TestFlight and App Store remain blocked under the repository's standing rule.

## September 14, 2026 rebrand update (Channel 3)

The product was renamed from **romm5** to **Channel 3** and the iOS/iPadOS target was
dropped. This changes the brand items below and takes precedence over them:

- **G8 narrows to the isotipo.** The name, bundle identifier (`games.channel3.atv`), domain
  (`channel3.games`), repository (`channel3-tv`), and module names no longer use RomM's mark, so
  the reported Discord permission only needs to cover the **logo** and commercial
  distribution carrying it. Preserving the message is still required.
- **G19 was opened and then closed the same day:** the app had still been shipping
  RomM's 5.0.0 isotipo as its logo under an unrelated product name. The isotipo and
  everything derived from it have now been replaced with original generated art, so
  **no RomM-derived visual material remains**. See [`trademark.md`](trademark.md).
- **A new gap, G20: the product name has not been cleared by counsel.** The first rename
  adopted **Bezel** without the search `trademark.md` §3.1 required; running it afterwards
  found an identically-named retro game launcher, so the product was renamed again the
  same day to **Channel 3**. USPTO statuses were then verified (September 15, 2026) and
  are largely favourable — no live registration touches this product's classes — leaving
  one real question: another game studio's common-law use of the same words. Severity
  lowered to S2. See `trademark.md` §3.1.
- **A new App Store Connect record is required.** `games.channel3.atv` cannot be applied to the
  existing `games.romm.romm5` record, so build 37 and its TestFlight history do not carry
  over, and current testers must re-pair.
- **`channel3.games` is not registered yet** (purchase expected September 15, 2026). Every
  `support@channel3.games` address and `https://channel3.games/...` URL in this package — including
  the public contact commitment above and the privacy policy's hosting location — is a
  dead reference until it completes. This blocks G2/G3-adjacent publication promises.
See [`../distribution-readiness.md`](../distribution-readiness.md).

- G3: offline in-app privacy/legal/provenance browsing is implemented, including
  access before pairing. Public policy and exact-source publication remain open.
- G5: default-off explicit consent and the previously missing toggle are now
  implemented; upgrades do not inherit default-on consent. Provider/retention and
  historical data handling still require review.
- G10: closed in source; FCEUmm now has the 24th pinned core manifest and coverage.
- G9: Gearsystem/Gearcoleco header MIT notices and the Aptabase full license now
  ship. The pinned bsnes top-level LICENSE.txt already contains libco's full ISC
  terms. Complete compiled-input closure remains open.
- G1/G4: remain open. Source export now includes the SDK and shallow Git metadata;
  a build-35 archive and hash manifest are staged as a private draft release.
  Public archives and a final independent rebuild remain pending. The policy still
  needs retention verification and publication; contact is support@channel3.games.
- G18: build 35's signed archive passed the exact 24-framework allowlist check,
  signature validation, and legal checksum verification. The retained
  `archive-inventory-e99828c.json` lists all 209 app files with hashes, including
  the framework list and source provenance; removed cores are absent. This closes
  archive absence evidence for this build, not G11's compiled-input license closure.
- All other gates remain open unless independently evidenced. No new legal,
  trademark, hardware, or external-distribution approval is claimed.

## Historical build-33 register

**Prepared:** July 31, 2026<br>
**Supersedes:** the build-11 gate register in
[`../app-store-release-gates.md`](../app-store-release-gates.md), which remains valid as
a July 17 evidence record but does not reflect the current product<br>
**Overall status:** **STOP SHIP for App Store distribution.** External TestFlight
distribution is **already occurring** against these open gaps at the maintainer's
explicit direction.

Severity: **S1** = a live obligation that is currently unmet on shipped binaries.
**S2** = blocks App Store submission. **S3** = must be resolved before submission but
does not block other work.

---

## Register

| ID | Gap | Sev | Evidence needed to close | Owner |
| --- | --- | --- | --- | --- |
| **G1** | **Corresponding Source is not available for binaries already distributed.** Builds 27, 28, 29, and 33 went to external TestFlight testers; `github.com/brandon-dacrib/channel3` is private; no source archive, notice set, or written offer accompanied any of them | **S1** | Counsel's cure instruction; a chosen route from [`source-and-licenses.md`](source-and-licenses.md) §2; published archives verified from a logged-out browser; the build→commit map already retained | Counsel, then maintainer |
| **G2** | **Apple's mandatory terms vs. GPL/AGPL "further restrictions"** — unresolved, and Apple's Minimum Terms *require* the non-transferable grant, so a custom EULA cannot remove it | **S2** | Written opinion, or App Store distribution exceptions from every affected rightsholder | Counsel |
| **G3** | **No in-app legal surface.** `Legal/` is embedded in the bundle but nothing displays it; a tvOS user cannot open bundle files. This defeats both the copyleft notice duty and Guideline 5.1.1(i)'s in-app privacy policy requirement | **S1/S2** | A Settings → Legal screen rendering licenses, source URL, and privacy policy. Spec in [`source-and-licenses.md`](source-and-licenses.md) §4 | Maintainer |
| **G4** | **No privacy policy exists** at any URL, while analytics have shipped since build ~15 including to external testers | **S1/S2** | [`privacy-policy.md`](privacy-policy.md) finalized and published; URL entered in App Store Connect | Maintainer, counsel review |
| **G5** | **Analytics default to ON with no consent prompt.** Guideline 5.1.1(ii) requires consent for usage data "even if such data is considered to be anonymous"; GDPR applies to EU testers already receiving builds | **S1/S2** | Counsel's consent decision, then either a first-run opt-in or a default-off toggle, with the policy and labels updated to match | Counsel, then maintainer |
| **G6** | **Combined work vs. mere aggregation unresolved**, so GPL-2.0-only ↔ GPLv3/AGPLv3 compatibility is unresolved | **S2** | Written separateness conclusion, or compatible permissions for every combination | Counsel |
| **G7** | **GPLv3 §6 Installation Information** unresolved for six GPLv3-family cores and the AGPLv3 app on a signed Apple platform | **S2** | Written conclusion; if required, reproducible installation information — which Apple's model may make impossible | Counsel |
| **G8** | **RomM permission reported on Discord; grant evidence and scope not yet retained.** Reduced to record-keeping by the September 14, 2026 rebrand and logo replacement: the product no longer uses RomM's name or marks, so nothing depends on the grant | **S3** | Preserve the message for the record. No product change is gated on it | Maintainer |
| **G9** | **Notice closure incomplete.** Filename-based discovery misses source-header-only notices — Gearsystem's `miniz.c` (MIT) and bsnes's libco (ISC) confirmed | **S2** | A notice set generated from the final build manifest and reconciled against [`../compiled-license-closure.md`](../compiled-license-closure.md) | Maintainer |
| **G10** | **FCEUmm has no `LibretroCores/*-core.json` manifest** while the other 23 cores do — one bundled core is missing from the machine-readable provenance inventory | **S3** | Add the manifest with repository, commit `afe65ef1b4328c0bf2df05fb47a6b31a45bccf47`, license, systems, and Apple outputs | Maintainer |
| **G11** | **Release-final SBOM does not exist.** The closure evidence is ignored build-log output, not a manifest generated from the signed archive | **S2** | Machine-readable compiler/linker/resource/framework manifests from a clean final build, hashed and archived with the source release | Maintainer |
| **G12** | **No review server.** App Review cannot evaluate the app without a RomM server, and it must contain only documented public-domain or homebrew content | **S2** | A live server, reviewer credentials, pairing instructions, and per-title provenance — spec in [`app-store-submission-pack.md`](app-store-submission-pack.md) §9 | Maintainer |
| **G13** | **Guideline 4.7 sub-rules unaddressed** — 4.7.4's index-and-universal-links requirement may be structurally unsatisfiable; 4.7.5's declared-age mechanism is not built | **S2** | Counsel's view on 4.7's applicability; the 4.7.5 mechanism built; optionally pre-submission App Review guidance | Counsel + maintainer |
| **G14** | **Screenshots and app previews not produced under the no-commercial-content rule** | **S3** | A documented homebrew/public-domain capture set with permission evidence retained | Maintainer |
| **G15** | **LGPL relinking conclusion missing** for the statically incorporated NTSC filters in FCEUmm and Atari800 | **S3** | Written conclusion on the required relinking mechanism or object-file delivery | Counsel |
| **G16** | **App-code ownership not declared.** Two git identities (both the maintainer), no contributor declaration, AI-assisted authorship not characterized | **S3** | Signed ownership declaration, if dual licensing is pursued | Counsel + maintainer |
| **G17** | **External TestFlight record never checked** against Apple's requirements — beta description, feedback email, privacy policy URL, per-build export compliance | **S3** | Verified App Store Connect record | Maintainer |
| **G18** | **Signed-archive absence proof for removed cores** never captured — no archive-level search confirming Snes9x and Genesis Plus GX are truly gone from a shipped build | **S3** | Archive inventory, framework list, and hashes for the submitted build | Maintainer |
| ~~**G19**~~ | ~~The app still uses RomM's 5.0.0 isotipo as its own logo~~ — **CLOSED September 14, 2026.** The isotipo, its imageset, and every icon/top-shelf image derived from it were deleted and replaced with original art generated by `Scripts/make-brand-art.swift`. No RomM-derived visual material remains in the repository or a build made from it | — | Closed — evidence is the removal commit plus the regenerable art source | — |
| **G20** | **The product name has not had counsel's clearance**, though the USPTO record is now verified and is largely favourable. Two names were burned first: `romm5` (RomM's mark) and **Bezel** (abandoned the same day — an identically-named retro game launcher at [retrobezel.com](https://retrobezel.com), plus "bezel" being the emulation field's generic word for a screen overlay). For **Channel 3**, TSDR shows **no live registration in this product's classes**: serial 97679927 (Class 042) abandoned 2024-07-10; serial 99080054 (Class 042, game-development *services*) is a pending application under a non-final Office action; serial 99494790 is registered but Class 045 online social networking. The residual risk is **common-law**: Channel 3 Entertainment Inc. is an active Vancouver game studio (*FOUNDRY*, `channel3.com`). Severity lowered S1 → S2 on the verified record | **S2** | Counsel's view on whether that common-law use plus the pending Class 042 application blocks a Class 009 tvOS app — **before** the App Store Connect record freezes name and bundle identifier. Evidence and TSDR links in [`trademark.md`](trademark.md) §3.1 | Counsel, then maintainer |
| **G21** | ~~`channel3.games` is not registered~~ **Closed September 16, 2026:** the domain is registered and served through Cloudflare; `https://channel3.games/`, `/support/` and `/privacy/` return 200, and `support@channel3.games` forwards to the maintainer through Cloudflare Email Routing (it received Apple's DSA verification code) | ~~S2~~ Closed | Domain registered, mailbox live, and the committed URLs actually resolving before any of them is published or submitted | Maintainer |
| **G22** | **Angrylion RDP subtree ships with no license text.** Mupen64Plus-Next (added September 17, 2026, bundled for qualification only) compiles `mupen64plus-video-angrylion`, and the pinned tree carries no license file or file-level notice for it; upstream angrylion-rdp-plus is MIT but that notice is not reproduced | **S2** | Reproduce upstream's MIT notice and copyright line (with the upstream commit) in `LibretroCores/NOTICE.md`, or build with `HAVE_THR_AL=0`, before any build that carries this core reaches external testers. `docs/license.md` § Nintendo 64 core admission | Maintainer |
| **G23** | **GLideN64 declares GPLv2 but carries gles2n64 under the GPLv3 text** (`Vendor/Mupen64PlusNext/GLideN64/licenses/gles2n64/LICENSE`). If GLideN64 is GPL-2.0-only the combination is inconsistent; if GPL-2.0-or-later, the core joins the GPLv3 group (G-series App Store question already open for bsnes, BlastEm, Gearsystem, Virtual Jaguar, Gearcoleco, melonDS) | **S2** | Counsel reads the pinned `GLideN64/LICENSE` and sub-license files and records the effective license in the admission record | Counsel |

## Closed since the build-11 register

| Item | Resolution |
| --- | --- |
| Express non-commercial cores in the bundle | Snes9x, Genesis Plus GX, Opera, MAME 2003-Plus, and PicoDrive removed from submodules, builds, embed allowlist, resolver, manifests, and tests. Verified in source; archive proof outstanding as G18 |
| Exact-source tooling | `Scripts/create-source-release.sh` packages every tracked root and submodule file with pins and a hash manifest. Publication is still G1 |
| Bundled legal payload | `Scripts/embed-license-notices.sh` packages the root license, notices, discoverable upstream license files, manifests, pins, and hashes into `Legal/`. Discovery gaps are G9; display is G3 |

---

## Remediation sequence

Ordered by what unblocks the most, not by difficulty.

**Now — the live obligations (G1, G4, G5)**

1. Put the counsel questions in [`counsel-brief.md`](counsel-brief.md) §6 in front of an
   attorney, leading with question 5: does external distribution of builds 27–33 need
   cure now, and should distribution pause while it is prepared?
2. Publish the privacy policy. It is a short document, it is required for the external
   distribution already happening, and it does not depend on any other answer.
3. Resolve the analytics consent model. Also cheap, also independent.

**Next — the decisions that gate everything else (G2, G6, G7)**

4. Counsel's Tier 1 answers determine whether the product ships with 24 cores, with two,
   or off the App Store entirely. **Do not build submission assets before this.** The
   review server, screenshots, and store copy are all wasted work if the answer is
   Option B in [`counsel-brief.md`](counsel-brief.md) §7.

**In parallel — brand (G8, G19, G20)**

5. The rebrand to Channel 3 is done and the logo is now original art, which closes G19 and
   removes the bundle-identifier deadline that made this urgent. **No RomM permission is
   needed for the product any more** — G8 survives only as a record-keeping item, since
   nothing in the app depends on the grant. What is left: run the `Channel 3` clearance
   search to close G20, register `channel3.games` to close G21, and create the new App Store
   Connect record for `games.channel3.atv`.

**Then — engineering cleanup (G3, G9, G10, G11)**

6. Build the in-app legal surface. It closes an Apple requirement and a copyleft
   requirement at once and is small, well-scoped UI work.
7. Add the FCEUmm manifest, generate the notice set from the build manifest, and produce
   the release SBOM.

**Last — submission assets (G12, G13, G14, G17, G18)**

8. Review server, 4.7.5 age mechanism, screenshots, TestFlight record verification, and
   archive absence proof.

---

## Standing rule

Update this register in the same change as anything that opens or closes a gap, exactly
as [`../license.md`](../license.md) requires for the third-party ledger. A gap that is
closed in code but still open here will be treated as open at submission time.
