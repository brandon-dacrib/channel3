# RomM brand: permission request and executed rebrand

**Prepared:** July 31, 2026<br>
**Updated September 13, 2026:** the maintainer reports having RomM permission on
Discord. Preserve the message permalink and wording in the release records so
the grant's name, logo, domain, and distribution scope can be checked. The prior
assertion that no permission exists is superseded by this report. The underlying
message has not yet been supplied in this preparation session.

> ## Status: Branch B (rebrand) was executed on September 14, 2026
>
> The product was renamed from **romm5** to **Bezel**. The name, domain, bundle
> identifier, repository, module names, and documentation no longer derive from
> RomM's mark, and the iOS/iPadOS target was dropped at the same time. See §3.2
> for what that closed and what it did not.
>
> **The icon exposure is unchanged and is now the whole of the remaining brand
> risk.** The app still ships RomM's 5.0.0 isotipo as its in-app logo
> (`Bezel/Assets.xcassets/RommIsotipo.imageset/romm-isotipo.png`, referenced from
> `LibraryView.swift` and `ServerConnectionView.swift`). A Bezel-branded app
> displaying RomM's mark as its own logo arguably reads *more* like a claim of
> affiliation than the old name did, because nothing else on screen explains why
> the mark is there. Guideline 5.2.1 still applies.
>
> Because the name no longer uses the mark, the Branch A request in §2 narrows to
> the **isotipo alone**. The 30-day bundle-identifier deadline that drove the
> original urgency is gone: `tv.bezel.atv` is derived from a domain the developer
> is registering and contains no third-party mark.

Copyright permission and trademark permission are different things. RomM's AGPL-3.0
license on its source and assets grants the right to copy and modify the *code and
files*; it grants no right to use the RomM **name** or **marks** to identify a different
product. Those need separate written permission.

---

## 1. The exposure is broader than the icon

The table below is the exposure as it stood under the old **romm5** name, with the
effect of the September 14, 2026 rebrand recorded against each row.

| Use | Where | Status after the rebrand |
| --- | --- | --- |
| Product name | Was `romm5`; now **Bezel** in the app name, display name (`Bezel/Info.plist`), store metadata, and all documentation | **Resolved** — the name no longer contains or evokes "RomM" |
| **RomM 5.0.0 isotipo** as the app logo | `Bezel/Assets.xcassets/RommIsotipo.imageset/romm-isotipo.png`, SHA-256 `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f`, copied from the AGPL repo at tag `5.0.0`; shown by `LibraryView.swift` and `ServerConnectionView.swift` | **OPEN — the only remaining brand exposure.** Needs an original mark |
| Bundle identifier | Was `games.romm.romm5`; now **`tv.bezel.atv`** in `Bezel.xcodeproj` and the test/coretest bundle IDs, plus controller preference keys (`tv.bezel.atv.controller.*`) | **Resolved** — no third-party mark. Still permanently fixed once the App Store record ships |
| Domain | Was `romm.games` (mark + TLD); now **bezel.tv** | **Resolved**, subject to the registration completing |
| Class names, module names, repository name | `Bezel`, `BezelShared`, `BezelDomain`, `BezelAPI`, `github.com/brandon-dacrib/bezel-tv` | **Resolved** |

**The bundle identifier is still a forcing function, for a different reason.** Apple does
not allow it to change after a record is created. `tv.bezel.atv` is now safe from the
trademark angle, but it is also final: the name **Bezel** itself must clear a trademark
search *before* the App Store record is created, because a second rename after that point
means a new record, a new product page, and no upgrade path for purchasers.

**`Bezel` has not been cleared.** It is a common English word and a common product/brand
term in consumer electronics and watchmaking, so a USPTO TESS and App Store search is
required before the record is created — see the §3.1 clearance action, which is still
open and now applies to the adopted name rather than to candidates.

Guideline 5.2.1 is the App Review face of this: "Don't use protected third-party
material such as trademarks… without permission, and don't include misleading, false, or
copycat representations, names, or metadata in your app bundle or developer name."

---

## 2. Branch A — permission request

RomM publishes no trademark policy that the developer could find. Its contribution
guidance directs significant project discussions to a GitHub issue and its Discord. The
request should go to the project maintainers through a channel that produces a written,
citable record, and should ask the responder to confirm their authority to grant it.

### 2.1 Scope that must be granted

