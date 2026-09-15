# Channel 3 legal package

**Assembled:** July 31, 2026, at tvOS build 33<br>
**Audience:** the maintainer's attorney, and the maintainer when preparing a submission<br>
**Nature:** written by the developer. Issue-spotting and fact assembly, **not legal
advice.**

This package exists because the project's earlier legal analysis was thorough but froze
at build 11 on July 17, 2026, and the product has moved 22 builds since — adding
analytics, save synchronization, and, most importantly, **actual distribution to
external testers** while the source repository is still private.

---

## Start here

| Read | Document | Why |
| --- | --- | --- |
| 1st | [`counsel-brief.md`](counsel-brief.md) | The master memo: product facts, live exposure, priority-ordered issues, and the 13 questions that need answers |
| 2nd | [`compliance-gap-register.md`](compliance-gap-register.md) | Every open gap at build 33, with severity, required evidence, and a remediation sequence |
| 3rd | [`app-store-submission-pack.md`](app-store-submission-pack.md) | Every App Store Connect field with draft-final text, privacy labels, export compliance, age rating, review notes, and a guideline-by-guideline mapping |
| 4th | [`trademark.md`](trademark.md) | The **executed** rebrand to Channel 3 and logo replacement — the RomM permission request is moot; the open item is clearing the name `Channel 3` itself |

Draft user-facing documents, all unpublished:

- [`privacy-policy.md`](privacy-policy.md) — required for App Store **and** external
  TestFlight; does not currently exist at any URL
- [`eula.md`](eula.md) — custom EULA with an open-source carve-out, plus why it cannot
  cure the core conflict
- [`source-and-licenses.md`](source-and-licenses.md) — the public source/notices page,
  the three delivery routes, and what the in-app legal surface must show
- [`rights-holder-contact.md`](rights-holder-contact.md) — reporting and response process

## The four findings that prompted this package

1. **The copyleft obligation is live.** Builds 27, 28, 29, and 33 were distributed to
   external TestFlight testers from a private repository, with no published source, no
   written offer, and no in-app notices. Every earlier document treats this as a future
   App Store problem.
2. **A custom EULA cannot cure the Apple/GPL conflict.** Apple's Minimum Terms
   *require* a custom EULA to grant a non-transferable license — the very restriction at
   issue. This narrows the options materially and was not established before.
3. **There is no in-app legal surface at all.** Licenses are copied into the app bundle
   where no user can reach them, which leaves both the copyleft notice duty and Apple's
   in-app privacy policy requirement unmet.
4. **Brand exposure included the bundle identifier**, which is permanently fixed once
   the App Store record ships — which made the RomM question time-critical rather than
   deferrable. **Largely resolved on September 14, 2026** by the rename from romm5 to
   **Channel 3**: the name, bundle identifier (`games.channel3.atv`), domain (`channel3.games`),
   repository, and module names no longer use RomM's mark. Three brand items remain —
   G19 (the app displaying RomM's isotipo as its logo) was closed the same day by
   replacing it with original generated art, so **no RomM-derived visual material
   remains**. Still open: "Channel 3" itself was never trademark-cleared (G20), and
   `channel3.games` is not yet registered (G21). See [`trademark.md`](trademark.md).

## Historical record — preserved, not current

These remain accurate as of **July 17, 2026, build 11**, and are the evidentiary base
this package builds on. They are not maintained against the current build.

- [`../app-store-license-review.md`](../app-store-license-review.md) — per-component
  commercial matrix with pinned license links and reviewed notice hashes
- [`../compiled-license-closure.md`](../compiled-license-closure.md) — observed nested
  compiler-input licenses, per core
- [`../app-store-release-gates.md`](../app-store-release-gates.md) — the original gate
  register, superseded by
  [`compliance-gap-register.md`](compliance-gap-register.md)
- [`../license.md`](../license.md) — the living third-party ledger; **still current** and
  still the file to update when a dependency changes

## Maintenance rules

- Update [`compliance-gap-register.md`](compliance-gap-register.md) in the same change
  that opens or closes a gap.
- [`privacy-policy.md`](privacy-policy.md), the nutrition labels in
  [`app-store-submission-pack.md`](app-store-submission-pack.md) §3,
  `Channel3/App/PrivacyInfo.xcprivacy`, and [`../analytics.md`](../analytics.md) must
  always agree. `Channel3Tests/AnalyticsPrivacyTests.swift` enforces the code side.
- Apple sources cited throughout were retrieved **July 31, 2026**. Apple changes its
  terms without notice — re-verify on submission day and retain a dated copy.
