# Reply to App Review — November 2, 2026 rejection of 1.0 (55)

**Status: SENT.** Posted on submission `068ea28f-0d25-4125-9dea-95b65c3f07ec` on December 5, 2026 at 14:32 EST, as written below, and 1.0 (56) was resubmitted immediately afterwards ("Waiting for Review"). Written December 3, corrected against build 56 on December 5 (Home screen step, Back then Platforms). The file keeps its draft name so existing links hold.

## What Apple said

Guideline 2.1(a), reviewed November 2, 2026 on tvOS 26.6.1: *"We were unable to
access the app because as we got an error message when inputting the server
information."*

The attached `Screenshot-1102-092351.png` shows the app's "Connect to your
library" screen with the Server field reading
`channel3-review.longhair-tet.ts.netst` — the correct address followed by two
extra letters — and the app's own message: *"Could not find
channel3-review.longhair-tet.ts.netst on this network. Check the spelling, or
enter the server's IP address."* The app behaved correctly; the address was
mistyped. The fix on our side is an address that is short enough to type on a
TV remote.

## Reply text

```text
Thank you for the screenshot; it shows exactly what went wrong, and we have changed the setup so it cannot happen the same way again.

WHAT THE SCREENSHOT SHOWS
The Server field in your screenshot reads "channel3-review.longhair-tet.ts.netst". The address we gave ends in ".net"; two extra letters were typed after it, so the app correctly reported "Could not find channel3-review.longhair-tet.ts.netst on this network. Check the spelling". That is our fault for giving you a 36-character address to enter with a TV remote. We apologize for the trouble.

NEW, SHORT SERVER ADDRESS
The review server now also answers at:

review.channel3.games

Please type exactly that in the Server field (no "https://" needed) and choose "Test Connection". It is the same server, account and library as before. If it should not respond for any reason, the original address still works:

channel3-review.longhair-tet.ts.net

STEPS (also in the updated review notes)
1. Open Channel 3. On Home, select "Connect to RomM". On "Connect to your library", select the Server field, type review.channel3.games and choose "Test Connection". Please do not use "Find Automatically"; it only searches the local network.
2. Choose "Start Pairing". The Apple TV shows a QR code and, under the 8-character code, the full approval address.
3. On a phone or computer, scan the QR code, or type the address exactly as the Apple TV shows it:
https://review.channel3.games/pair/device?user_code=XXXXXXXX
(XXXXXXXX is the code on the TV; it must be part of the address). Sign in as appreview with the password in the Sign-In Information fields, then choose Approve.
4. The Apple TV shows "Paired and ready" within a few seconds.
5. With a game controller paired to the Apple TV, press Back (Menu) once, then open Platforms > Game Boy Color > µCity, select Play, and press Start on the controller at the title screen. The Apple TV (Siri) Remote browses the library but cannot press Start.

WHAT WE RE-TESTED
On December 5, 2026 we confirmed that the server answers at both addresses over the public internet, that typing review.channel3.games connects in build 1.0 (56), that the approval address opens in a web browser, the appreview account signs in there and Approve completes the pairing, and that µCity then downloads in full.

Our written affirmation of rights to the ROM files on the review server (Guideline 2.1) is unchanged and remains in the review notes.

Build 1.0 (56) is now attached to this version. It makes no change to the connection or pairing screens; it adds compatibility with a save-synchronization change in RomM 5.4, the server version the review server now runs.

If anything is unavailable, please reply here or write to support@channel3.games and we will restore it immediately.
```