**Narrowed by the rebrand.** The product name, bundle identifier, and domain no longer
use RomM's mark, so they are out of the request. What remains to be granted is:

- use of the RomM 5.0.0 isotipo as the application logo/icon and in store metadata,
  screenshots, support materials, and the website;
- **commercial, paid distribution** of an app carrying that isotipo through Apple's App
  Stores in all territories where Apple makes the app available;
- a statement of compatibility with RomM, alongside a clear disclaimer of independence.

A grant limited to non-commercial use does not clear the product and should be treated as
a refusal for planning purposes. Unlike the pre-rebrand position, a refusal here is now
**cheap**: it costs an icon, not the product's identity — see §3.2.

### 2.2 Request (ready to send once the blanks are filled)

> **Subject:** Permission request — RomM isotipo in an independent Apple TV client (Bezel)
>
> Hello RomM maintainers,
>
> I am developing an independent native Apple TV client called **Bezel** for people
> who run their own RomM server. It is not an official RomM application. I plan to
> publish it on Apple's App Store as a **paid app at US $14.99** with no subscription,
> no advertising, and no in-app purchases. It includes no games, ROMs, BIOS files, keys,
> or public content catalogue — everything comes from the user's own server.
>
> The product name, bundle identifier, and domain are my own and do not use the RomM
> name, so I am asking only about the logo. I am asking for written permission from the
> appropriate rights holder to:
>
> - use the RomM 5.0.0 isotipo (`.github/resources/isotipo.png`) as the application
>   logo and within store metadata, screenshots, support material, and the website;
> - distribute and market the client commercially, carrying that isotipo, through
>   Apple's App Stores in all territories where Apple makes it available; and
> - state compatibility with RomM while making clear that the client is independent and
>   is not sponsored, endorsed, maintained, or supported by the RomM project.
>
> Proposed attribution, shown in the app and on the store listing:
>
> > RomM and the RomM isotipo are used with permission from the RomM project. Bezel is
> > an independent third-party client and is not an official RomM application.
>
> Source and asset provenance are recorded exactly, including the RomM tag and the
> SHA-256 of the icon asset. I will follow any brand guidelines you provide and will not
> imply endorsement. If you would prefer that I not use the mark, please tell me and I
> will replace the logo with an original one — I would rather know now than after launch.
>
> Please confirm whether the requested use is approved, note any conditions or required
> wording, and confirm that you are authorized to grant permission for the isotipo.
>
> Product / legal entity: **[NAME]**<br>
> Developer contact: Brandon Price, **[EMAIL]**<br>
> Repository: **[PUBLIC URL — currently private]**<br>
> App preview: **[URL]**<br>
> Requested effective date: **[DATE]**
>
> Thank you for RomM — this client exists because the server is good.
>
> Brandon Price

### 2.3 Handling the response

| Outcome | Action |
| --- | --- |
| Written grant covering §2.1 | Store it with the release record; add the attribution to the app, store listing, and website; proceed |
| Grant with conditions | Send to counsel before relying on it; conditions about endorsement wording are usually easy, conditions about commercial use may not be |
| Partial grant | Treat as a refusal for the unclear parts; replace the logo |
| Refusal | Replace the isotipo with an original mark (§3.2, remaining work) |
| **No response within 30 days** | Replace the isotipo. Silence is not permission — but note this no longer blocks the bundle identifier, so shipping an original logo by default is the cheaper path |

---

## 3. Branch B — rebrand (executed September 14, 2026)

This branch is no longer a contingency. It was executed: the product is **Bezel**, the
repository is `bezel-tv`, the bundle identifier is `tv.bezel.atv`, and the domain is
`bezel.tv`. What follows records the naming rationale, then the checklist with each item's
actual state.

### 3.1 Naming principles

A replacement name should describe what the app does without deriving from RomM's mark.
Compatibility can still be stated in the description as nominative fair use — "works
with your RomM 5 server" is a factual statement about interoperability, and is
categorically different from naming the product after the mark.

Avoid: anything containing "romm" or a near-miss ("Romme", "RommTV", "R0mm"); anything
containing a console manufacturer's mark; anything implying an official relationship.

**The adopted name is Bezel** — a hardware/display term, unrelated to RomM's mark, and
descriptive of a screen-first living-room product. It satisfies the principles above: it
contains no "romm" string or near-miss, no manufacturer's mark, and implies no official
relationship.

