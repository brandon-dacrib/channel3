# App Review learnings

**Recorded:** September 25, 2026, from the rejection of 1.0 (44) on
September 21 and the same-day resubmission of 1.0 (52). These are the
non-obvious findings about App Review, App Store Connect, and the tvOS
metadata rules that the next submission should not have to rediscover. The
chronological record is in [`current-status.md`](current-status.md) (the
September 25 entries); the field-by-field submission is in
[`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md);
the network side is in [`networking-learnings.md`](networking-learnings.md).

## 1. Get the reviewer's screenshot before diagnosing anything

- The rejection said *"the loading bar for this game is stuck here and won't
  load"*. Two hours of network diagnosis followed — correct, measurable, and
  beside the point. The screenshot was NES *Elite*'s title screen inside its
  bezel: the download had finished, the core was running, and the "bar" is
  drawn by the game while it waits for Start. Read the attachment first; the
  words in a rejection describe what the reviewer *believed*.
- Read the **Review Environment** block literally. It listed "Apple TV" and
  nothing else — no game controller — which was the whole story.
- **Retrieving the attachment.** On the submission details page the
  "Download" button fetches a signed `itunes-assets` URL into a `Blob` and
  clicks a temporary anchor; under browser automation nothing reached
  `~/Downloads`. What worked: hook `URL.createObjectURL` to keep the blob,
  click Download, render the blob into a fixed full-viewport `<img>`, and
  screenshot the tab.

## 2. A title screen looks like a hang to someone without a controller

- Games take input from a game controller only; the Siri Remote's SwiftUI
  commands never reach the gameplay view
  ([`tvos-ui-learnings.md`](tvos-ui-learnings.md) §13). With only the remote,
  every game sits on its title screen forever, and a reviewer who expects a
  loading bar will see one.
- The notes must therefore **lead** with the hardware list — a physical Apple
  TV, a game controller paired before pressing Play, "the Apple TV remote will
  not suffice", a phone or computer for the pairing code — and, after a
  rejection, say outright what the screenshot showed. The requirement also
  belongs in the App Store description (§3) and on screen: build 52's
  `ControllerRequirementNotice` overlays "Connect a game controller to play"
  whenever the core runs with no gamepad connected. On-screen text is the only
  channel a reviewer cannot skip.

## 3. Requiring a controller on tvOS is a metadata statement, not a plist key

- Review Guideline **2.4.3**: an Apple TV app should be usable with the Siri
  Remote or third-party game controllers, and *"if you require a game
  controller, make sure you clearly explain that in your metadata."* The
  description's WHAT YOU NEED list now reads "A game controller (MFi,
  PlayStation or Xbox) — required to play".
- **`GCRequiresControllerUserInteraction` has no tvOS form any more.** App
  Store Connect refused the upload with **ITMS-90039 "Type Mismatch"** on the
  Boolean, and Apple's documentation now types the key as a dictionary whose
  only sub-keys are `iOS` (recommended) and `visionOS` (required). Do not
  gamble an undocumented `tvOS` sub-key: every validation failure costs a full
  archive (about ten minutes), though not a build number — validation fails
  before any build record exists.
- Keep `GCSupportsControllerUserInteraction` and list the profiles in
  `GCSupportedGameControllers` (`ExtendedGamepad`, `MicroGamepad`; both
  documented for tvOS 9+).

## 4. Apple product names in the subtitle (5.2.5)

- `Your RomM library on Apple TV` was rejected as *"terms for Apple TV in the
  app subtitle in an inappropriate manner"*. Keep Apple product names out of
  the name, subtitle and keywords. The description's two "your Apple TV"
  sentences were not cited but were reworded anyway. Recount after every
  subtitle edit — the limit is 30 characters.

## 5. App Store Connect mechanics

- **Typing, not scripting.** Programmatic value writes (and automated
  `form_input`) do not register with the React form; a textarea reverts on
  the spot. Click the field, select all, type. A 4,000-character paste can
  time out at the automation layer and still land — verify by reloading.
- **Notes:** 4,000-character limit. Do not repeat the reviewer password in
  them; the Sign-In Information fields carry it, and the notes point there.
- **Resubmitting after a rejection.** Remove the rejected build from the
  version, Add Build, Save (status becomes "Prepare for Submission"). The
  submission page still shows "Unresolved Issues" with "Resubmit to App
  Review" disabled until you press **Update Review** on the version page;
  then Resubmit. A build reached "Ready to Submit" about five minutes after
  upload.
- **App Review Information stays editable while "Waiting for Review".** The
  notes were rewritten twice after resubmission without cancelling anything.
- **App Store-eligible exports.** The gitignored `.build/ExportOptions.plist`
  sets `testFlightInternalTestingOnly=true`; a build exported with it can go
  to internal testers only and is greyed out in the version's Add Build
  picker (builds 49–51 were). Export a resubmission build with a copy that
  omits the key ([`release-workflow.md`](release-workflow.md) step 7).
- **Sessions.** A Chrome restart signed App Store Connect out; only a person
  can sign back in. Password-manager overlays can wedge a tab — open a new
  one.

## 6. Keep the review server's logs through a review

- All three review pods were recreated two days after the review, so the
  request logs from review day were gone before anyone looked, and the
  question "did the reviewer's download fail?" could only be answered by the
  screenshot. Do not restart the review namespace while a rejection is open,
  or ship its logs somewhere durable first.

## 7. The links a rejection cites are hints, not a diagnosis

- The 2.1(a) rejection linked Apple's *Networking Overview*. Following it
  produced real hardening (resumable downloads, honest progress), which was
  worth shipping — but the reviewer's problem was input, not networking.
  Do the cheap check (§1) before the expensive one.

## 8. RomM's approval page has no code field (October 15, 2026 rejection of 1.0 (52))

- The rejection said the website *"did not prompt the user to enter a character
  code and immediately returns a pairing error"*. The screenshot (§1 procedure,
  retrieved October 19) was RomM 5.2.0's own `/pair/device` page on the
  reviewer's phone reading *"No pairing code provided."* — the device-code page
  reads `?user_code=` from the URL and offers no manual entry. Our notes told
  the reviewer to "enter the 8-character code if it is not prefilled", a control
  that does not exist, and the Apple TV itself showed only the bare
  `verification_uri` beside the code.
- **Fix in the product, not just the notes:** build 55 shows
  `verification_uri_complete` (the address with the code in it) on the pairing
  screen with a "scan the QR code, or open this address" caption, so a typed URL
  works without any field on the server side. The notes give the exact
  `https://…/pair/device?user_code=XXXXXXXX` form and say outright that the code
  must be part of the address.
- **Guideline 2.1 ROM affirmation.** The same rejection asked for *"a written
  affirmation that you have the appropriate rights or license to use the ROMs
  provided and to allow use by Apple of those ROMs for testing purposes"*. A
  blanket "all homebrew from RomM's demo library" was not enough: the notes and
  the reply now carry the affirmation sentence verbatim and name one title whose
  license is checkable upstream (µCity, GPL-3.0-or-later code, CC BY-SA 4.0
  media, author-distributed ROM). Do not name a permission-only port such as
  NES *Alter Ego* — its author states no licence could be attached — even though
  it sits in the same library.

## 9. A hostname typed on a TV remote will be mistyped (November 2, 2026 rejection of 1.0 (55))

- The rejection said *"we got an error message when inputting the server
  information"*. The screenshot (§1 procedure, retrieved December 3) showed the
  Server field reading `channel3-review.longhair-tet.ts.netst` — the right
  address plus two stray letters — and the app's correct *"Could not find … Check
  the spelling"* message. Nothing was broken; a 36-character address entered
  with the Siri Remote is simply a step a reviewer can fail. The September 29
  rejection (*"did not connect to the demo server"*, never recorded in this
  repository at the time) was also about entering the address.
- **Give reviewers the shortest address you can.** `review.channel3.games` is a
  Cloudflare Worker (`channel3-website/review-proxy`) in front of the Funnel
  address. RomM returns relative pairing paths and the app joins them to the
  origin that was typed, so the proxy needs no rewriting and the TV shows the
  short name in the approval address. Keep the long name working as a backup
  and say so in the notes.
- **A rejection can sit unanswered without anyone noticing.** This one waited a
  month: the review mail goes to an address no tool here reads, and the
  repository's last record said "Waiting for Review". Check the submission page
  itself, and record every rejection in `current-status.md` the day it arrives.
- **A review server changes under you.** It was upgraded from RomM 5.2.0 to 5.4.1
  on November 22 with no compatibility check, and its single Funnel proxy and
  probe-less RomM pod had multi-hour outages on November 12 and 14. Re-run the
  API-level pairing check (init, approve, token, list, download) before every
  resubmission, against the address the notes give.
- **Check the notes against the build, label by label.** The December 3 notes were
  written from memory of the app and skipped the Home screen, the step back to the
  library after pairing, and the real name of the expired-code button. An audit that
  compared every quoted label with the strings at the submitted commit, and drove the
  submitted binary in the simulator, found all three before the December 5
  resubmission. Build 57 then removed the steps themselves: every step the notes have
  to explain is a step a reviewer can fail.
