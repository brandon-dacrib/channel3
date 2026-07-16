# Current implementation status

**Updated:** July 16, 2026
**Scope:** tvOS emulator prototype with the first RomM 5 server-connection slice.

## Where the prototype is today

The repository contains a runnable Apple TV SwiftUI app and a shared Swift package
(`Packages/Romm5Shared`) for domain and emulator code. The prototype has proved the
basic on-device path for a source-built libretro core: local content, video frames,
controller input, and audio submission.

### Implemented

- Focusable tvOS library prototype with local Game Boy and Super Nintendo launch paths.
- Layered tvOS app icon using the established RomM mark, with small and large Apple TV
  icon stacks verified on the simulator Home screen and under focus.
- RomM server setup screen with persistent normalized origins, HTTPS-by-default URL
  handling, local-network permission text, and connection/error states.
- Automatic local discovery when no server is saved. The app probes `romm.local` and
  the local-DNS hostname `romm` over HTTPS, HTTP, and port 8080 with short bounded
  requests, then retains manual entry and a Find Automatically retry action.
- Discovery reads the current system DNS search-domain list supplied by DHCP and
  expands the single-label host `romm` into fully qualified candidates before trying
  the generic fallbacks. On the current LAN this yields `romm.dacrib.net`, preserving
  correct TLS hostname validation without embedding that domain in the app.
  See [`server-discovery.md`](server-discovery.md) for the complete algorithm, observed
  reverse-proxy/TLS behavior, verification procedure, and troubleshooting guidance.
- Open RomM 5 `/api/heartbeat` validation with tolerant response decoding. Only a
  successfully verified RomM 5.x origin is saved; authentication has not started yet.
- Shared `EmulatorKit` libretro host, including frame rendering, input polling, and
  audio-frame submission.
- SameBoy and Snes9x source integrations, with their notices recorded in
  [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md).
- A locally installed `.sfc` or `.smc` can be used for manual Super Nintendo testing.
  The app reads it from the simulator's Documents directory; it is not bundled,
  committed, or copied into the repository.
- RomM isotipo app asset with AGPL-3.0-only licensing and provenance recorded in the
  root license and third-party notice files.
- Controller settings UI for Start and Select bindings, manual selection, button
  detection, and a raw-input inspector.
- tvOS input ownership routing through a root `GCEventViewController`: gameplay uses
  direct Game Controller input, while library/settings use normal tvOS focus routing.
- The Apple TV remote remains the intended back/exit path during gameplay; gamepad B
  is routed to the emulator rather than used as app navigation.

### Controller debugging result

The original prototype created a separate `ControllerInputProvider` on several
screens. `GCExtendedGamepad.valueChangedHandler` is a single handler, so these screen
instances could overwrite one another and make the input inspector appear silent.

The app now owns one `ControllerInputProvider` for its full process lifetime and
injects it into library, settings, and game views. This is the correct ownership model
for both simulator and real Apple TV use.

The 8BitDo controller's Start control has been observed as the Game Controller `Menu`
element. The controller's apparent Select/Share-side control has not yet produced a
raw Game Controller callback in the simulator. macOS's screen-recording response to
that control is host-only simulator behavior, but a controller mode that does not
expose an Options/View element may also affect real Apple TV. This remains a hardware
qualification item, not an app-level mapping decision.

## Verification performed

On July 16, 2026:

- `swift test --package-path Packages/Romm5Shared` passed (12 tests), including server
  URL normalization, RomM heartbeat success/error coverage, and discovery on
  `romm.local:8080`.
- The complete Xcode scheme passed in the Apple TV Simulator: 1 app unit test and 5
  UI tests. UI coverage verifies automatic discovery success, manual validation and
  focus navigation, and all three gameplay routes at full-window size.
- The tvOS Debug app built successfully against the configured Apple TV Simulator,
  and the asset compiler accepted the layered app icon without warnings.
- The build now sets `ONLY_ACTIVE_ARCH = YES` for Debug. This prevents Xcode from
  compiling the app for `x86_64` while the local Swift package is built for the active
  Apple Silicon simulator architecture.
- The resulting app was installed and launched in the Apple TV Simulator. The app
  icon, focused icon treatment, library, and server setup screen were visually checked
  at 1080p.
- A live Apple TV Simulator UI test connected through automatic discovery to
  `https://romm.dacrib.net`, validated its real certificate and RomM 5.0.0 heartbeat,
  populated the FQDN, and rendered the connected state.

The current simulator target used for manual testing is Apple TV 4K (3rd generation),
tvOS 26.5. A simulator build is not a substitute for validation of controller routing,
audio output, timing, or lifecycle behavior on an actual Apple TV.

## Known gaps and risks

- No real Apple TV hardware validation yet. This is the release gate for controller
  behavior, audio output, video pacing, interruption handling, and deployed builds.
- The 8BitDo Select/Options mapping has not been confirmed. The app now has one
  listener, so the next test can distinguish an app bug from a controller/OS exposure
  limitation.
- Audio frames are submitted by the libretro host, but audible output has not been
  conclusively validated in the user's test environment.
- The controller implementation is a prototype, not yet the full
  `ControllerRegistry`/ownership state machine specified in
  [`controller-support.md`](controller-support.md).
- The app validates and remembers a RomM 5 server, but has no device authorization,
  metadata library, network acquisition, save synchronization, or tvOS session-file
  cleanup yet. A real-server connection still needs the user's RomM URL.
- Hostname discovery depends on the LAN resolving `romm` through a DHCP-provided DNS
  search domain or publishing `romm.local` through mDNS. A Docker
  `container_name: romm` alone is only a Docker-network name and does not advertise
  the host to Apple TV clients.
- Emulator tests cover the deterministic fixture and lifecycle preconditions, not a
  full real-core hardware matrix.

## Next steps

1. **Re-test controller capture in the updated simulator build.** In Controller
   Mapping, choose Detect Select and press the intended `-`/View control. Record the
   raw callback count, element name, and whether a binding is selected. If it remains
   absent, capture the exact controller model and test its supported connection/profile
   mode; do not treat the Share/Capture control as Select.
2. **Run the same controller test on a physical Apple TV.** Confirm A/B/X/Y, D-pad,
   Start, Select, remote Back, and the rule that B never exits gameplay. Exercise
   connect/disconnect and resume behavior.
3. **Finish the gameplay control plane.** Add an explicit pause overlay with Resume,
   Reset (with confirmation), Change Controller, and Exit. Keep the remote Back route
   available without allowing a gamepad face button to leave the app.
4. **Complete the audio/device spike.** Confirm audible output, route changes,
   interruption behavior, and repeated launch/exit stability on real Apple TV.
5. **Harden shared input architecture.** Replace the prototype provider with the
   registry, normalized snapshots, neutral-input latch, mapping persistence by
   controller layout family, and automated mapping tests described in
   [`controller-support.md`](controller-support.md).
6. **Add RomM device authorization.** Use `/api/auth/device/init` and
   `/api/auth/device/token`, show the verification code/URL, poll at the server-provided
   interval, store the resulting token in Keychain, and support revoke/sign-out.
7. **Build the permission-aware RomM library.** Fetch platforms and games only after
   device authorization, then add server-driven ROM acquisition, saves, and play-history
   sync in later slices.

## Local-content rule

Use only content you are authorized to use for manual testing. Real ROM files are
intentionally ignored by Git and must never be added to the app bundle, repository,
fixtures, or CI artifacts. Use the simulator Documents directory only for temporary
local testing.
