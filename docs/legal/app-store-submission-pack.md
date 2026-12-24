# App Store submission pack — Channel 3

**Prepared:** July 31, 2026<br>
**Target:** tvOS 18+ Apple TV app, with an iOS/iPadOS shell target not yet
feature-complete<br>
**Model:** paid up front, **US $9.99**, tvOS only (the iOS/iPadOS target was dropped
September 14, 2026)<br>
**Status:** **rejected by App Review on September 21, 2026** (submission
`068ea28f-0d25-4125-9dea-95b65c3f07ec`, reviewed on Apple TV, tvOS 26.6): Guideline
5.2.5 for the subtitle's "Apple TV" wording, and Guideline 2.1(a) because a game's
download progress bar sat still for the reviewer. **Resubmitted September 25, 2026
at 17:22 EDT as 1.0 (52)** — "Waiting for Review"; `current-status.md` (September 25
entries) records the diagnosis, the fixes, and the App Store Connect steps. Every
field below is entered on app `6812823444`. The release gates in
[`counsel-brief.md`](counsel-brief.md) and
[`compliance-gap-register.md`](compliance-gap-register.md) remain open; the maintainer
directed that submission proceed regardless.

Every App Store Connect field is listed below with draft-final text or an explicit
**[DECISION NEEDED]** marker. Nothing is silently omitted. All Apple sources were
retrieved **July 31, 2026** and must be re-verified on submission day.

---

## 1. App record basics

