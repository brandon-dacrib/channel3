# Testing Channel 3 against the App Review server

Everything an Apple App Review tester needs to sign in and play. The
"Review access" block below is written to be pasted verbatim into the App
Review notes in App Store Connect. The rest is background for us.

## Review access

```text
PLEASE READ FIRST: WHAT YOU NEED TO TEST THIS APP

1. A physical Apple TV (tvOS 18 or later).
2. A GAME CONTROLLER paired to that Apple TV BEFORE you press Play: any MFi,
   PlayStation (DualShock 4/DualSense) or Xbox Bluetooth controller (Settings
   > Remotes and Devices > Bluetooth). Games take input ONLY from a game
   controller. THE APPLE TV (SIRI) REMOTE WILL NOT SUFFICE: it browses the
   library and pauses or exits a game, but it CANNOT press Start.
3. A phone or computer with a web browser, to approve the pairing code.

ABOUT THE 1.0 (44) SCREENSHOT: the bar in it was NOT a loading bar. It is
part of the game: Elite's own NES title screen, which waits for the player to
press Start. The download had already finished and the game was running
normally; nothing was stuck. With a controller paired, press Start on the
controller and the game begins. The app now shows "Connect a game controller
to play" on screen while none is connected.

REVIEW ACCESS

Channel 3 is a client for a self-hosted RomM server, so there is no in-app
username/password. Pairing is a device-code flow: the Apple TV shows a code,
and you approve it from any phone or computer browser after signing in to the
review server. A dedicated review server is running for you:

Server address:  review.channel3.games
                 (https://review.channel3.games)
                 Backup, same server: channel3-review.longhair-tet.ts.net
Username:        appreview
Password:        (see the reviewer-password key in the romm-review-secrets
                  Kubernetes Secret; never committed to this repository)

Pairing steps
1. Open Channel 3 on the Apple TV. A first launch opens "Connect to your
   library" (if you see Home instead, select "Connect to RomM"). Select the
   Server field and type:  review.channel3.games
   then choose "Test Connection". If it reports "Could not find", check the
   spelling: nothing follows ".games". ("Find Automatically" only searches the
   local network and will not find this server; typing the address is
   required.) The screen reports the server as connected.
2. Under "Apple TV pairing", choose "Start Pairing". The Apple TV shows an
   8-character pairing code, a QR code, and a 10-minute countdown.
3. On a phone or computer, EITHER scan the QR code with the camera, OR type
   the address exactly as the Apple TV shows it under the code:
   https://review.channel3.games/pair/device?user_code=XXXXXXXX
   (XXXXXXXX is the 8-character code on the TV). THE CODE MUST BE PART OF THE
   ADDRESS: RomM's approval page has no field to type it, and opening
   /pair/device without it shows "No pairing code provided." Sign in with the
   username and password above, then choose Approve.
4. Within a few seconds the Apple TV changes to "Paired and ready". No
   password is ever typed on the Apple TV; only a scoped device token is
   stored there.
5. With the controller connected, select "Open Library", then choose
   Platforms, pick a title, and select Play. Press Start on the controller at the game's title
   screen; the Siri Remote navigates the library and the pause menu only.

ROM FILES AND RIGHTS (Guideline 2.1): no ROM file is bundled with the app;
the game files used for review are hosted on the review server above. We
affirm that we have the appropriate rights and licenses to use the ROM files
provided on that server and to allow Apple to use them for testing purposes.
Suggested test title: µCity (Game Boy Color, file ucity.gbc) by Antonio Niño
Díaz — code GPL-3.0-or-later, graphics and music CC BY-SA 4.0, ROM distributed
free by the author at https://github.com/AntonioND/ucity. Every other title is
public-domain or freely licensed homebrew copied from the RomM project's own
public demo library (https://demo.romm.app); none is a commercial game. If the code expires, choose "New Code" on the Apple
TV and approve the new code. If any part of this setup is unavailable, please
contact us and we will restore it immediately.
```

## What the tester will see on the server

| Platform (RomM slug) | Titles | Plays in Channel 3? |
| --- | --- | --- |
| Atari 2600 (`atari2600`) | 31 | Yes |
| Atari 7800 (`atari7800`) | 21 | Yes |
| Commodore 64 (`c64`) | 8 | Yes |
| MS-DOS (`dos`) | 1 | Yes |
| Game Boy (`gb`) | 10 | Yes |
| Game Boy Color (`gbc`) | 7 | Yes |
| Game Boy Advance (`gba`) | 15 | Yes |
| NES (`nes`) | 18 | Yes |
| SNES (`snes`) | 8 | Yes |
| Sega Genesis / Mega Drive (`genesis`) | 20 | Yes |
| Sega Master System (`sms`) | 12 | Yes |
| Sega Game Gear (`gamegear`) | 8 | Yes |
| ScummVM (`scummvm`) | 8 | **No.** Channel 3 bundles no ScummVM core, so the app hides this platform. It exists on the server only because the source library had it. |

