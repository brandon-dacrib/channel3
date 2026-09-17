# Counsel brief — Channel 3

**Prepared:** July 31, 2026<br>
**Product state:** tvOS build 33 (`MARKETING_VERSION` 1.0), iOS/iPadOS shell target<br>
**Prepared by:** Brandon Price, sole developer and maintainer<br>
**Purpose:** give specialist counsel a complete, verifiable fact base so the open
questions can be answered against a concrete binary and source package

This document is written by the developer, not by a lawyer, and is not legal advice.
It is issue-spotting and fact assembly. Where it states a conclusion, that conclusion
is the developer's working assumption and is offered for counsel to confirm, correct,
or reject.

---

## 1. How to use this package

Read in this order. Each document is self-contained; the later ones are drafts that
depend on decisions made in this one.

| # | Document | What it is |
| --- | --- | --- |
| 1 | **This brief** | Facts, exposure, issues, and the questions that need answers |
| 2 | [`compliance-gap-register.md`](compliance-gap-register.md) | Every open gap at build 33, with the evidence needed to close it |
| 3 | [`app-store-submission-pack.md`](app-store-submission-pack.md) | Every App Store Connect field and declaration, with draft text |
| 4 | [`trademark.md`](trademark.md) | The executed rebrand to Channel 3 and logo replacement; why the RomM permission request is now moot |
| 5 | [`eula.md`](eula.md), [`privacy-policy.md`](privacy-policy.md), [`source-and-licenses.md`](source-and-licenses.md), [`rights-holder-contact.md`](rights-holder-contact.md) | Draft user-facing legal documents |

Historical engineering analysis, preserved as evidence at its original build-11
state and **not** updated since July 17, 2026:

- [`../app-store-license-review.md`](../app-store-license-review.md) — per-component
  commercial matrix and pinned license links.
- [`../compiled-license-closure.md`](../compiled-license-closure.md) — observed nested
  compiler-input licenses per core.
- [`../app-store-release-gates.md`](../app-store-release-gates.md) — the original gate
  register.
- [`../license.md`](../license.md) — the living third-party ledger.

**Cost control.** The expensive questions are §5.1 (Apple terms vs. copyleft) and §5.2
(combined work). Those two answers determine whether the product ships as designed, is
cut down to two cores, or moves off the App Store. Everything else is cleanup that
follows from them.

---

## 2. What the product is

Channel 3 is a native Apple TV (tvOS) client — with a thin, currently minimal iOS/iPadOS
shell — for **RomM 5**, a self-hosted, open-source game-library manager. The user runs
their own RomM server. Channel 3 pairs with it, browses the library, and plays supported
titles on Apple TV through emulator cores compiled into the app.

**The developer supplies no game content of any kind.** No ROMs, no BIOS or firmware,
no decryption keys, no game data, no public catalogue, no index of where to obtain any
of those. The only content that ever reaches the app comes from the RomM server the
user configured and authenticated to.

### 2.1 Architecture facts that matter legally

- The app bundle contains the Swift application executable plus **24 emulator cores**,
  each built from pinned third-party source into its own signed dynamic framework with
  its own bundle identifier.
- Cores are reached exclusively through the **libretro C ABI** (`retro_*` entry points
  and callbacks) via a shared `EmulatorKit` host. Video frames, audio, input, paths,
  serialization, and lifecycle cross that boundary as data buffers and callbacks — not
  as a command line or a process boundary.
- The app loads only frameworks on a **compile-time allowlist**. There is no downloader,
  no updater, no writable executable directory, no arbitrary-path loader, no JIT
  entitlement, and no server-selected native code. Users cannot cause an arbitrary
  executable module to load, and neither can a ROM file or a server response.
- **No executable code is ever downloaded at runtime.** Every core ships inside the
  submitted, Apple-signed binary.
- Each core can be removed without changing the host ABI; the app then reports that
  platform unsupported. The app remains functional as a RomM library browser with zero
  cores present, but playback — the paid feature — exists only because of them.
- Third-party non-core dependency: the **Aptabase Swift SDK** (MIT), linked only into
  the tvOS application target, never into `EmulatorKit` or any core.

### 2.2 Data flows

| Flow | Destination | Notes |
| --- | --- | --- |
| Library metadata, cover art, ROM download | The user's own RomM server | Authenticated; developer has no access |
| Battery saves, save states, gameplay screenshots, play sessions | The user's own RomM server | Sync workflow; never touches developer infrastructure |
| Device pairing credentials | Device Keychain | Bearer token never reaches feature views |
| Anonymous usage events | **Aptabase Cloud (US)** — the developer's analytics processor | The only developer-controlled egress; see §5.8 |

