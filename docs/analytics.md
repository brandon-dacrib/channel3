# Analytics and privacy

The Apple TV app reports **anonymous** usage through [Aptabase](https://aptabase.com)
(Cloud, US region) so the project can see which emulator cores and platforms are
actually used and which tvOS versions to support. Analytics is privacy-first by
design and is easy to turn off. The iOS/iPadOS shell target is **not**
instrumented.

## What is collected

Every value the app can transmit is defined in one place — `Channel3/App/Analytics.swift`
— and is locked down by `Channel3Tests/AnalyticsPrivacyTests.swift`. The complete
set of events:

| Event | Custom properties | Meaning |
| --- | --- | --- |
| `app_launched` | none | App opened (powers active-device and OS-version counts). |
| `core_launched` | `core` (slug, e.g. `gambatte`) | A game started on a bundled core. |
| `gameplay_started` | `core` (slug, e.g. `gambatte`) | The core rendered its first emulated frame. A `core_launched` with no matching `gameplay_started` for the same core indicates a startup crash for that platform. |
| `server_discovery` | `result` = `found` \| `not_found` | Outcome of automatic local server discovery. |
| `device_pairing` | `result` = `approved` \| `denied` \| `expired` \| `failed` | Terminal outcome of device pairing. |
| `core_error` | `reason` (fixed category), optional `core` slug, optional `platform` slug | A launch failure. `reason` is one of `unsupported_platform`, `core_not_bundled`, `session_start_failed`, `rom_unavailable`, `requires_bios`. `platform` (a generic console slug such as `nintendo-64`) is attached only for missing-core cases so we can prioritize which cores to add. |

Aptabase automatically attaches only generic environment facts to each event:
operating-system name and version, app version and build number, device model,
locale, a debug/release flag, and a **rotating** session id (Aptabase starts a
new session id after one hour of inactivity).

## What is never collected

The app never sends, and has no code path to send:

- server addresses, hostnames, or URLs;
- credentials, bearer tokens, or the client/device pairing identifiers;
- usernames or any account information;
- library contents, collections, or **game titles**;
- ROM names, file paths, save data, or save states;
- advertising identifier (IDFA), a persistent device identifier, or a stored IP address;
- any free-form text.

Aptabase's [policy](https://aptabase.com/legal/privacy), checked September 13,
2026, describes a server-derived daily identifier based on network information
and a rotating salt, and retention for up to five years. The SDK's rotating
session identifier is a separate value. A maintainer-reported six-month account
setting is not yet verified. The app uses no advertising identifier or cross-app
tracking. This is reflected in `Channel3/App/PrivacyInfo.xcprivacy`
(`NSPrivacyTracking = false`, no tracking domains; data types declared as **not
linked** to identity and **not used for tracking**).

## Explicit opt-in (build 35 onward)

Sharing defaults **off**. Settings → Privacy & Legal exposes “Share anonymous usage,”
with disclosure before the user enables it. The same screen is available during
server setup. Consent persists under `analytics.usageSharingConsent.v1`; the old
default-on `analytics.usageSharingEnabled` key is intentionally ignored on upgrade.
When disabled, the app stops submitting new events; already queued SDK events may
finish sending. The platform property is allowlisted and unknown server-provided
strings are replaced with `other`.

The earlier documentation described an opt-out control that was absent from the
Settings implementation. Build 35 adds the actual control and regression coverage.
The bundled data-handling disclosure is [`../PRIVACY.md`](../PRIVACY.md); contact,
retention, public policy publication, and store labels still require completion.

## Implementation notes

- Integrated as the official `aptabase-swift` Swift Package, pinned exactly to
  **0.3.11** (see `docs/license.md` and `THIRD_PARTY_NOTICES.md`).
- `Analytics` is a `@MainActor` singleton (`Analytics.shared`). `start()` is called
  once from the app delegate; initializing the SDK performs no network I/O on its own.
- All emission goes through one private `track(_:_:)` gate that returns immediately
  when sharing is disabled — there is no other call into the SDK.
- Analytics lives entirely in the application layer. EmulatorKit and the cores never
  import it, consistent with the layering rules in `docs/coordination.md`.
