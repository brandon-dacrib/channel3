# RomM brand: permission request and rebrand contingency

**Prepared:** July 31, 2026<br>
**Updated September 13, 2026:** the maintainer reports having RomM permission on
Discord. Preserve the message permalink and wording in the release records so
the grant's name, logo, domain, and distribution scope can be checked. The prior
assertion that no permission exists is superseded by this report. The underlying
message has not yet been supplied in this preparation session.

Copyright permission and trademark permission are different things. RomM's AGPL-3.0
license on its source and assets grants the right to copy and modify the *code and
files*; it grants no right to use the RomM **name** or **marks** to identify a different
product. Those need separate written permission.

---

## 1. The exposure is broader than the icon

| Use | Where | Reversible? |
| --- | --- | --- |
| Product name **romm5** | App name, display name (`Romm5TV/Info.plist`), store metadata, all documentation | Yes, before the store record ships |
| **RomM 5.0.0 isotipo** as the app icon | `Romm5TV/Assets.xcassets/RommIsotipo.imageset/romm-isotipo.png`, SHA-256 `4de10bdfff89ae38fdcc66d984733db2640f76877eb6f17511e8341a5cf2032f`, copied from the AGPL repo at tag `5.0.0` | Yes — replace the asset |
| Bundle identifier **`games.romm.romm5`** | `Romm5TV.xcodeproj`, `project-ios.yml`, test bundle IDs, controller preference keys (`games.romm.romm5.controller.*`) | **No — permanently fixed once the App Store record ships** |
| Domain **romm.games** | Website, support URL, privacy policy URL, marketing | Yes, at the cost of every published URL |
| Class names, module names, repository name | Throughout | Yes, mechanically |

**The bundle identifier is the forcing function.** Apple does not allow it to change
after a record is created; changing it means a new App Store record, a new product page,
and no upgrade path for existing users. The brand question must be settled **before**
the App Store record is finalized — which means before submission, not before release.

A second consideration for counsel: the developer registered `romm.games`, a domain
consisting of the mark plus a TLD. Whatever the copyright analysis, a domain and a
reverse-DNS bundle identifier built from someone else's mark read as claims of
affiliation. That cuts against the "independent client" disclaimer the product
otherwise makes carefully.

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

A grant is only useful if it covers everything the product actually does:

- use of "RomM" in the product name **romm5**, the subtitle, App Store metadata,
  screenshots, support materials, and the website;
- use of the RomM 5.0.0 isotipo as the application icon and in those materials;
- **the `games.romm.romm5` bundle identifier and the `romm.games` domain**;
- **commercial, paid distribution** through Apple's App Stores in all territories where
  Apple makes the app available;
- a statement of compatibility with RomM, alongside a clear disclaimer of independence.

A narrower grant — say, the icon but not the name, or non-commercial use only — does not
clear the product and should be treated as a refusal for planning purposes.

### 2.2 Request (ready to send once the blanks are filled)

> **Subject:** Permission request — independent Apple-platform RomM client (romm5)
>
> Hello RomM maintainers,
>
> I am developing an independent native client, currently called **romm5**, for people
> who run their own RomM server. It is not an official RomM application. It targets
> Apple TV, with iPhone and iPad to follow, and I plan to publish it on Apple's App
> Store as a **paid app at US $14.99** with no subscription, no advertising, and no
> in-app purchases. It includes no games, ROMs, BIOS files, keys, or public content
> catalogue — everything comes from the user's own server.
>
> I am asking for written permission from the appropriate rights holder to:
>
> - use "RomM" descriptively in the product name **romm5**, its subtitle, screenshots,
>   App Store metadata, support material, and website;
> - use the RomM 5.0.0 isotipo (`.github/resources/isotipo.png`) as the application
>   icon and within those materials;
> - use the bundle identifier `games.romm.romm5` and the domain `romm.games`;
> - distribute and market the client commercially through Apple's App Stores in all
>   territories where Apple makes it available; and
> - state compatibility with RomM while making clear that the client is independent and
>   is not sponsored, endorsed, maintained, or supported by the RomM project.
>
> Proposed attribution, shown in the app and on the store listing:
>
> > RomM and the RomM isotipo are used with permission from the RomM project. romm5 is
> > an independent third-party client and is not an official RomM application.
>
> Source and asset provenance are recorded exactly, including the RomM tag and the
> SHA-256 of the icon asset. I will follow any brand guidelines you provide and will not
> imply endorsement. If you would prefer that I not use the name or mark, please tell me
> and I will rename and replace the icon — I would rather know now than after launch.
>
> Please confirm whether the requested use is approved, note any conditions or required
> wording, and confirm that you are authorized to grant permission for both the name and
> the isotipo.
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
| Partial grant | Treat as a refusal for the unclear parts; rebrand those elements |
| Refusal | Execute Branch B |
| **No response within 30 days** | Execute Branch B. Silence is not permission, and the bundle identifier deadline does not wait |

