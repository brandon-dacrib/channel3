# Authentication and sessions workstream

## Mission

Deliver secure RomM 5 device pairing and a recoverable authenticated session on iPhone, iPad, and Apple TV.

## Owns

- Device-authorization state machine and polling behavior.
- Keychain credential/device identity storage and local disconnect.
- Capability derivation from granted scopes.
- Pairing, expiry, denial, revocation, and re-pair presentation.
- iOS browser handoff and tvOS QR/short-code presentation.

## Dependencies

- Foundation-owned server-origin normalization, transport, clock, and API types.
- Confirmed RomM 5 device-auth endpoint fixtures and rate-limit semantics.

## Start-now tasks

1. Build fixture cases for pending, slow-down, approved, denied, expired, malformed, and revoked states.
2. Specify state transitions independently of SwiftUI.
3. Define the Keychain record and migration/versioning strategy.
4. Design permission-aware behavior for partial scope approval.
5. Draft the iOS/iPadOS and tvOS pairing screen state tables.

## Handoff contract

Publish a read-only authenticated-session snapshot containing server origin, device identity, token availability, expiry metadata, and capabilities. Never expose bearer tokens directly to feature views.

## Completion gate

- Pairing succeeds against local-login and OIDC-backed RomM servers on physical Apple devices.
- Poll intervals, slow-down responses, cancellation, foregrounding, and expiry are deterministic under tests.
- Revoked credentials return to pairing without deleting iOS user downloads or unsynced saves.
- Apple TV pairing requires no password or long token entry.