| Field | Value | Notes |
| --- | --- | --- |
| App Name (30 char max) | `Channel 3 for RomM` | 18 characters. **Record created September 16, 2026** (App Store Connect app `6812823444`). The bare `Channel 3` was rejected on create — *"The app name you entered is already being used"* — and the maintainer chose `Channel 3 for RomM`. **This puts the RomM mark in the app name, which the positioning note below and Guideline 5.2.1 advise against;** counsel should review it before external TestFlight or App Store submission. The name stays editable on each new version until review, unlike the bundle ID. The on-device display name is still `Channel 3`. Clearance status in [`trademark.md`](trademark.md) §3.1 |
| Subtitle (30 char max) | `Your RomM library on TV` | 23 characters. **Changed September 25, 2026** after App Review rejected 1.0 (44) under Guideline 5.2.5 for "terms for Apple TV in the app subtitle"; the previous `Your RomM library on Apple TV` (29) is gone from App Store Connect. Apple's product names now stay out of the name, subtitle, keywords, and description: the description's two "your Apple TV" sentences were reworded the same day (not cited by Apple, changed at the maintainer's request). "RomM" here is nominative fair use — a factual statement of what the app connects to, which is exactly the use the rebrand preserved |
| Bundle ID | `games.channel3.atv` | **Now permanent:** the App ID was registered and the record created on September 16, 2026. Reverse-DNS of `channel3.games`, which is **not registered yet** (G21) |
| SKU | `CHANNEL3-TVOS-001` | Internal only, never shown |
| Primary language | English (U.S.) | |
| Primary category | Entertainment | See §1.1 |
| Secondary category | Utilities | |
| Price | **US $9.99** base price, comparable tiers in 174 other storefronts | **Set September 16, 2026.** Paid up front; no IAP, no subscription. The $14.99 decision of July 31 was for a universal iOS + tvOS app; with iOS dropped the tvOS-only client takes the tier `../pricing-and-marketing.md` researched |
| Availability | All 175 countries or regions, available on release, no pre-order | **Set September 16, 2026.** No territory exclusions were made |
| Family Sharing | Enable | Permitted by Apple's Minimum Terms, which carve out Family Sharing from non-transferability. Not surfaced as a separate control in the September 16 pricing flow; verify on the live listing |
| Pre-orders | No | |
| Copyright field | `© 2026 Brandon Price` | |

### 1.1 Category choice

Entertainment rather than Games. The app is a library client and player for content the
user already owns; it ships no games. Games categorization invites comparison to game
products and to age-rating questions the app cannot answer about content it never sees.
**[DECISION NEEDED]** if counsel or App Review prefers Games.

---

## 2. Metadata text

### 2.1 Description (4,000 character limit — draft below is ~1,450)

Plain text only. Apple does not render markup. Do not paste dependency URLs; link one
consolidated notices page.

```text
Your collection, on the big screen.

Channel 3 is the living-room front end for the RomM server you already run. Pair once with a short code or a QR scan, pick up a controller, and your whole library is sitting there on the television — artwork, collections and all.

BUILT FOR THE TEN-FOOT VIEW
• Home, Platforms, Collections and Search, laid out for a couch and a remote
• Continue Playing, Recently Added and Favorites, driven by your own RomM data
• Cover art and platform artwork loaded from your server

PICK UP WHERE YOU LEFT OFF
• Battery saves sync back to RomM, so progress follows you between devices
• Save states, captured with a screenshot so you can find the right one
• Play history written back to your library

NOTHING LEFT BEHIND
Games are fetched for the session and cleaned up when you are done. Channel 3 does not quietly fill your device with copies of your library.

WHAT YOU NEED
• A RomM 5 server that you run and can reach
• Game files you are entitled to use, already in your library
• A game controller (MFi, PlayStation or Xbox) — required to play; the Siri Remote browses the library and pauses
• Any firmware a given system requires, supplied by you

Channel 3 contains no games, ROMs, firmware, encryption keys, or catalog of any kind, and it cannot browse any library but your own. Compatibility varies by system, title, controller, device and server configuration.

This is an independent client. It is not an official RomM application and is not sponsored or endorsed by the RomM project. RomM and the names of emulated systems belong to their respective owners.

Source code, licenses and third-party notices:
[IMMUTABLE PUBLIC RELEASE URL — REQUIRED BEFORE SUBMISSION]
```

**Why it is written this way.** Only the first two or three lines appear before
the "more" fold, so they carry the whole marketing load — which is why the
description now opens on a benefit rather than on the previous definitional
"Channel 3 is an independent native client for a RomM 5 server that you operate."
The compliance language is all still present and unchanged in substance; it has
simply moved below the features, where it informs rather than greets. RomM is
named descriptively throughout. It was meant to stay out of the app name, which is
nominative fair use and carries none of the Guideline 5.2.1 exposure that putting
the mark in the name would — but `Channel 3` was taken in App Store Connect, and the
record was created as `Channel 3 for RomM` (see §1). With RomM now in both the name
and the subtitle, revisit the subtitle before submission.

**Counts verified September 16, 2026:** description 1,620/4,000, promotional text
122/170, subtitle 29/30 (23/30 since the September 25, 2026 change), app name 9/30 (now 18/30 as `Channel 3 for RomM`), keywords 90/100.

**Claims deliberately excluded** until a cleared binary verifies them: a specific count
of supported systems (the number changes with clearance), persistent iOS downloads,
universal purchase behavior, any performance claim, and any statement that a particular
game works.

**Character counts verified September 15, 2026** against Apple's limits: App Name 9/30,
Subtitle 29/30 (23/30 since September 25, 2026), Promotional text 135/170, Keywords 90/100.

**Entered in App Store Connect September 16, 2026** (tvOS 1.0 version, saved and
re-read): this description, the promotional text, keywords, support and marketing URLs,
and copyright `2026 Brandon Price`. **One change from the draft above:** the repository is
private and no public source release exists, so the last line went in as *"Licenses and
third-party notices are available in the app under Privacy & Legal."* Put the
public release URL back once it exists. Subtitle and categories (Entertainment,
Utilities) are set in App Information.

### 2.2 Promotional text (170 char max, editable without a new build)

```text
Your whole RomM library on the television. Pair with a code, pick up a controller, and pick up exactly where you left off.
```

### 2.3 Keywords (100 char max, comma-separated, no spaces)

```text
romm,library,retro,console,selfhosted,homelab,server,controller,gamepad,saves,client,media
```

Deliberately excludes: every console trademark, every "ROM download"-adjacent term, and
competitor names. Trademarked system names in keywords are a Guideline 5.2.1 exposure
and offer little search value here.

### 2.4 URLs

| Field | Value | Status |
| --- | --- | --- |
| Support URL | `https://channel3.games/support/` | **Required.** Returns 200 as of September 16, 2026, and is set on the tvOS 1.0 version |
| Marketing URL | `https://channel3.games` | Optional |
| **TestFlight public link** | `https://testflight.apple.com/join/BJQVZdAJ` | Live on the channel3.games hero since September 16, 2026. Found at TestFlight → external group → Public Link |
| Privacy Policy URL | `https://channel3.games/privacy` | **Required.** Returns 200 as of September 16, 2026, and is set in TestFlight Test Information |
| EULA | See §7 | |

### 2.5 Screenshots and app previews — a Guideline 5.2.1 exposure

tvOS requires at least one 1920×1080 or 3840×2160 screenshot.

**Screenshots must not show commercial game content.** A screenshot containing another
publisher's game footage, box art, or title screen is unlicensed use of protected
third-party material in app metadata, which is exactly what 5.2.1 prohibits — and it is
the most visible artifact a reviewer sees.

Rules for capture:
- Library screens: use a RomM library populated **only** with public-domain or
  explicitly redistributable homebrew titles, with the provenance of each recorded.
- Gameplay screens: homebrew only, with the author's permission retained in writing.
- Never show a real cover-art grid of commercial titles.
- The same rule applies to the App Preview video and to any marketing material.

**[ACTION]** Assemble and document the screenshot content set; retain the permission
evidence alongside the submission record.

**Uploaded September 16, 2026:** four 3840×2160 Apple TV screenshots (Home, Pairing,
Connection, Platforms). They were captured from build 38's source by
`channel3-website/tools/make_screenshots.sh` against its mock RomM server, whose covers
are generated fictional homebrew titles (*Astro Courier*, *Circuit Sprint GP*, …). There is
no commercial game content, so there is no third-party permission to retain. Recapture
with that script, and pass `CHANNEL3_DERIVED_DATA` outside the synced repo.

**September 17, 2026 — decision: keep these for 1.0, replace them in 1.0.1.** Screenshots
are locked while a version is "Waiting for Review" (verified on the version page and in
Media Manager: no upload or delete controls). Changing them now would mean "remove from
review" and resubmitting, which keeps the build and metadata but restarts the queue
clock; after approval they can only change with a new version anyway. So the recapture
against the real review server (`channel3-review.longhair-tet.ts.net`, 167 homebrew
titles with ScreenScraper art) is a 1.0.1 task, not a 1.0 blocker.

---

## 3. App Privacy — nutrition labels

Derived from [`../analytics.md`](../analytics.md) and
`Channel3/App/PrivacyInfo.xcprivacy`, and enforced by
`Channel3Tests/AnalyticsPrivacyTests.swift`. The three must always agree; changing one
without the others is a compliance defect.

### 3.1 Answers to give

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | **Yes** |
| Data types collected | **Product Interaction** (Usage Data); **Other Diagnostic Data** (Diagnostics) |
| Linked to the user's identity? | **No** — no account, no user ID, no device identifier, no IP retention |
| Used for tracking? | **No** — no IDFA, no data broker, no third-party data joining, no ATT prompt needed |
| Purpose | **Analytics** only |
| Third-party partners | **Aptabase** (Cloud, US region) |

### 3.2 Per-event justification

| Event | Property | Nutrition-label type |
| --- | --- | --- |
| `app_launched` | none | Product Interaction |
| `core_launched` | `core` (fixed slug) | Product Interaction |
| `gameplay_started` | `core` (fixed slug) | Product Interaction |
| `server_discovery` | `result` = `found` \| `not_found` | Product Interaction |
| `device_pairing` | `result` = `approved` \| `denied` \| `expired` \| `failed` | Product Interaction |
| `core_error` | `reason` (one of `unsupported_platform`, `core_not_bundled`, `session_start_failed`, `rom_unavailable`, `requires_bios`), optional `core`, optional generic `platform` slug | Other Diagnostic Data |

Aptabase additionally attaches OS name/version, app version and build, device model,
locale, a debug/release flag, and a **rotating** session id that resets after an hour of
inactivity. None of these is a persistent identifier.

**Never transmitted, and with no code path to transmit:** server addresses or
hostnames, credentials or bearer tokens, pairing identifiers, usernames, library
contents, **game titles**, ROM names or paths, save data, save states, IDFA, any
persistent device identifier, or any free-form text.

### 3.3 Why "collected" and not "optional disclosure"

Apple's optional-disclosure exemption requires *all four* of: no tracking use; no
advertising or marketing use; infrequent collection that is not part of core
functionality; and affirmative per-instance user choice. Channel 3's analytics are ongoing
and automatic, so the exemption does not apply and the data **must** be disclosed. It is.

### 3.4 Open consent problem — resolve before submission

Guideline 5.1.1(ii): "Apps that collect user or usage data must secure user consent for
the collection, **even if such data is considered to be anonymous** at the time of or
immediately following collection."

**Resolved in code (build 35, September 12, 2026): option (b).** Sharing defaults
**off**, upgrades do not inherit an earlier default-on state, and the toggle at
Settings → Privacy is the only way to enable it. The App Privacy labels published on
September 16, 2026 declare the two data types as collected, not linked, not used for
tracking, purpose Analytics only, with Aptabase as the partner.

### 3.5 Account deletion

Guideline 5.1.1(v) requires in-app account deletion for apps that support account
creation. Channel 3 creates **no developer-side account**; pairing authenticates to the
user's own RomM server, and credentials live only in the device Keychain. The app should
still offer an in-app "Unpair this device" action that clears the Keychain entry.
Confirm one exists before submission and state this in the review notes.

---

## 4. Content rights and third-party content

| Question | Answer |
| --- | --- |
| Does your app contain, show, or access third-party content? | **Yes** — entered September 16, 2026 as "Yes, it contains, shows, or accesses third-party content, and I have the necessary rights" (the only affirmative wording Apple offers) |
| Do you have the rights to that content? | The app accesses content supplied by the user's own server; the developer supplies none and claims no rights in it |

Draft answer for the free-text field:

```text
Channel 3 ships no third-party media. It displays and plays files that the user has stored on a RomM server they operate and authenticate to; the developer has no access to any user's server or library. The app includes emulator cores built from open-source projects, each used under its own license, with notices and exact source provenance published at [RELEASE URL]. The app includes no games, ROMs, BIOS or firmware images, decryption keys, or catalog of where to obtain them.
```

---

## 5. Export compliance

| Field | Value |
| --- | --- |
| `Channel3/Info.plist` | `ITSAppUsesNonExemptEncryption = false` (line 13) |
| ASC question | "Does your app use encryption?" → **No** (exempt) |

**Rationale to retain with the submission record:** the app's only cryptography is
provided by the operating system — TLS through `URLSession` for RomM server
communication, and Keychain for device credential storage. Apple's guidance is that
"the use of encryption that's built into the operating system — for example, when your
app makes HTTPS connections using `URLSession` — is exempt from export documentation
upload requirements, whereas the use of proprietary encryption is not."

**What would invalidate this answer:** adding any proprietary or non-standard
cryptographic algorithm; adding encryption of save data at rest with a
developer-implemented cipher; or a bundled core beginning to implement a
non-standard cipher for content decryption. Note that CRC and hashing used for archive
integrity and save-sync comparison are **not** encryption. Re-check whenever a core is
added or updated.

**France:** the ASC flow asks separately about French availability. French controls
target secure storage, secure communications, and anti-virus applications. Channel 3 is
none of these and uses only OS-provided TLS. **[VERIFY]** the current ASC prompt at
submission; the developer remains liable for an inaccurate exemption claim.

---

## 6. Age rating

Apple's questionnaire asks about the app's *own* content. Channel 3 contains no game content
whatsoever, which makes most questions answerable as "None."

| Question area | Answer | Rationale |
| --- | --- | --- |
| Violence (cartoon, realistic, prolonged graphic) | None | The app ships no content |
| Sexual content, nudity | None | |
| Profanity, crude humor | None | |
| Alcohol, tobacco, drug use | None | |
| Horror/fear themes | None | |
| Simulated gambling, contests | None | |
| Medical/treatment information | None | |
| Unrestricted web access | **No** | The app has no browser and no arbitrary URL loading |
| User-generated content / user-created media | **[DECISION NEEDED]** | See below |
| In-app controls / parental controls | Disclose the age-restriction mechanism required by 4.7.5 once built |

**The honest difficulty.** Channel 3 displays and plays files a user placed on their own
server. Those files can be anything, including games rated far above the app's rating.
Answering "None" everywhere describes the shipped binary truthfully but understates what
a user can do with it. Two defensible readings:

- **Media-player reading:** like a video player or file client, the app's rating covers
  its own content; user files are outside the rating, and no UGC question is triggered
  because nothing is shared between users.
- **4.7 reading:** if Apple treats server-downloaded games as "software offered in your
  app," 4.7.5 independently requires "a way for users to identify software that exceeds
  the app's age rating, and use an age restriction mechanism based on verified or
  declared age to limit access by underage users."

**Recommendation:** rate conservatively (not 4+), disclose the situation in the review
notes rather than letting a reviewer discover it, and build the 4.7.5 mechanism —
RomM exposes per-title metadata that a declared-age gate can consume.

**Entered September 16, 2026** (Apple's seven-step questionnaire): every content
frequency "None"; parental controls, age assurance, unrestricted web access,
user-generated content, social media, messaging, advertising, gambling, loot boxes all
"No". Calculated rating 4+, **overridden to 13+** ("Override to Higher Age Rating"),
which Apple maps to 12+ in Vietnam and Korea and A14 in Brazil. The 4.7.5 declared-age
mechanism is still not built; the review notes describe access as governed by the RomM
server's own accounts.

---

## 7. License agreement (EULA)

**Entered September 16, 2026: Apple's standard EULA** (option 1), pending counsel.
Two options:

1. **Apple's standard EULA.** Its open-source carve-out reaches only the
   reverse-engineering/modification restrictions, not the transfer and redistribution
   prohibition.
2. **Custom EULA** ([`eula.md`](eula.md)) adding an explicit open-source carve-out and
   subordinating itself to component licenses in any conflict.

Neither option removes non-transferability: Apple's Minimum Terms *require* a
custom EULA to grant a "non-transferable license." A custom EULA is therefore a
mitigation, not a cure. See [`counsel-brief.md`](counsel-brief.md) §4.

---

## 8. Guideline-by-guideline mapping

| Guideline | Requirement | Channel 3's position | Residual risk |
| --- | --- | --- | --- |
| **2.1** App Completeness | Final metadata, working URLs, demo account or Apple-approved demo mode | See §9 — the reviewer cannot test without a RomM server | **High** until the review server exists |
| **2.5.2** Executable code | No downloading, installing, or executing code that changes app functionality | All 24 cores are embedded in the signed binary. No downloader, no updater, no JIT, no writable executable path. `dlopen` is confined to a compile-time allowlist of bundled frameworks | Low, but expect the question — answer it pre-emptively |
| **4.7** Emulators | Retro console and PC emulator apps may offer to download games; the developer is responsible for that software | Channel 3 downloads only from the user's own authenticated server | **Highest structural risk** — see §8.1 |
| **4.7.1** | Privacy compliance; filtering objectionable material; content reporting with timely response; blocking abusive users | No user-to-user surface exists at all — no sharing, no community, no other user's content is reachable. Reporting process: [`rights-holder-contact.md`](rights-holder-contact.md) | Medium — argue inapplicability of the blocking/filtering limbs |
| **4.7.2** | No exposing native platform APIs to the software without permission | Cores receive the libretro ABI only — video, audio, input, paths, serialization. No platform API is exposed | Low |
| **4.7.3** | No sharing data or privacy permissions with individual software without per-instance consent | Cores receive only the ROM the user selected and their own save data. No device permission is passed through | Low |
| **4.7.4** | **Index of software and metadata, with universal links to all software offered** | **Cannot be satisfied.** There is no catalog to index; content lives on private servers the developer cannot enumerate, and no universal link can address it | **Blocking if Apple applies it** — see §8.1 |
| **4.7.5** | Identify software exceeding the app's age rating; age restriction by verified or declared age | Not built. RomM metadata could feed a declared-age gate | **High — must be built or excused** |
| **5.1.1(i)** Privacy policy | In ASC metadata **and** accessible within the app | Draft exists; not published; **no in-app surface exists** | **Blocking** |
| **5.1.1(ii)** Consent | Consent required even for anonymous usage data | Currently defaults on, opt-out only | **Blocking** — §3.4 |
| **5.1.2(i)** Sharing | Disclose third-party sharing | Aptabase disclosed in labels, policy, and notices | Low once the policy is published |
| **5.2.1** IP | No protected third-party material without permission; no misleading or copycat names | RomM exposure closed by the September 14, 2026 rebrand to Channel 3 and the logo replacement: name, bundle ID, domain, and all brand art are original, and no RomM-derived material ships. Remaining 5.2.1 work is unrelated to RomM — clear the name `Channel 3` itself (G20), and keep commercial game content out of screenshots | Art provenance: `Scripts/make-brand-art.swift`; see [`trademark.md`](trademark.md) |
| **5.2.3** Downloading | No facilitating illegal file sharing or downloading media from third-party sources without authorization | The app downloads only from the user's own server; it links to no ROM source, indexes nothing, and has no discovery or sharing feature | Medium — perception risk; address directly in review notes |
| **3.1.1** IAP | Digital goods must use IAP | Not applicable: paid up front, no IAP, no external purchase link | None |

### 8.1 Guideline 4.7: the launch-critical question

Current text: "Apps may offer certain software that is not embedded in the binary…
Additionally, retro game console and PC emulator apps can offer to download games. You
are responsible for all such software offered in your app, including ensuring that such
software complies with these Guidelines and all applicable laws."

Whether 4.7 attaches to Channel 3 turns on whether a ROM downloaded from the *user's own
private server* is "software offered in your app."

**Argument that it does not attach:** Channel 3 offers nothing. It has no catalog, no store,
no discovery, no recommendations, no publisher relationships, and no ability to reach
any library but the authenticated user's own. It is architecturally closer to a media
player pointed at a personal NAS. Under this reading 4.7.4's index-and-universal-links
requirement is meaningless — there is nothing to index — and 4.7.1's blocking and
filtering limbs address a multi-user surface that does not exist.

**Argument that it does attach:** the app downloads executable game content and runs it
in bundled emulator cores, and 4.7's sentence about retro emulators exists precisely to
cover downloadable games.

**If Apple applies 4.7 in full, 4.7.4 cannot be satisfied.** No index can enumerate
private servers, and no universal link can address content behind a user's own
authentication. That is a structural rejection, not a fixable defect.

**Mitigation strategy:**
1. Do not disguise the download. Describe it plainly in the review notes.
2. State clearly that there is no catalog, store, transaction, discovery feed, or
   developer-supplied content.
3. Build the 4.7.5 declared-age mechanism before submission — it is achievable and it
   demonstrates good faith on the one 4.7 sub-rule that is achievable.
4. Consider requesting App Review guidance with a concrete build and a short memo
   **before** the paid submission.
5. Keep a **library-only fallback** ready: a client with browsing and no playback has no
   4.7 exposure at all. That fallback should be a deliberate product decision held in
   reserve, not an improvisation after rejection.

---

## 9. The reviewer-access problem

App Review cannot evaluate Channel 3 without a RomM 5 server. There is no demo account to
hand over, because the entire product is "connect to your own server." Guideline 2.1(a)
allows a built-in demo mode "with prior approval by Apple" — which must be requested in
advance, not assumed.

**Required before submission — a review server.** Specification:

| Requirement | Detail |
| --- | --- |
| Host | A stable, publicly reachable RomM 5 instance dedicated to App Review; not the developer's personal server |
| Uptime | Must survive the entire review window and every subsequent review; do not tear it down after approval |
| Credentials | A non-expiring reviewer account, plus written step-by-step pairing instructions (device code flow, with the approval URL) |
| Library content | **Public-domain and explicitly redistributable homebrew titles only** |
| Provenance | A written record of each title's license or permission, retained and producible on request |
| Coverage | At least one title per core the submission claims support for |

**A review server holding commercial ROMs would be the developer distributing infringing
copies to Apple** — a far worse problem than a thin review library. This constraint is
absolute.

**[ACTION]** Build the review server and its documented content set. This is currently
the single largest unbuilt submission dependency after the legal gates.

**Submitted September 16, 2026, ~9:30 PM EDT.** The review server exists:
`channel3-review.longhair-tet.ts.net` (Tailscale Funnel, public TLS, RomM 5.2.0 then, 5.4.1 since November 22, 2026; also reachable as `review.channel3.games` since December 3, 2026; 167
public-domain/homebrew titles from RomM's own demo library, non-admin `appreview`
account). Its sign-in went into the Sign-In Information fields, and the REVIEW ACCESS
section of the notes carries the pairing steps and a note that the app is built for
LAN-speed local servers while this internet-exposed server exists only for review. The
full text and operating rules are in `APPLE-TESTING.md` at the repository root. Keep
the server up through any rejection/resubmission cycle; remove the account afterwards.

---

## 10. App Review notes (as entered in App Store Connect, December 24, 2026, for 1.0.1)

**1.0.1 (60), December 24, 2026.** Saved on the new 1.0.1 version page, which
App Store Connect had pre-filled with the 1.0 text (3,985 characters, verified
identical to the December 5 block by SHA-256 before editing). Three corrections,
all from build 57's changes to the first-run path and none to the substance:
step 1 no longer assumes Home (a first launch opens "Connect to your library";
Home is the fallback for a device that already has a saved server), step 5 uses
the **Open Library** button instead of Back, and the button after an expired code
is **New Code**. Character count: 3,997 of 4,000, verified by hash after saving
and reloading. One sentence was left as approved and is not strictly true any
more: "reaches only the server the user authenticates to" — artwork whose address
the server supplies as an absolute URL (RomM's platform logos) is fetched from
that image host, without the device token since build 59. The December 5 text is
in git history (`cd84cee`). What follows describes how that text came about.

Entered and saved on the version page on December 5, 2026, replacing the December 3 text after an audit of build 56 against the notes found three steps the notes skipped or misnamed: the first screen is Home (select "Connect to RomM"), the app stays on the connection screen after pairing (press Back, then Platforms), and the button after a code expires is "Try Pairing Again", not "New Code". Apple rejected 1.0 (55) on November 2, 2026 (Guideline 2.1(a), *"we got an error
message when inputting the server information"*); the screenshot
(`Screenshot-1102-092351.png`, retrieved December 3) shows the Server field reading
`channel3-review.longhair-tet.ts.netst` — the address plus two stray letters — and the
app's correct "Could not find … Check the spelling" message. The notes now lead with
the short address `review.channel3.games` (a Cloudflare Worker in front of the same
server; `channel3-website/review-proxy`), keep the Tailscale name as a backup, and tell
the reviewer what "Could not find" means. Everything else is the October 19 text: the
controller requirement still leads (September 21 rejection), the `?user_code=` address
form and the ROM-rights affirmation stay (October 15 rejection), and the password is
not repeated; the Sign-In Information fields carry it. The reply that goes with these
notes was sent December 5, 2026: [`app-review-reply-2026-12-draft.md`](app-review-reply-2026-12-draft.md).
The maintained copy of the pairing text is [`../../APPLE-TESTING.md`](../../APPLE-TESTING.md);
change both together. Character count then: 3985 of 4,000. The October 19 text is in git
history (`6cce701`).

```text
WHAT YOU NEED TO TEST THIS APP
1. A physical Apple TV (tvOS 18 or later).
2. A GAME CONTROLLER paired to that Apple TV BEFORE you press Play: any MFi, PlayStation (DualShock 4/DualSense) or Xbox Bluetooth controller (Settings > Remotes and Devices > Bluetooth). Games take input ONLY from a game controller. THE APPLE TV (SIRI) REMOTE WILL NOT SUFFICE: it browses the library and pauses or exits a game, but it CANNOT press Start. Every game waits at its title screen until Start is pressed on the controller; that is not a loading bar.
3. A phone or computer with a web browser, to approve the pairing code (step 3 below).

ROM FILES AND RIGHTS (Guideline 2.1)
No ROM file is bundled with the app. The game files used for review are hosted on our review server below. We affirm that we have the appropriate rights and licenses to use the ROM files provided on that server and to allow Apple to use them for testing purposes. Suggested test title: µCity (Game Boy Color, file ucity.gbc) by Antonio Niño Díaz, code licensed GPL-3.0-or-later, graphics and music CC BY-SA 4.0, ROM distributed free by the author at https://github.com/AntonioND/ucity. Every other title is public-domain or freely licensed homebrew from the RomM project's own public demo library (https://demo.romm.app). None is a commercial game.

HOW TO SIGN IN
There is no in-app username/password: the Apple TV shows a device code and you approve it in a web browser. Review server:

Server address: review.channel3.games
(Backup, same server: channel3-review.longhair-tet.ts.net)
Username: appreview
Password: see the Sign-In Information fields

1. Open Channel 3. A first launch opens "Connect to your library" (if you see Home, select "Connect to RomM"). Select the Server field, type review.channel3.games and choose "Test Connection". If it says "Could not find", check the spelling. Do not use "Find Automatically"; it only searches the local network.
2. Under "Apple TV pairing", choose "Start Pairing". The screen shows an 8-character code, a QR code, the full approval address, and a 10-minute countdown.
3. On the phone or computer, EITHER scan the QR code with the camera, OR type the address exactly as shown under the code on the TV:
https://review.channel3.games/pair/device?user_code=XXXXXXXX
(XXXXXXXX = the code on the TV). THE CODE MUST BE PART OF THE ADDRESS: RomM's approval page has no field to type it, and opening /pair/device without it shows "No pairing code provided." Sign in as appreview with the password, then choose Approve.
4. Within a few seconds the Apple TV shows "Paired and ready".
5. With the controller connected, select "Open Library", then choose Platforms > Game Boy Color > µCity (or any NES, Game Boy or Atari 2600 title), select Play, and press Start on the controller at the title screen.

If the code expires, choose "New Code" and approve it. If anything is unavailable, contact support@channel3.games and we will restore it.

WHAT THIS APP IS
A client for RomM 5, a self-hosted open-source game library manager. The user runs their own server; Channel 3 pairs with it and plays supported titles with a controller. It contains no games, ROMs, BIOS/firmware, keys, catalog, store, feed, or links to any content source, and reaches only the server the user authenticates to.

EXECUTABLE CODE (Guideline 2.5.2)
Every emulator core is compiled from pinned open source and embedded in this signed binary as a framework. Nothing executable is downloaded or installed at runtime; no updater or JIT entitlement.

EMULATOR RULES (Guideline 4.7)
Game files come only from the user's own authenticated server; no catalog, no third-party software offered.

PRIVACY
Anonymous analytics (Aptabase) are OFF by default (Settings > Privacy); disclosed in the privacy policy (https://channel3.games/privacy) and App Privacy labels. No account is created; pairing credentials stay in the device Keychain.

BUSINESS MODEL
Paid up front; no in-app purchases or subscriptions. Channel 3 is AGPL-3.0-only.
```

---

## 11. TestFlight — external beta information

**Builds 27, 28, 29, and 33 have already gone to external testers.** The following must
already be correct in the App Store Connect record; **[VERIFY]** each one, since it was
never checked against these requirements:

| Field | Requirement |
| --- | --- |
| Beta App Description | What the build does and what testers need (their own RomM server, a controller) |
| Feedback email | Monitored address |
| **Privacy policy URL** | Required for external testing. If a placeholder or blank value was accepted, fix it immediately — §3 |
| Beta App Review | Required for external groups; new marketing versions re-trigger it |
| Export compliance | Answered per build; matches §5 |
| Tester expectations | State plainly that playback will be a paid app at release, and that testers must supply their own lawfully obtained files |

Also see [`compliance-gap-register.md`](compliance-gap-register.md) G1: external
distribution of copyleft binaries from a private repository is a live obligation, not a
submission-day item.

---

## 12. Pre-submission checklist

Legal gates (all from [`compliance-gap-register.md`](compliance-gap-register.md)):

- [ ] Counsel has answered Tier 1 questions in [`counsel-brief.md`](counsel-brief.md) §6
- [ ] Corresponding Source route chosen, published, and verified from a logged-out browser
- [ ] Notice closure complete, including source-header-only notices
- [ ] In-app legal surface exists (licenses **and** privacy policy)
- [x] Original logo shipped — RomM isotipo removed September 14, 2026; name/bundle ID/domain rebrand complete
- [ ] "Channel 3" trademark clearance search completed before the App Store Connect record is created
- [x] `channel3.games` registered, with the committed support address and published URLs actually resolving (September 16, 2026: site, `/support/`, `/privacy/` return 200; `support@channel3.games` forwards through Cloudflare Email Routing)
- [x] Privacy policy published at a live URL (`https://channel3.games/privacy/`, set on the record)
- [x] Analytics consent model resolved (default-off since build 35)
- [x] EULA decision made (Apple's standard EULA, pending counsel)

Submission mechanics:

- [x] Review server live, with documented public-domain/homebrew content (`APPLE-TESTING.md`)
- [x] Screenshots and preview contain no commercial game content (no preview uploaded)
- [x] Support URL and privacy policy URL both resolve
- [x] Age rating answered (13+ override); 4.7.5 mechanism still not built
- [x] Export compliance: `ITSAppUsesNonExemptEncryption = false` in the build; no prompt appeared on submission
- [ ] Signed archive matches the approved SBOM, notices, and source release
- [ ] Apple's terms and guidelines re-verified and a dated copy retained