---

## 3. Branch B — rebrand contingency

Assume the marks are unavailable. This branch must be **ready to execute**, not merely
contemplated, because the bundle identifier decision cannot be deferred.

### 3.1 Naming principles

A replacement name should describe what the app does without deriving from RomM's mark.
Compatibility can still be stated in the description as nominative fair use — "works
with your RomM 5 server" is a factual statement about interoperability, and is
categorically different from naming the product after the mark.

Avoid: anything containing "romm" or a near-miss ("Romme", "RommTV", "R0mm"); anything
containing a console manufacturer's mark; anything implying an official relationship.

Candidate directions (all require a clearance search before adoption):

| Direction | Examples | Note |
| --- | --- | --- |
| Shelf / library metaphor | Shelf, Backshelf, Cartridge Shelf | Descriptive, unrelated to any mark |
| Ten-foot / living room | Couch Console, Big Screen Library | Describes the tvOS product |
| Neutral coined word | — | Strongest trademark position; weakest immediate recognition |

**[ACTION]** Before adopting any name: search USPTO TESS and the App Store, check domain
availability, and confirm no App Store app uses a confusingly similar name in the same
category. Have counsel run the clearance — this is cheap compared to renaming twice.

### 3.2 Execution checklist

| Item | Change | Notes |
| --- | --- | --- |
| App icon | Replace the RomM isotipo with an original mark | Delete `RommIsotipo.imageset`; also remove the layered tvOS icon stack built on it |
| Bundle identifier | New reverse-DNS from a domain the developer owns outright | **Must precede the App Store record.** Also update the `.coretest` and test bundle IDs |
| Display name | `Romm5TV/Info.plist` `CFBundleDisplayName` | |
| Controller preference keys | `games.romm.romm5.controller.*` in `docs/controller-mapping-schema.md` | Needs a migration path for existing testers' settings |
| Domain | New domain; move support, privacy, and source URLs | Every published URL changes |
| Repository | Rename; update every documentation link | |
| Xcode targets, schemes, module names | `Romm5TV`, `Romm5iOS`, `Romm5Shared`, `Romm5Domain`, `Romm5API` | Mechanical but broad |
| Documentation and marketing copy | All of `docs/`, `README.md`, `romm5-Plan.md` | |
| Store metadata | Name, subtitle, keywords, description in [`app-store-submission-pack.md`](app-store-submission-pack.md) | |

**Cost estimate:** roughly a day of mechanical work plus icon design, **if** done before
the App Store record exists. Afterwards it means a new record, a new product page, lost
reviews and ranking, and no upgrade path for purchasers — an order of magnitude worse.

### 3.3 What stays either way

Even under a full rebrand, the app remains a RomM client and should say so factually:
"Requires a RomM 5 server that you operate." Retain the RomM attribution in
`THIRD_PARTY_NOTICES.md` for any RomM-derived material still in the product, and the
independence disclaimer in the store description.

---

## 4. Recommendation

Send the Branch A request **now**, with a 30-day deadline, and prepare Branch B in
parallel. The request costs an afternoon; discovering the answer after the App Store
record is created costs the product's identity. A refusal received early is a good
outcome — it is the expensive-to-reverse decisions that need the answer, and every one
of them is still open today.