### 2.3 Licensing posture

- Channel 3's own code: **AGPL-3.0-only** (root `LICENSE`).
- Bundled cores, by pinned upstream license: **GPL-2.0-only** (Gambatte, FCEUmm,
  Stella 2014, ProSystem), **GPL-2.0-or-later** (PUAE, Atari800, VICE x64sc, PrBoom,
  DOSBox Pure, PCSX-ReARMed, and the six Beetle/Mednafen cores), **GPL-3.0-only**
  (bsnes, Gearcoleco, Virtual Jaguar), **GPL-3.0-or-later** (BlastEm, Gearsystem,
  melonDS), **MPL-2.0** (mGBA), **zlib-style permissive** (Handy).
- Nested inside those cores: LGPL-2.1-or-later NTSC filters, BSD-3-Clause, MIT, MIT-0,
  zlib, ISC, and public-domain components, itemized in
  [`../compiled-license-closure.md`](../compiled-license-closure.md).
- Cores whose licenses **prohibit commercial use** were identified and removed:
  Snes9x, Genesis Plus GX, Opera (3DO), MAME 2003-Plus (Arcade), PicoDrive (Sega
  CD/32X). Those five platforms are deliberately unsupported. The express
  non-commercial problem is resolved; the copyleft problems are not.

### 2.4 Intended business model

**Paid up front, US $14.99**, one purchase covering iPhone, iPad, and Apple TV. No
subscription, no in-app purchase, no advertising, no data sale.

Charging is not itself the issue — every remaining license permits charging for copies.
The issue is what Apple's distribution terms do to the rights that must flow downstream
with those copies.

### 2.5 Ownership and provenance

Git history contains 83 commits under two author identities, **Brandon Price
`<brandon@price.consulting>`** (82) and **Brandon P. `<brandon@dacrib.net>`** (1). Both
are the same individual; there are no other contributors, no CLA, and no employer
claim. No third-party source headers were found in application, package, or script
paths. Substantial portions of the application code were produced with AI coding
assistance under the developer's direction — counsel should advise whether that affects
the ownership declaration contemplated in §5.9.

---

## 3. Live exposure: distribution has already happened

**This is the most urgent item in the package and postdates every other document in
the repository.**

The repository's own gates declare external TestFlight and App Store distribution
STOP-SHIP. The developer **knowingly overrode** that gate and distributed externally:

| Build | Distribution | Recorded at |
| --- | --- | --- |
| 27 | Internal + external TestFlight | `../current-status.md` |
| 28 | Internal + external TestFlight | `../current-status.md` |
| 29 | Internal + external TestFlight — group `external testers`, status "Testing", **7 invites** | `../current-status.md` |
| 33 | Internal + external TestFlight (current build) | `../current-status.md`, commit `2c2d89c` |

Concurrently, the source repository `github.com/brandon-dacrib/channel3` **is private**
(verified July 31, 2026), no public Corresponding Source exists for any of those
builds, no written source offer accompanied them, and no in-app notice surface exists.

Why this matters: external TestFlight testers are members of the public who are not the
developer's employees or agents. Conveying GPL- and AGPL-covered binaries to them is
distribution, which triggers the corresponding-source obligations of GPLv2 §3,
GPLv3 §6, and AGPLv3 §6 — **now**, not at App Store launch. Every existing project
document frames this as a future problem.

The developer is not asking counsel to characterize this away. The questions are:
what cure is required, how quickly, and what should be preserved (build-to-commit
mapping, recipient records, upload logs — all of which exist and are retained).

---

## 4. Distribution channel facts

Two Apple terms are load-bearing, both retrieved July 31, 2026.

**(a) The standard EULA restricts exactly what copyleft protects.** Apple's
[Licensed Application End User License Agreement](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)
grants the end user "a nontransferable license to use the Licensed Application on any
Apple-branded products that you own or control," and states: "You may not transfer,
redistribute or sublicense the Licensed Application."

It does contain an open-source carve-out — the restrictions on copying,
reverse-engineering, disassembly, deriving source, modifying, and creating derivative
works apply "except … to the extent as may be permitted by the licensing terms
governing use of any open-sourced components included with the Licensed Application."
**That carve-out is attached to the reverse-engineering and modification clause. It does
not appear to reach the separate transfer, redistribution, and sublicensing
prohibition** — which is precisely the right GPLv2 §6 and GPLv3/AGPLv3 §§7 and 10
forbid restricting.