167 titles in total. Covers, screenshots and other media come from
ScreenScraper, using the same account and scan configuration as the
production RomM instance. Every title's origin is recorded in
`my-infra/talos-clusters/dacrib0/apps/channel3-review/romm/CONTENT-PROVENANCE.md`.

Known defect carried over from the source: `Flight of the Amazon Queen` on
ScummVM is a Git LFS pointer, not game data. It is on the hidden platform, so a
tester never sees it.

Suggested first titles, all small and quick to load: any NES or Game Boy entry,
or `Aardvark` on Atari 2600.

## Details that matter

- **The reviewer account is a non-admin RomM user.** It can browse, download and
  play; it cannot change the server. Do not promote it.
- **Pairing codes last 10 minutes** and the Apple TV polls for approval every
  5 seconds. "Cancel" on the Apple TV discards the code; "Disconnect Device"
  after pairing removes the stored token so pairing can be demonstrated again.
- **The approval page takes the code from the URL only.** The QR encodes
  `https://review.channel3.games/pair/device?user_code=XXXXXXXX`.
  RomM's page (5.2.0 and 5.4.1 alike) has **no field to type a code**: opened as bare
  `/pair/device` it shows *"No pairing code provided."* after sign-in, which
  is exactly what Apple's October 15 screenshot showed and why 1.0 (52) was
  rejected. Build 55 prints the complete address beside the QR code, and the
  instructions above spell out the `?user_code=` form.
- **Rejected 2026-10-15 (1.0 (52)), Guideline 2.1 and 2.1(a).** Two asks: a
  written affirmation of ROM rights, and the pairing error above. The notes
  now carry the affirmation and name µCity as the test title.
- **Two public addresses, one server.** `review.channel3.games` is a Cloudflare
  Worker (`channel3-website/review-proxy`, deployed December 3, 2026) that
  forwards to the Tailscale Funnel address `channel3-review.longhair-tet.ts.net`,
  which still works on its own. The tester needs no VPN; both certificates are
  publicly trusted. RomM returns relative pairing paths and the app joins them to
  whatever address was typed, so the Apple TV and the QR code show the short
  name when the short name was entered.
- **Rejected 2026-11-02 (1.0 (55)), Guideline 2.1(a).** Apple's screenshot shows
  the Server field reading `channel3-review.longhair-tet.ts.netst` (two stray
  letters) and the app's correct "Could not find … Check the spelling" message.
  The short address exists so a reviewer has 21 characters to type instead of 36.
- **Verified 2026-12-03 (API level, RomM 5.4.1, both addresses):** heartbeat,
  `appreview` sign-in, device-code init, approval, device token with all 11
  requested permissions, library listing, and a complete µCity download with a
  resumed (Range) request. Not verified: the Approve button in a browser, and
  an Apple TV pairing through the short address.
- **Do not tear the server or the `channel3-review-proxy` Worker down while a review is open**, including a rejection
  awaiting our reply. Apple often re-tests days later. Stand-up, rebuild and
  tear-down procedures are in
  `my-infra/talos-clusters/dacrib0/apps/channel3-review/romm/README.md`; a
  rebuild generates a new password, and this file, `README.md` and the App
  Review notes all need the new value.
- **Verified 2026-09-16:** the `appreview` login returns 200, the `/pair/device`
  page serves, and a device-code request returns a code with a 600-second
  lifetime and the `/pair/device?user_code=` approval path.
- **Rejected 2026-09-21 (1.0 (44)), resubmitted 2026-09-25 (1.0 (52)).** Apple's
  screenshot was NES Elite's title screen with the game's own bar, reported as
  "the loading bar for this game is stuck": the download and the core were fine
  and the Apple TV had no controller. Build 52 states the controller
  requirement in the App Store description (Guideline 2.4.3), shows it on
  screen, and resumes downloads through Funnel relay dropouts (`docs/current-status.md`, September 25, 2026). The notes above lead
  with the controller line for that reason.
- **Verified 2026-09-16 (simulator):** end-to-end pairing against this server
  completed in the Apple TV 4K (3rd generation) simulator with the `appreview`
  account: Test Connection reported RomM 5.2.0, Start Pairing produced a code,
  approving it at `/pair/device?user_code=` flipped the Apple TV to "Paired and
  ready" with 11 permissions, and the library, search, and game launch
  (FCEUmm and BlastEm cores) all worked. End-to-end pairing on a real Apple TV
  against this server has still not been done; do that before clicking Submit
  for Review.

## Where the same information lives

- `README.md`, "App Review server": the status table. The password itself is
  only in the `reviewer-password` key of the `romm-review-secrets` Kubernetes
  Secret; it is never committed to this repository.
- `docs/legal/app-store-submission-pack.md` §9–10: the requirement and the
  review-notes draft whose `REVIEW ACCESS` placeholder the block above fills.