**[ACTION — STILL OPEN, now higher priority]** The clearance search was written as a
precondition for adopting a name, and the name has been adopted without it. Before the
App Store record is created: search USPTO TESS and the App Store for **Bezel**, check for
a confusingly similar app in the same category, and have counsel run the clearance.
"Bezel" is a common English word and a common term of art in consumer electronics and
watchmaking, which cuts both ways — it is weakly distinctive as a mark of the developer's
own, and it may already be in use by others. The bundle identifier and the store record
both freeze around this name, so a collision found later is expensive.

### 3.2 Execution checklist

| Item | Change | State |
| --- | --- | --- |
| **App logo/icon** | Replace the RomM isotipo with an original mark | **OPEN.** `Bezel/Assets.xcassets/RommIsotipo.imageset` still ships and is still displayed by `LibraryView.swift` and `ServerConnectionView.swift`; the layered tvOS icon stack built on it also stands. Needs icon design — the one item the rename did not touch |
| Bundle identifier | `games.romm.romm5` → `tv.bezel.atv`, plus `.tests`, `.uitests`, and `.coretest` | **Done.** Still must precede the App Store record, which has not been created for this identifier |
| Display name | `Bezel/Info.plist` `CFBundleDisplayName` = `Bezel` | **Done** |
| Controller preference keys | `games.romm.romm5.controller.*` → `tv.bezel.atv.controller.*` | **Done.** No migration is possible: the new bundle identifier gets its own container, so current testers' saved mappings, shortcuts, and bindings are not reachable from a Bezel build and fall back to defaults |
| Keychain service | `net.dacrib.romm5` → `tv.bezel.atv` | **Done.** Paired testers must re-pair. As above, this follows from the new bundle identifier rather than from the key rename — the old container's device token cannot be read by the new app at all |
| Domain | `romm.games` → `bezel.tv` across support, privacy, and source URLs | **Done in docs; registration pending** (maintainer reports purchase due September 15, 2026). Every `support@bezel.tv` and `https://bezel.tv/...` URL in the legal package is a dead reference until it completes |
| Repository | `brandon-dacrib/romm5` → `brandon-dacrib/bezel-tv`; documentation links updated | **Done** |
| Xcode targets, schemes, module names | `Bezel`, `BezelShared`, `BezelDomain`, `BezelAPI`; the iOS target was removed rather than renamed | **Done** |
| Documentation and marketing copy | All of `docs/`, `README.md`, `bezel-Plan.md` | **Done** |
| Store metadata | Name, subtitle, keywords, description in [`app-store-submission-pack.md`](app-store-submission-pack.md) | **Done in the pack; not yet entered in App Store Connect** |
| App Store Connect record | A new app record is required — `tv.bezel.atv` cannot be applied to the existing `games.romm.romm5` record | **OPEN.** Build 37 and its internal/external TestFlight history stay with the old record and do not carry over |

**Actual cost:** the mechanical rename was well under the estimated day and the exposure it
closed was the expensive-to-reverse kind. What remains is icon design, the `Bezel`
clearance search (§3.1), and a new App Store Connect record. Current testers re-pairing
once is unavoidable, not a gap to be closed: the new bundle identifier means a new app,
and the old container is unreadable from it.

### 3.3 What stays either way

Even under a full rebrand, the app remains a RomM client and should say so factually:
"Requires a RomM 5 server that you operate." Retain the RomM attribution in
`THIRD_PARTY_NOTICES.md` for any RomM-derived material still in the product, and the
independence disclaimer in the store description.

---

## 4. Recommendation

Superseded by the rebrand. The expensive-to-reverse decisions the original
recommendation was worried about — name, bundle identifier, domain — are now settled in
the developer's own brand and no longer depend on RomM's answer.

The remaining question is small and should be decided on its own merits: either send the
narrowed §2.2 request for the isotipo, or simply commission an original logo and drop the
request. **Commissioning the logo is the better default.** It costs one design task,
removes the last brand dependency, and does not need anyone's permission or a 30-day
wait; an app named Bezel has no reason to wear RomM's mark, and continuing to do so
undercuts the independence disclaimer the product otherwise makes carefully.

Then close the two items that the rename created or left open: the `Bezel` trademark
clearance search (§3.1) and the new App Store Connect record (§3.2).
