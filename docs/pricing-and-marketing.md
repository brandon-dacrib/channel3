# Channel 3 Pricing and Go-to-Market Plan

- **Research snapshot:** July 15, 2026
- **Product:** Native iOS, iPadOS, and tvOS client for a user-owned RomM 5 server
- **Commercial assumption:** Channel 3 supplies no games, firmware, or hosted RomM service
- **Status:** Working recommendation; App Review and trademark questions must be cleared before promising public availability

> **Pricing entered in App Store Connect (September 16, 2026): US $9.99, paid up front.**
> The iOS/iPadOS target was dropped on September 14, so the universal-purchase premise
> behind the $14.99 figure below no longer holds; the tvOS-only client took the tier this
> document researched. The refund and pre-purchase support caveats still apply.
>
> **Earlier pricing decision (July 31, 2026): paid up front at US $14.99.** The maintainer chose
> a single up-front price over the free + $9.99 unlock recommended below, on fairness
> grounds. The trade-off the original recommendation was built around still applies and
> is worth managing rather than forgetting: a buyer cannot verify that their server,
> network, controller, and game files work before paying, so expect a higher refund rate
> and heavier pre-purchase support than a free-to-try model would produce. Mitigate with
> an explicit requirements list at the top of the App Store description (drafted in
> [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §2.1) and a
> compatibility page on the website. Everything below about audience, positioning, and
> launch sequencing is unaffected.

> **Commercial license gate (July 17, 2026): STOP SHIP.** Snes9x and Genesis Plus GX
> have been removed and replaced by GPL bsnes, BlastEm, and Gearsystem cores. The
> express non-commercial gate is resolved in source, but GPL/AGPL Apple EULA, Usage
> Rules, combined-work, exact-source, notice, and trademark issues remain. The price recommendation below is
> conditional on completing
> [`app-store-license-review.md`](app-store-license-review.md); publishing source alone
> does not clear the present binary.

## Executive recommendation

Launch Channel 3 as a **free native RomM library client** with a **$9.99 USD one-time “Channel 3 Play” non-consumable purchase**. The unlock should cover iPhone, iPad, and Apple TV through one universal purchase and include all playback, iOS/iPadOS persistent downloads, battery-save synchronization, and emulator systems added during the supported product lifetime. The message is:

> One purchase. No ads. No subscription. Your server, your library.

This is the best fit because generic emulation is already anchored at free to about $5, while Channel 3's paid value is the complete RomM workflow: simple device pairing, a native ten-foot Apple TV interface, play-on-demand, and saves that follow the user. A subscription is difficult to justify when the developer operates no ongoing cloud service, and a paid-up-front app prevents users from proving that their server, network, controller, and games are compatible.

The commercial plan is intentionally modest. RomM has a healthy enthusiast community, but GitHub interest is not the same as a large addressable market. Treat 1.0 as a sustainable enthusiast product, not a venture-scale launch. The first goal is 200 happy paying users and evidence that support load and App Review risk are manageable.

Do not charge until the playable release reliably delivers all three of these:

1. Native Apple TV playback with a controller.
2. Safe save synchronization with RomM.
3. At least one polished, well-supported emulator family.

The earlier library-only TestFlight beta should be free. Tell testers in advance that playback will become a paid lifetime unlock at public launch.

## Market reality and opening

RomM describes itself as a free, self-hosted, open-source ROM manager with no tracking or upsells. Its appeal is the combination of self-hosting, multi-user access, in-browser play, and companion apps. That culture makes privacy, transparent pricing, and respect for upstream especially important ([RomM introduction](https://docs.romm.app/)).

The official Apple-platform opening is specific rather than broad:

- RomM's first-party clients currently target Android, Linux handhelds, and Playnite on Windows; Apple platforms are not on the first-party list ([RomM first-party apps](https://docs.romm.app/latest/Integrations/Playnite-plugin/)).
- The ecosystem includes an active native `romm-ios-app` TestFlight beta that already browses, organizes, and downloads from RomM on iPhone/iPad. It is MIT-licensed and therefore a real free substitute, not merely an abandoned prototype ([romm-ios-app repository](https://github.com/ilyas-hallak/romm-ios-app)).
- The generic Apple emulator market is crowded, but Apple TV plus first-class RomM pairing and save continuity is still a differentiated bundle.

RomM's roughly five-figure GitHub star count is useful evidence of community interest, not an estimate of active servers or buyers ([official RomM repository](https://github.com/rommapp/romm)). The practical reachable market is the intersection of people who:

- already operate or are willing to operate RomM;
- own an iPhone, iPad, or Apple TV;
- want native playback rather than RomM's web player or manual file transfer; and
- are comfortable supplying lawfully obtained game and firmware files.

That is a small, technically capable, high-intent audience. Marketing should reach it directly rather than buy broad “retro gaming” traffic.

## Audience and positioning

### Primary audience

**RomM self-hosters with Apple TVs and Bluetooth controllers.** They have already solved library storage and metadata. Their unmet need is turning the television into a low-friction console without copying files around or leaving permanent ROM artifacts on tvOS.

Job to be done:

> When I sit down with a controller, let me choose a game from my RomM library, play it on Apple TV, and continue with the same save elsewhere without managing files.

### Secondary audience

**Apple-heavy households using one family RomM server.** The relevant benefits are a readable ten-foot UI, device-code pairing, permissions inherited from RomM, and predictable cleanup on shared Apple TVs.

### Tertiary audience

**Privacy-conscious iPhone/iPad retro players who may adopt RomM.** This audience is useful later, but acquiring it requires teaching self-hosting. It should not control the 1.0 onboarding or ad spend.

### Positioning statement

> Channel 3 is the native Apple companion for your RomM 5 server. Browse on iPhone, iPad, or Apple TV; press Play to fetch a game from your own library; and keep battery saves in sync—without ads, tracking, or a developer-hosted cloud.

### Claims to use and avoid

Use:

- “For your RomM 5 server.”
- “Access games you own and have added to your server.”
- “Native iPhone, iPad, and Apple TV experience.”
- “No games or firmware included.”
- “Third-party client for RomM,” unless upstream explicitly authorizes stronger wording.

Avoid:

- “Download free ROMs,” “all games,” or piracy-adjacent search terms.
- Console-maker logos, trade dress, or commercial game artwork in marketing assets without permission.
- “Official RomM app” unless the RomM project grants that status in writing.
- Claims of perfect compatibility, lossless save sync, or App Store approval before those facts are established.

## Competitor and substitute landscape

US App Store prices below are a July 15, 2026 snapshot and will change.

| Product | Current model | Strength relative to Channel 3 | Gap Channel 3 can own |
| --- | --- | --- | --- |
| RomM web UI | Free/open source | Already connected to the user's complete server; in-browser play | Native tvOS focus, controller-first navigation, native core performance, and session artifact cleanup |
| `romm-ios-app` | Open-source TestFlight beta | Native iOS library, downloads, and emulator work already exist | RomM 5-first contract, polished tvOS target, device-code pairing, and a defined commercial support promise |
| [Delta](https://apps.apple.com/us/app/delta-game-emulator/id1048524688) | Free; optional supporter IAPs at $10/$15/$30 | Excellent polish, strong brand, broad Nintendo-era support, no required server | No RomM-native Apple TV and server save workflow |
| [RetroArch](https://apps.apple.com/us/app/retroarch/id6499539433) | Free and ad-free | Very broad core/feature coverage; supports Apple TV | Complex frontend; no native RomM library/pairing experience |
| [PPSSPP](https://apps.apple.com/us/app/ppsspp-psp-emulator/id6496972903) | Free; $3.99 Gold IAP | Mature, focused, high compatibility | One system and no RomM-native workflow |
| [Gamma](https://apps.apple.com/us/app/gamma-ps-1-game-emulator/id6499106870) | Free; $4.99 ad-removal/Pro IAP | Polished import and cover-art flow; strong ratings | No RomM or Apple TV; ad model conflicts with privacy positioning |
| [Provenance](https://apps.apple.com/us/app/provenance-app/id1596862805) | Free; Plus IAPs listed at $3.99/$39.99/$99.99 | Broad system support and cross-device/cloud ambitions | Large binary and mixed UI/support reviews; no RomM-native source of truth |
| [Folium](https://apps.apple.com/us/app/folium/id6498623389) | $2.99 paid up front | Simple paid precedent for multi-system emulation | Buyers cannot evaluate first; current rating illustrates the cost of charging before compatibility and controls are polished |

The conclusion is not that Channel 3 must be cheaper than every emulator. It must make clear that the buyer is paying for the **RomM-to-Apple experience**, not for an emulator core or any game content.

## Pricing models considered

### 1. Paid up front: $6.99–$9.99

Advantages: simplest implementation and immediate revenue from every install.

Problems: users cannot validate private-server connectivity, certificates, RomM version, controller behavior, or ROM compatibility before paying. It also suppresses the library-only use case and makes every setup failure feel like a bad purchase.

**Decision: reject for 1.0.**

### 2. Free app plus one lifetime Play unlock: $9.99

Advantages: users can pair and see the product's quality before paying; StoreKit handles commerce; one price fits a self-hosted product with no recurring developer service; the free client remains useful and community-friendly.

Problems: a paywall and entitlement restoration add engineering work. Free emulators make the price comparison visible, so the paywall must demonstrate the RomM-specific benefits.

**Decision: recommended.**

### 3. Subscription: $1.99/month or $14.99/year

Advantages: recurring maintenance revenue and a natural way to fund ongoing new cores.

Problems: weak value justification without a hosted service, subscription fatigue, a poor fit with RomM's self-hosted culture, and aggressive free competitors. A subscription also creates ongoing entitlement and customer-support obligations.

**Decision: do not launch with a subscription. Reconsider only if Channel 3 later operates a real recurring service with material ongoing costs.**

### 4. Fully free with tips/sponsorship

Advantages: fastest community adoption and strongest alignment with open-source competitors.

Problems: unreliable funding for App Review work, multi-device testing, and long-term support.

**Decision: viable fallback if commercial naming/licensing becomes impractical, but not the base plan.**

## Recommended offer design

### Free library client

- Connect one RomM 5 server.
- Device-code/QR pairing.
- Browse home, platforms, collections, favorites, search, and details.
- Edit supported user properties when RomM permissions allow it.
- View support status for each ROM and run a controller-readiness check.
- Restore prior purchases and view a clear explanation of what Play unlocks.

### Channel 3 Play — $9.99 once

- Play every emulator system that the installed Channel 3 version supports.
- Apple TV play-on-demand and automatic ROM/preparation-artifact cleanup.
- Persistent user-managed downloads on iPhone/iPad.
- Battery-save synchronization and continue-playing workflow.
- Playback entitlement on iPhone, iPad, and Apple TV.
- All compatible systems added later; never sell individual cores or console packs.

Create iOS and tvOS under one App Store Connect record from the beginning. Apple says a universal purchase can make the app and IAP available across iOS and tvOS with one purchase, and warns that separately published records cannot later be merged ([Apple universal purchase guidance](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/)).

Use a non-consumable In-App Purchase. Unlocking digital app functionality must use Apple's purchase mechanism under App Review Guideline 3.1.1; do not direct users to Stripe, Patreon, or a web checkout from the app ([App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)). Enable Family Sharing if entitlement testing confirms it works cleanly across the supported platforms.

### Trial policy

The public 1.0 does not need a complicated free trial if TestFlight provides a meaningful compatibility beta. If purchase objections are dominated by compatibility after launch, add one clearly labeled 15-minute local compatibility session per installation. End it by pausing safely, preserving the save, and presenting the unlock; never interrupt with an irreversible loss of progress.

### Price validation rules

Keep $9.99 unchanged until there are at least 500 **qualified paywall views** from successfully paired users. Then:

- If paywall-to-purchase is below 10% and reviews cite price, test $7.99 for a defined 30-day period.
- If conversion exceeds 25%, refunds remain under 3%, and support demand is high, test $12.99 only after adding another meaningful system or feature.
- Do not discount in response to raw download volume; unpaired installs are not qualified demand.

Apple supports scheduled price changes and automatically generated equivalents across storefronts, so use the US price as the base and let Apple maintain local equivalents initially ([App Store Connect pricing](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price)).

### Unit economics

Enroll in the App Store Small Business Program if eligible. Apple currently charges $99 per membership year and lists a 15% commission for qualifying small developers, versus the standard 30% rate ([Apple Developer membership](https://developer.apple.com/programs/whats-included/), [Small Business Program](https://developer.apple.com/app-store/small-business-program/)).

At $9.99 and a 15% commission, estimated proceeds are about **$8.49 per purchase before taxes, refunds, and adjustments**:

| Lifetime unlocks | Customer spend | Approximate developer proceeds |
| ---: | ---: | ---: |
| 12 | $119.88 | $101.90 — roughly covers the annual developer membership |
| 100 | $999 | $849 |
| 250 | $2,497.50 | $2,123 |
| 500 | $4,995 | $4,246 |
| 1,000 | $9,990 | $8,492 |

These are arithmetic scenarios, not sales forecasts. They show why a low-infrastructure product can be sustainable as a serious side business while still being unlikely to fund a full-time team from the current RomM niche alone.

## Go-to-market plan

### Phase 0 — permission and policy gate

Complete before publishing a public brand or taking money:

1. Ask the RomM maintainers for written permission to use “RomM” in the product name, domain, icon, screenshots, and App Store keywords. Agree on “official” versus “third-party” language.
2. Complete an emulator-core and dependency license matrix, including commercial-distribution compatibility, source/notice duties, and trademark references.
3. Prepare an App Review memo explaining the private, user-owned RomM server model, how game files are supplied, which retro systems are emulated, how age restrictions work, and why no storefront or public ROM catalog exists.
4. Build a stable review server populated only with licensed homebrew/public-domain test software. Give App Review a test account, pairing instructions, controller-free navigation path, and a short review video.
5. Decide whether the app and its commercial features will be open source. State the relationship to upstream plainly.

**Gate:** do not announce a price or launch date until naming rights, core licensing, and a reviewable demo environment exist.

### Phase 1 — design-partner alpha

Recruit 25–40 people who already run RomM 5. Deliberately cover:

- home LAN, reverse proxy, and VPN/Tailscale access;
- valid public TLS and common self-hosted certificate failures;
- at least three Apple TV hardware generations in the supported range;
- PlayStation, Xbox, Nintendo, and MFi controllers;
- small and very large RomM libraries; and
- family/multi-user permission configurations.

Use direct invitations and a structured weekly survey. Do not spend on ads. The alpha succeeds when onboarding, playback, save sync, and tvOS cleanup meet the quality gates below.

### Phase 2 — community TestFlight

Expand to 100–250 qualified testers through:

1. RomM Discord, only with moderator approval.
2. A GitHub release and issue templates.
3. The RomM ecosystem/community-app listing after maintainers agree it is ready.
4. Carefully disclosed posts in self-hosting, Apple TV, and iOS emulation communities, following each community's self-promotion rules.

Segment TestFlight groups by iOS/iPadOS and tvOS so builds and test prompts can focus on each platform. Apple supports public links, device/OS criteria, feedback, and up to 10,000 external testers, far more than this product should need initially ([Apple TestFlight](https://developer.apple.com/testflight/)).

Give the most helpful beta testers a launch thank-you—credit in release notes, a small number of IAP promo codes if available, or direct recognition—but do not promise a free entitlement until App Store tooling and quantities are confirmed.

**Beta exit gates:**

- At least 50 testers successfully pair a real RomM 5 server.
- At least 30 complete playback on Apple TV.
- At least 200 total play sessions across supported devices.
- No known save-loss defect.
- Crash-free play sessions at or above 99.5% in the release candidate.
- Successful save flush/upload at or above 99% when the server is reachable.
- tvOS session artifacts cleaned after normal exit, failure, and cancellation in all release-candidate test cases.

### Phase 3 — App Store soft launch

Release quietly for 7–14 days before the main announcement. Invite the existing TestFlight cohort first and watch pairing failures, refunds, reviews, and support load. Keep a rollback-ready build and do not buy traffic during this period.

The product page should lead with Apple TV, because that is the strongest differentiator:

1. Apple TV library on a television.
2. QR/device-code pairing.
3. Press Play, download on demand, controller connected.
4. Continue on iPhone/iPad with synchronized save.
5. Privacy and ownership: no games included, no ads, user-owned server.

Use public-domain/homebrew games and original artwork in every screenshot and video. The subtitle and first description paragraph should say “RomM 5 client” and “requires your own RomM server” so unqualified users do not install and leave setup-related reviews.

### Phase 4 — coordinated launch

Once the soft launch is stable:

- Publish a 30–60 second pairing-to-play demo.
- Ask RomM maintainers to share or list the release if they are comfortable doing so.
- Post release notes to GitHub and the approved RomM Discord channel.
- Contact a small group of homelab, Apple TV, and retro-handheld creators with a concise review guide and promo code; never pay for undisclosed coverage.
- Publish setup pages targeting high-intent queries such as “RomM Apple TV client,” “play RomM on iPhone,” and “RomM save sync.”
- Answer every substantive early App Store review and support report promptly.

### Phase 5 — measured expansion

For the first 90 days, prioritize compatibility and retention over feature-count marketing. Each new system should launch with a compatibility page, a public-domain demonstration, and a focused TestFlight group.

Only after organic conversion is known, run one small Apple search-ad experiment capped at $100–$150 total. Use exact, high-intent terms around RomM and Apple TV. Stop if paid acquisition cost exceeds $6 per purchaser or if traffic is mostly people without a RomM server. Do not buy broad “ROM,” “free games,” or console-brand traffic.

## Channel priorities

| Priority | Channel | Why it fits | Cost posture |
| ---: | --- | --- | --- |
| 1 | RomM maintainers, ecosystem page, and Discord | Highest concentration of qualified server owners and strongest trust signal | Relationship work, not ad spend |
| 2 | TestFlight public link and GitHub | Reaches technically capable testers and creates an auditable feedback loop | Free beyond developer membership |
| 3 | Product website, setup docs, and search | Captures users actively looking for an Apple RomM client | Write in-house; use static hosting |
| 4 | Small creators in homelab/retro/Apple TV | A pairing-to-play video communicates the value better than text | Promo access first; paid sponsorship only after validation |
| 5 | Reddit/Lemmy/forums | Useful for launch and troubleshooting, but sensitive to promotion and piracy framing | Participate genuinely and follow community rules |
| 6 | Apple search ads | Can capture branded intent, but likely little query volume | One capped experiment after organic baseline |
| 7 | Broad social/display ads | Poor qualification and likely high support burden | Do not use at launch |

## Funnel, metrics, and decision thresholds

All percentages below are initial targets, not market benchmarks.

| Stage | Event | Initial target | Action if missed |
| --- | --- | ---: | --- |
| Acquisition | Product-page view to install | 20%+ on branded/high-intent traffic | Clarify server requirement and lead with Apple TV value |
| Qualification | Install to valid RomM 5 heartbeat | 50%+ | Diagnose unqualified traffic separately from connection defects |
| Activation | Pairing started to approved token | 70%+ | Simplify QR/code flow and improve reverse-proxy/TLS errors |
| Activation | Median install-to-library time | Under 5 minutes | Reduce steps and fetch the first shelf independently |
| Core value | Paired, supported user to first successful play within 7 days | 60%+ | Improve support labeling, controller setup, and download feedback |
| Monetization | Qualified paywall view to purchase | 15%+ | Interview non-buyers before changing price |
| Retention | Paid user active in week 4 | 40%+ | Prioritize reliable Continue Playing and save continuity |
| Quality | Crash-free play sessions | 99.5%+ | Freeze acquisition and fix stability |
| Trust | Reachable-server save sync success | 99%+ | Treat misses as release blockers; never hide failed sync |
| Commerce | Refund rate | Under 5% | Review compatibility promises, onboarding, and pricing |
| Support | Contacts per 100 activated users/month | Under 5 | Improve diagnostics and self-service setup docs |

Track cohorts by platform, app version, RomM minor version, and bundled libretro core. A global “play failed” rate is not actionable without those dimensions.

### Privacy-respecting measurement

Use App Store Connect sales, product-page, crash, and TestFlight feedback first. If in-app funnel telemetry is needed, make it first-party and explicitly disclosed. Collect only coarse events such as pairing completed, first library loaded, play started/succeeded, and save sync succeeded/failed.

Never send:

- server URLs, IP addresses, usernames, or tokens;
- ROM names, file names, hashes, cover art, or library counts that can identify a collection; or
- controller serial numbers or persistent cross-app identifiers.

Offer an obvious analytics choice and an exportable local diagnostic log. A privacy-sensitive niche will notice if the marketing promise and App Privacy label do not match implementation.

## Retention plan

Retention should come from removing recurring friction, not notifications or content marketing:

- Restore the exact library position and focused game after play.
- Make Continue Playing fast and accurate across Apple devices.
- Show save-sync status and recovery actions without exposing implementation jargon.
- Remember controller mappings per controller and platform.
- Publish a clear compatibility matrix instead of letting users repeatedly test unsupported games.
- Release small reliability updates on a predictable cadence.
- Maintain a public changelog and “known issues” page tied to RomM and OS versions.
- Ask for an App Store review only after a successful play-and-save cycle, never during pairing or immediately after purchase.

Avoid promotional push notifications in 1.0. The product has no new-content feed of its own, and unwanted notifications would weaken the privacy positioning.

## Budget-conscious startup execution

The founder's time and test hardware are the real costs. Excluding labor, hardware already owned, taxes, and optional legal counsel, a credible cash launch can stay around **$250–$600**:

| Item | Working budget | Notes |
| --- | ---: | --- |
| Apple Developer Program | $99/year | Required for TestFlight/App Store distribution |
| Static landing page/docs/uptime | $0–$100/year | Prefer existing domain and static hosting |
| Screenshots/video/icon | $0–$200 | Build in-house first; pay only for a visible quality gap |
| Public-domain/homebrew test content | $0–$50 | Use content with documented redistribution permission |
| Initial paid acquisition test | $0–$150 | Spend only after organic conversion and App Review stability |
| Contingency | $50–$100 | Support tooling, domain, or unexpected store assets |

Optional specialist review of trademark, emulator-core licenses, and the App Review 4.7 strategy may cost more than the entire operating budget. Request scoped quotes after completing the internal license matrix so paid counsel answers specific questions. Do not substitute this plan for legal advice.

Do not pay for:

- broad launch PR distribution;
- generic social followers or email lists;
- a custom analytics platform before the funnel needs it;
- paid creators before the product survives soft launch; or
- cloud storage/bandwidth for user games—the user's RomM server remains the source.

## App Store, emulator, and legal risks

### 1. Guideline 4.7 is the launch-critical uncertainty

Apple currently permits retro console and PC emulator apps to offer game downloads, but makes the app developer responsible for the downloaded software. Guideline 4.7 also includes privacy, objectionable-content controls, an index with universal links, metadata, and age-restriction requirements ([App Review Guidelines §4.7](https://developer.apple.com/app-store/review/guidelines/#third-party-software)).

A dynamic library on an arbitrary private RomM server does not map neatly to the universal-link and catalog rules. Existing emulators that import user files show that user-supplied ROMs can be accepted, but Channel 3's direct server download is a materially different review fact. Do not assume another emulator's approval guarantees Channel 3's approval.

Mitigation:

- Be fully transparent in review notes; do not disguise downloads as streaming or caching.
- Explain that the app has no public catalog, discovery feed, store, transactions, or developer-supplied commercial games.
- Support only named retro systems that have passed licensing and technical review.
- Provide game metadata/age handling from RomM where available, a declared-age mechanism, and a safe policy for unrated entries before submission.
- Keep the first submission narrow: one emulator family, private server, no public sharing/community features.
- Seek App Review guidance with a concrete build and memo; maintain a library-only release fallback if playback is rejected.

### 2. Copyright and piracy perception

Guideline 5.2 requires authorization for protected third-party material and rejects apps that facilitate unlawful file sharing ([App Review Guidelines §5.2](https://developer.apple.com/app-store/review/guidelines/#intellectual-property)). RomM libraries can contain copyrighted works, so copy, screenshots, support answers, and in-app empty states must consistently say that users provide lawfully obtained files.

Mitigation: distribute no games/BIOS, link to no ROM download sites, use licensed homebrew for demos, include a rights-holder contact process, and never inspect or upload library contents for marketing.

### 3. RomM name and affiliation

The working name “Channel 3” may imply official status. Open-source code licensing does not automatically grant trademark or branding rights.

Mitigation: obtain written permission, use a distinct icon and developer identity, and display “third-party client” unless formally adopted by the RomM project. Keep a rename option ready before App Store record creation.

### 4. Emulator core and dependency licensing

Every core has independent license, attribution, source-distribution, patent, and platform constraints. A commercially sold shell can still trigger copyleft obligations.

Mitigation: ship no core until its license row has an owner, exact version/commit, commercial conclusion, notice text, source-offer plan where required, and App Store compatibility sign-off. Price cannot be finalized independently of this audit.

### 5. Free competition and price anchoring

Users can play many of the same systems in Delta, RetroArch, PPSSPP, or Provenance for free. A single-system Channel 3 release can look expensive if the App Store page leads with emulation.

Mitigation: lead with RomM and Apple TV, keep browsing free, make saves and play-on-demand reliable, and sell one lifetime workflow unlock rather than core packs.

### 6. Small market and one-time revenue

One-time purchases decay after the highest-intent RomM users buy. New systems also increase support costs faster than they increase audience.

Mitigation: keep infrastructure near zero, add systems only when quality is supportable, and evaluate the product on contribution margin and maintenance time—not download vanity metrics.

### 7. Self-hosted networking becomes product support

Expired certificates, split DNS, reverse proxies, VPNs, server permissions, and RomM API changes will often be blamed on the app.

Mitigation: actionable connection diagnostics, a supported-networking matrix, exportable redacted logs, a pinned RomM compatibility policy, and a stable reviewer/demo server.

### 8. Save loss is a brand-ending failure

A user may interpret local success as durable even when upload failed, especially on tvOS where the ROM artifact is deliberately deleted.

Mitigation: preserve unsynced saves, show explicit durable/pending/failed states, retry safely, and make save-loss testing a release gate rather than a support issue.

## Open decisions

| Decision | Recommended default | Must be settled by |
| --- | --- | --- |
| RomM brand permission | Written “third-party client” permission; never assume “official” | Before public landing page or App Store record |
| App name if permission is unavailable | Choose a distinct brand with “for RomM” only where permitted | Before bundle/App Store metadata is locked |
| Source model | Keep shared client code open if feasible; document which commercial assets/features differ | Before accepting external contributions |
| Store structure | One universal iOS/tvOS app record and one non-consumable Play entitlement | Before uploading either platform to App Store Connect |
| Free/paid boundary | Browsing free; playback/download/save sync in Play | Before StoreKit UI implementation |
| Family Sharing | Enable if cross-platform entitlement tests pass | Before IAP submission |
| Intro price | No automatic discount; start at $9.99 | Before public 1.0 |
| Analytics | Apple reporting plus minimal disclosed first-party events; no library data | Before privacy manifest and App Privacy answers |
| Age handling | Declared-age gate plus metadata policy for unrated ROMs | Before external playable TestFlight review |
| Launch territories | Start with storefronts the team can support and legally assess; expand deliberately | Before App Store submission |
| Supported RomM range | RomM 5.x with a tested minimum and latest-patch statement | Before product-page copy |
| Support promise | Best-effort response within two business days; published compatibility matrix | Before charging |
| Refund/price review trigger | Review only after 500 qualified paywall views | Before launch dashboard is built |

## First 30 operating actions

1. Secure the RomM naming/relationship decision.
2. Finish the emulator-core license matrix and App Review memo.
3. Create the universal iOS/tvOS App Store record before either platform is separately published.
4. Publish a one-page waitlist with the server requirement and no copyrighted game art.
5. Recruit the first 25 design partners from the RomM community.
6. Instrument the activation funnel without collecting library or server identifiers.
7. Build the stable public-domain review server and record the reviewer walkthrough.
8. Run the library-only TestFlight and publish the future $9.99 Play pricing plainly.
9. Add Play only after controller, save, and cleanup quality gates pass.
10. Soft-launch, measure qualified conversion, and spend nothing on acquisition until review stability is proven.

## Bottom line

Channel 3 should not try to win “best emulator per dollar.” It should be the easiest and most trustworthy way for an existing RomM user to turn Apple devices—especially Apple TV—into one coherent play surface. A free library client plus a $9.99 lifetime universal Play unlock matches that value, keeps setup risk out of the purchase decision, and respects a self-hosted audience's dislike of ads and subscriptions.

The two conditions that can overturn this recommendation are external: inability to secure clean branding/core rights, or App Review applying Guideline 4.7 in a way that makes private-server ROM downloads impractical. Preserve a free library-only App Store release as the fallback while those questions are tested.
