# Channel 3 privacy information

Updated September 13, 2026. Applies to the tvOS app starting with build 35.
Developed by Brandon Price. For privacy, support, source requests, or security
reports, contact support@channel3.games.

## Your library and server

Channel 3 connects to the RomM server you configure. Library metadata, game files,
artwork, battery saves, save states, gameplay screenshots, and play history move
between your device and that server. The server operator controls its storage,
logs, backups, and deletion. Artwork URLs supplied by your server may contact
other hosts. Local discovery probes candidate RomM hostnames on your network.

The app stores your server address and preferences locally, pairing credentials
in Keychain, and game/save files on your device. Temporary game downloads are
cleaned up after sessions; pending saves and sync records may remain for retry.
Use Forget Server to clear the app's pairing credentials. Deleting the app is
not a guaranteed way to remove Keychain entries or anything on your server.

## Optional usage analytics

Usage sharing is off until you enable “Share anonymous usage” in Privacy & Legal.
Existing installations must also opt in again when upgrading to this build.
The app works with sharing disabled. The iOS/iPadOS shell has no usage analytics.

If enabled, the tvOS app submits the following to Aptabase's US cloud:

- App launches; emulator launches and first gameplay frames, with core identifiers.
- Discovery and pairing outcomes, without addresses, pairing codes, or tokens.
- Launch failures, with fixed error categories and allowlisted platform identifiers.
- SDK context: OS and app versions, build, device model, locale, debug flag, and
  a session identifier that rotates after inactivity.

The app does not put game titles, library contents, server addresses, credentials,
save files, screenshots, or free-form input in analytics events. Unknown platform
identifiers become “other.” It uses no advertising identifier or cross-app tracking.
The analytics service receives your IP address as part of the network connection.
Aptabase says it derives a daily identifier from network information and a
rotating salt. Its published privacy policy permits analytics retention for up
to five years. The maintainer believes this account has a six-month setting,
but that shorter period has not yet been verified; do not rely on it as a
deletion promise. Provider handling is described at
https://aptabase.com/legal/privacy (checked September 13, 2026).

Turning sharing off stops new event submissions. Events already queued in the SDK
may finish sending; previously received events are not deleted by this toggle.
Questions about retention or processing can be sent to support@channel3.games.

## Apple services and changes

Apple may separately handle TestFlight feedback and diagnostics under your Apple
settings and Apple's privacy terms. Those services are separate from this toggle.
Changes to app data handling will be reflected in this document and the bundled
privacy information before release.
