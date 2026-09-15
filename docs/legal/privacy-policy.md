# Privacy policy — Channel 3

> Historical counsel draft. Build 35 changes the behavior to explicit opt-in and
> supplies an offline disclosure in [`../../PRIVACY.md`](../../PRIVACY.md).
> The default-on, missing-screen, fixed-vocabulary, and app-deletion assertions
> below must not be used as current product claims, including the older claims
> about network identifiers and deletion. Contact is support@channel3.games; retention
> verification and publication remain open in
> [`../distribution-readiness.md`](../distribution-readiness.md).

**Status:** draft for counsel review. **Not yet published.**<br>
**Intended location:** `https://channel3.games/privacy` (the App Store Connect Privacy
Policy URL, which is required for App Store *and* external TestFlight distribution)<br>
**Also required:** reachable from inside the app — Guideline 5.1.1(i) requires the
policy be linked "within the app in an easily accessible manner," and no such surface
exists today.

Everything below is derived from [`../analytics.md`](../analytics.md),
`Channel3/App/Analytics.swift`, and `Channel3/App/PrivacyInfo.xcprivacy`, and is enforced
by `Channel3Tests/AnalyticsPrivacyTests.swift`. If the app's behavior changes, this
document, the privacy manifest, and the App Store privacy labels must all change
together.

---

## Draft policy text

**Effective date:** [DATE OF PUBLICATION]<br>
**Last updated:** [DATE]

### Summary

Channel 3 is a client for a game library server that **you** run. Your games, your save
data, and your library never pass through us — they move between your Apple device and
your own server. The only information Channel 3 sends to us is a small set of anonymous
usage events, and you can turn those off.

### Who we are

Channel 3 is developed and published by Brandon Price ("we", "us").

Contact: **support@channel3.games**<br>
Postal address: **[REQUIRED — Apple's Minimum Terms require a developer name and
address; a business address is acceptable]**

### What we do not collect

We never receive, and the app has no code path that could send us:

- your server's address, hostname, or URL;
- your credentials, access tokens, or device pairing identifiers;
- your username or any account information;
- your library contents, collections, or **game titles**;
- ROM names, file paths, save data, or save states;
- screenshots or gameplay imagery;
- your advertising identifier (IDFA), a persistent device identifier, or a stored IP
  address;
- any free-form text you type.

We have no access to your RomM server, and we cannot see or retrieve anything stored on
it.

### What we do collect

If anonymous usage sharing is enabled, Channel 3 sends a small set of predefined events so
we can see which emulated systems people actually use and which tvOS versions to
support. The complete list — there are no others:

| Event | What it includes | Why |
| --- | --- | --- |
| App launched | Nothing beyond the event | Count active devices and OS versions |
| Emulator started | A fixed system identifier (for example `gambatte`) | Know which systems are used |
| Gameplay started | A fixed system identifier | Detect systems that fail to start |
| Server discovery | Whether discovery found a server or not | Improve automatic setup |
| Device pairing | Whether pairing was approved, denied, expired, or failed | Improve pairing reliability |
| Launch error | A fixed error category, and where relevant a system identifier | Prioritize which systems to fix or add |

Every value in these events comes from a fixed, predefined vocabulary written into the
app. None of it is derived from your library, your files, or anything you type.

Our analytics provider also attaches basic technical context to each event: operating
system name and version, app version and build number, device model, language/region,
whether the build is a debug or release build, and a **rotating session identifier**
that resets after an hour of inactivity. The session identifier is not a persistent
device identifier and cannot be used to recognize you later.

### How we collect it

Through [Aptabase](https://aptabase.com), a privacy-focused analytics service, using its
US-region cloud. Aptabase acts as our data processor. It requires no account, uses no
cookies or advertising identifiers, and does not build cross-app or cross-site profiles.
IP addresses are used only transiently to derive a coarse country and are not stored
against individual events.

We require Aptabase to provide protection for this data equivalent to what this policy
states. Aptabase is the only third party that receives anything from channel3.

### What we do not do with it

We do not sell it, use it for advertising or marketing, share it with data brokers,
combine it with data from other companies, or attempt to identify you or reconstruct a
profile from it. Channel 3 does not track you across apps or websites and does not use
Apple's App Tracking Transparency permission, because it does no tracking.

### Your choice

Anonymous usage sharing can be turned off at any time in the app under **Settings →
Privacy → "Share anonymous usage."** When it is off, the app never asks the analytics
SDK to send anything, so nothing leaves your device. Your choice is stored on the
device.

**[OPEN ITEM — counsel: whether sharing may default to ON. Apple Guideline 5.1.1(ii)
requires consent for collection of usage data "even if such data is considered to be
anonymous," and GDPR applies to users in the EU/EEA and UK. This section must match
whatever consent model ships.]**

### Data stored on your device

Channel 3 stores on your Apple device: your server address, your pairing credentials (in the
system Keychain), your app preferences, and — while you are playing — temporary game and
save files. Temporary play files are session-scoped and cleaned up automatically;
unsynchronized battery saves are never treated as disposable. Deleting the app removes
all of it. You can clear your pairing at any time from the app's settings.

### Data on your own server

Battery saves, save states, screenshots you create in the app, and play-session history
are written to **your** RomM server. That server is yours; its data handling is governed
by you, not by us. We never receive any of it.

### Retention and deletion

Anonymous usage events are retained by our analytics provider for **[RETENTION PERIOD —
confirm against Aptabase's current terms]**. Because the events contain no identifier
of any kind, we cannot locate or delete the events of a specific person — there is
nothing to look them up by. If you want no further data collected, turn sharing off in
Settings; collection stops immediately.

To ask a question about this policy, or to request information about our processing,
contact **support@channel3.games**.

### Children

Channel 3 is not directed at children, is not in the Kids Category, and does not knowingly
collect any personal information from anyone, including children. The app displays and
plays content supplied by the server operator, who controls what is in their library.

### Legal bases (EU/EEA and UK users)

**[OPEN ITEM — counsel: state the GDPR legal basis for the anonymous usage events —
consent, or legitimate interest — consistent with the consent model finally chosen. If
consent, the app must obtain it before the first event is sent. Also confirm whether a
data-processing agreement with Aptabase is on file and whether the US transfer needs a
documented mechanism.]**

### Changes

If this policy changes, we will update it here and change the "last updated" date. If
the change materially affects what we collect, we will say so in the app.

---

## Notes for counsel (not part of the published policy)

1. **Publication is a blocker**, not a nicety: App Store Connect requires the URL for
   the App Store and for external TestFlight, and builds 27–33 already went to external
   testers.
2. **The in-app link does not exist.** No Swift source in `Channel3/` presents a privacy
   policy or license surface. That is a Guideline 5.1.1(i) defect and it is also where
   the open-source notices need to live — see
   [`compliance-gap-register.md`](compliance-gap-register.md) G3.
3. **Consent, not just opt-out**, is the substantive open question — §3.4 of
   [`app-store-submission-pack.md`](app-store-submission-pack.md).
4. The developer address is required by Apple's Minimum Terms for the EULA and is
   conventional here; decide whether to use a business address.