**(b) A custom EULA cannot remove the restriction — Apple mandates it.** Apple's
[Minimum Terms of Developer's End-User License Agreement](https://www.apple.com/legal/internet-services/itunes/dev/minterms/)
(Exhibit D to Schedule 2, which a paid app must accept) requires:

> "The license granted to the End-User for the Licensed Application **must be limited to
> a non-transferable license** to use the Licensed Application on any Apple-branded
> Products that the End-User owns or controls and as permitted by the Usage Rules set
> forth in the Apple Media Services Terms and Conditions…"

This appears to close the most commonly proposed workaround. A custom EULA can add an
open-source carve-out and can subordinate itself to component licenses, but Apple's own
minimum terms require it to grant a **non-transferable** license. If that restriction is
a prohibited "further restriction," a custom EULA cannot cure it; only a direct
exception from each affected rightsholder, or a different distribution channel, can.

The FSF enforced GPLv2 against App Store distribution on this exact theory in 2010
(GNU Go). The developer has found no evidence that Apple's terms have since changed in
a way that resolves it.

---

## 5. Issues, in priority order

### 5.1 Apple's mandatory terms versus GPL/AGPL "further restrictions" — **blocking**

Do Apple's standard EULA, the mandated non-transferability in the Minimum Terms, the
Media Services Usage Rules, FairPlay/DRM, and platform code-signing together impose
restrictions that GPLv2 §6 ("You may not impose any further restrictions on the
recipients' exercise of the rights granted herein") or GPLv3/AGPLv3 §§7 and 10 prohibit?

If yes, distribution through the App Store requires an additional permission from every
GPL/AGPL rightsholder in the bundle — a set that includes decades of multi-author
emulator projects with no CLA and, in several cases, no reachable copyright holder.

### 5.2 Combined work or mere aggregation — **blocking**

If each core framework is an independent work merely aggregated with Channel 3, the
GPLv2-only cores need not be compatible with the AGPLv3 app. If the app and cores form
one combined work, GPL-2.0-only cannot be combined with GPLv3/AGPLv3 material.

Facts supporting **aggregation**: separate signed Mach-O frameworks with distinct
bundle identifiers; a published, general-purpose third-party ABI (libretro) that these
cores implement for many unrelated frontends; no core source compiled into the app
executable; any core removable without host changes; the app useful without cores.

Facts supporting **combined work**: the app is purpose-built to host these cores; they
ship in one signed `.app` under one purchase; communication is rich in-process callback
and shared-buffer traffic, not a command line; the frontend selects cores through its
own resolver; a compile-time allowlist means the set is fixed by the developer.

The developer has deliberately **not** encoded either conclusion in the notices or the
EULA, and asks counsel to decide.

### 5.3 GPLv3 §6 Installation Information — **blocking for the six GPLv3-family cores**

Is an Apple TV a "User Product"? If GPLv3 §6 applies to this conveyance, the recipient
is entitled to information sufficient to install modified versions. Apple's signing and
provisioning model means the developer cannot supply anything that lets a recipient run
a modified build on a retail Apple TV. Affected: bsnes, Gearcoleco, Virtual Jaguar,
BlastEm, Gearsystem, melonDS (plus the AGPLv3 app itself, and mGBA's MPL source offer
separately).

### 5.4 Corresponding Source: route and timing — **blocking, and already overdue**

Three candidate routes, with the decision left to counsel:

1. **Public repository + immutable per-build tags.** `Scripts/create-source-release.sh`
   already packages every tracked root and submodule file with pins and a hash manifest.
   Simplest to verify; exposes full development history.
2. **Per-build source archives only**, published at a stable no-login URL, repository
   remaining private. Satisfies the delivery duty; more manual per release.
3. **Written offer valid three years** (GPLv2 §3(b) style). Lowest publication effort,
   heaviest recordkeeping, and a narrower fit for GPLv3/AGPLv3 conveyances.

Note the AGPLv3 wrinkle: Channel 3 is a client, not a network service, so §13's
network-interaction clause is not obviously triggered — but counsel should confirm,
since the app talks to a RomM server that is itself AGPL software operated by the user.

### 5.5 Notice closure — **blocking, mechanical**

`Scripts/embed-license-notices.sh` copies every discoverable `LICENSE`, `COPYING`,
`NOTICE`, and `AUTHORS` file from the 24 source trees into `Legal/` in the app bundle.
Two defects:

- **Filename-based discovery misses notices embedded only in source files.** Confirmed
  examples: Gearsystem's compiled `miniz.c` carries an MIT notice for RAD Game Tools,
  Valve, Rich Geldreich, and Tenacious Software; bsnes's libco declares ISC terms in a
  source header. Both must be reproduced explicitly.
- **Nothing in the app displays `Legal/`.** No Swift source in `Channel3/` reads it. A
  tvOS user cannot open files inside an app bundle, so in practice recipients receive
  no license text at all — while Apple's Guideline 5.1.1(i) separately requires the
  privacy policy to be accessible *within* the app.

Also: **FCEUmm has no `LibretroCores/*-core.json` provenance manifest** while the other
23 cores do, so one bundled core is missing from the machine-readable inventory.

### 5.6 LGPL relinking

LGPL-2.1-or-later NTSC filters are statically incorporated into FCEUmm and Atari800
(and were in the removed Snes9x). Counsel should state what relinking mechanism or
object-file delivery §6 requires here, and whether Apple's platform restrictions defeat
it — the same structural problem as §5.3.

### 5.7 Trademark and brand — **blocking, independent of licensing**

AGPL permission on RomM's source and assets grants no trademark rights. The exposure is
broader than the icon:

| Use | Status |
| --- | --- |
| Product name "Channel 3" | Permission reported on Discord September 13; exact grant pending preservation |
| ~~RomM 5.0.0 isotipo as the app icon (SHA-256 `4de10bd…2032f`)~~ | **Removed September 14, 2026.** Replaced by original art generated by `Scripts/make-brand-art.swift`; no RomM-derived visual material ships |
| Bundle identifier `games.channel3.atv` | Reverse-DNS of `channel3.games`; **immutable once the App Store record ships** |
| Website `channel3.games` | Registered by the developer; contains the mark |

Both branches are drafted in [`trademark.md`](trademark.md). The bundle identifier
forces the decision **before** the App Store record is finalized.

### 5.8 Privacy and analytics — **blocking for submission**

The tvOS app has collected anonymous usage analytics through Aptabase since build ~15,
including in all four externally distributed builds. The implementation is genuinely
minimal and is enforced by tests (`Channel3Tests/AnalyticsPrivacyTests.swift`): five
event types, fixed-vocabulary properties, no identifiers, no URLs, no titles, no free
text. But:

- **No privacy policy exists.** Apple Guideline 5.1.1(i) requires one in App Store
  Connect metadata **and** accessible within the app. A draft is at
  [`privacy-policy.md`](privacy-policy.md); publication location is unresolved.
- **Analytics defaults ON with no consent prompt.** Guideline 5.1.1(ii): "Apps that
  collect user or usage data must secure user consent for the collection, **even if
  such data is considered to be anonymous**." An opt-out buried in Settings is arguably
  not consent. GDPR applies to EU testers already receiving these builds. Counsel should
  advise whether to add a first-run consent prompt or flip the default to off.

### 5.9 App-code ownership and dual licensing

If counsel recommends licensing the maintainer-owned application code separately for
App Store distribution while keeping it AGPL elsewhere, the ownership evidence in §2.5
needs to be converted into a signed declaration. This changes nothing about the cores.

---

## 6. Questions for counsel

**Tier 1 — determines whether the product ships at all**

1. Do Apple's mandatory terms (standard EULA non-transferability, the Minimum Terms
   requirement, Usage Rules, code signing) impose "further restrictions" prohibited by
   GPLv2 §6 or GPLv3/AGPLv3 §§7 and 10?
2. Given that Apple's Minimum Terms *require* a non-transferable license, is there any
   custom-EULA formulation that cures the conflict — or are direct rightsholder
   exceptions or a different channel the only routes?
3. On the ABI and packaging facts in §5.2, is each core framework mere aggregation or
   part of one combined work with the AGPLv3 application?
4. If aggregation: may GPL-2.0-only, GPL-3.0, AGPL-3.0, MPL-2.0, and permissive
   components coexist in one signed bundle without cross-licensing the host?

**Tier 2 — the live exposure**

5. Do the external TestFlight distributions of builds 27, 28, 29, and 33 from a private
   repository require cure now? What does adequate cure look like, on what timeline, and
   should distribution be suspended while it is prepared?
6. Which of the three Corresponding Source routes in §5.4 should be adopted, and what
   exactly must accompany each shipped build?
7. Is internal TestFlight limited to the developer's own account team a distribution
   event at all?
8. Is GPLv3 §6 Installation Information satisfiable for a retail Apple TV, and if not,
   what follows for the six GPLv3-family cores and the AGPLv3 app?

**Tier 3 — clearing submission**

9. Is the paid-$14.99 model compatible with everything above, and does pricing change
   any answer?
10. **Largely resolved by the September 14, 2026 rebrand to Channel 3**, which replaced the
    name, bundle identifier, and domain, and by the logo replacement the same day, which
    removed the isotipo. No RomM name or mark now ships. Is that sufficient to close the
    RomM trademark exposure entirely, such that the reported Discord permission need only
    be retained for the record? And separately: does adopting **"Channel 3"** without a
    trademark clearance search create its own exposure that should be resolved before the
    App Store record is created and freezes the name? See [`trademark.md`](trademark.md).
11. Does the analytics consent model in §5.8 satisfy Guideline 5.1.1(ii) and GDPR, or is
    an explicit opt-in required before further distribution?
12. Is the ownership evidence in §2.5 — including AI-assisted authorship — sufficient to
    support a separate App Store license for the application code?
13. Does Guideline 4.7 apply to ROM downloads from a user's own private server, and if
    Apple says yes, can 4.7.4's index-and-universal-links requirement be satisfied at
    all? See [`app-store-submission-pack.md`](app-store-submission-pack.md) §8.

---

## 7. Options and what each costs the product

| Option | What ships | Rightsholder surface | Product cost |
| --- | --- | --- | --- |
| **A. Permission path** | All 24 cores | Every GPL/AGPL author in 24 multi-author projects | Almost certainly unobtainable; years of effort, no clean failure mode |
| **B. Permissive-only** | **Handy (Atari Lynx) and mGBA (Game Boy Advance) only**, after their nested-dependency audits | Two projects, both cooperative licenses | Loses 22 of 24 platforms — Game Boy, NES, SNES, Genesis, PlayStation, DS, and all the rest. Guts the product |
| **C. Off-App-Store distribution** | All 24 cores | None beyond ordinary compliance | No App Store, no paid Apple purchase flow; the tvOS product effectively disappears, since tvOS has no sideloading |
| **D. Split** | Permissive cores on the App Store; full build elsewhere | Two projects for the store build | Two products to maintain; the store build is the weak one |
| **E. Streaming client** (added September 17, 2026) | A paid tvOS client with **no emulator in it**; emulation runs on the user's own server (RomM 5.1 "Emulator Streaming" containers or equivalent) and is streamed over WebRTC | None in the app; the server software is the user's own AGPL/GPL deployment | Depends on RomM (or our own containers) exposing the stream to non-browser clients — today it is browser-only with PS2/GameCube/Wii/Xbox and no N64; moves GPU/CPU load to the server; adds latency. The only option under which the Tier 1 questions do not arise for the app |

**Considered and rejected (September 17, 2026):** distributing non-commercial or
copyleft cores separately (hosted on a CDN, downloaded on demand, cached in
iCloud, source on GitHub) so that "the user pays for the app but not the cores".
It fails independently of licensing: tvOS refuses to `dlopen` code not signed
under the app's team, tvOS has no WebKit for a script-based alternative, and
Guideline 2.5.2 forbids downloading executable code that adds features (the
submission pack already declares that no such downloader exists). It would also
not cure a non-commercial clause, since the core would still be distributed by
us for use in a paid product. Recorded so it is not re-proposed.

The developer's preference is A, accepts that B may be the only lawful App Store route,
and needs counsel's read before spending further on either.

---

## 8. Evidence available on request

- Complete source tree, 24 pinned submodule commits, and build scripts;
  `Scripts/create-source-release.sh` produces a hashed exact-source archive for any tag.
- Per-core provenance manifests (`LibretroCores/*-core.json`, 23 of 24 — see §5.5).
- SHA-256 hashes of every reviewed top-level license file
  ([`../app-store-license-review.md`](../app-store-license-review.md) §"Hashes").
- Observed compiler-input license closure per core
  ([`../compiled-license-closure.md`](../compiled-license-closure.md)).
- Build-to-commit mapping, archive inventories, dSYM verification records, and App Store
  Connect upload records for every build ([`../current-status.md`](../current-status.md)).
- Analytics implementation and its enforcing tests (`Channel3/App/Analytics.swift`,
  `Channel3Tests/AnalyticsPrivacyTests.swift`, [`../analytics.md`](../analytics.md)).

**Apple sources cited in this package were retrieved July 31, 2026.** Apple's terms
change without notice; re-verify on submission day and retain a dated copy.
