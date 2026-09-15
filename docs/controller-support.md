# Controller support plan

**Scope:** Channel 3 on tvOS 18.0 or later\
**First playable systems:** Game Boy and Game Boy Color\
**Status:** implementation plan; decisions marked "open" require a device spike\
**Research snapshot:** July 15, 2026

> **Renamed and descoped, September 14, 2026.** The project was renamed from
> romm5 to **Channel 3** (website channel3.games) and iOS/iPadOS support was dropped;
> Apple TV is the only supported platform. iPhone/iPad requirements and
> acceptance criteria below are retained as historical record and are no
> longer in scope.

## Recommendation

Build controller support once in `EmulatorKit`, behind a small normalized Game Boy input model that feeds the shared libretro frontend, and keep device discovery and platform presentation outside the libretro core. The first release is single-player:

- Accept any physical controller that the operating system exposes as a `GCController` with a `GCExtendedGamepad` profile. Do not maintain a product-ID allowlist.
- Treat Xbox, PlayStation, MFi, attached mobile controllers, Xbox Adaptive Controller, and compatible generic HID controllers as hardware families to qualify, not as separate input implementations.
- On iPhone and iPad, always provide touch controls and make a physical controller optional.
- On Apple TV, require an eligible physical controller before downloading or launching a GB/GBC ROM. The Siri Remote navigates the library and pause menu and can always open the pause/exit control plane, but it is not a promised gameplay controller.
- Use UIKit/tvOS focus routing for app and pause-menu UI, and raw GameController input only while gameplay owns input. A state machine must switch those paths atomically.
- Respect Apple's system-level and per-app controller remapping first, then apply Channel 3's system/action mapping. Store Channel 3 mappings by controller family, not by an undocumented hardware identifier.
- Pause and neutralize input on disconnect, interruption, or ownership change. Never auto-resume merely because a controller reconnects.

Apple's current Game Controller framework supports MFi, console controllers, and platform-specific inputs, exposes connections through `GCController`, and supports polling or callbacks through controller profiles ([Game Controller](https://developer.apple.com/documentation/gamecontroller), [Discovering game controllers](https://developer.apple.com/documentation/gamecontroller/discovering-game-controllers), [Handling input events](https://developer.apple.com/documentation/gamecontroller/handling-input-events)).

## Release boundaries

### Included in the first playable release

- One local player and one gameplay input owner.
- GB and GBC actions: Up, Down, Left, Right, A, B, Start, and Select.
- Emulator actions: Pause/Menu, Resume, Reset with confirmation, and Exit.
- Physical extended gamepads on all three platforms.
- Touch gameplay controls on iOS and iPadOS.
- Siri Remote navigation and pause/menu/exit access on tvOS.
- Connection/disconnection handling, controller claiming, local remapping, glyph-aware prompts, and accessibility validation.
- System controller customizations, including Buddy Controller where the OS presents it as one logical input.

### Deferred

- Local multiplayer, Game Boy link-cable emulation, and more than one in-game player.
- Keyboard, mouse, racing wheel, spatial-controller, and motion input.
- Controller haptics, adaptive triggers, lights, audio-jack routing, and controller battery UI.
- Cloud synchronization of controller mappings.
- Per-game mappings. The first schema is per emulated system and controller family.
- Siri Remote as a complete GB/GBC gameplay device.

The code must not encode the single-player limit into the core protocol: use a player slot even though only slot 1 is active in v1.

## Supported input classes

| Input class | iOS/iPadOS | tvOS | v1 treatment |
| --- | --- | --- | --- |
| Extended physical gamepad | Supported | Required for gameplay | Primary physical input; require `extendedGamepad != nil` and the elements needed by the active mapping |
| Attached/form-fitting controller | Supported and preferred by default | N/A | Same extended-profile path; prefer `isAttachedToDevice` when choosing an initial iPhone/iPad candidate |
| Xbox family, including Xbox Adaptive Controller | Supported when exposed by GameController | Supported when exposed by GameController | Common path; qualify representative devices on hardware |
| DualShock 4, DualSense, DualSense Edge | Supported when exposed by GameController | Supported when exposed by GameController | Common path; specialized subclasses are only for correct labels/glyphs or future optional features |
| MFi and compatible generic HID controllers | Supported when they expose the required profile/elements | Supported under the same rule | Capability-test the profile; never branch on marketing name alone |
| Arcade stick | Best effort if it exposes every required mapped element | Best effort under the same rule | Not a release claim until represented in QA |
| Touch controls | Required fallback | Not available | iOS/iPadOS presentation adapter feeding the same normalized input model |
| Siri Remote, physical or Control Center remote | UI/control plane only | Required UI/control-plane path | Navigate, select, go back, open/close pause menu, choose Resume or Exit; not eligible to claim Player 1 |
| Keyboard/mouse | Out of scope | Out of scope | May navigate system UI where tvOS/iPadOS already permits; never advertise as gameplay input |

Apple documents Extended, Micro, and Directional profiles through `GCSupportedGameControllers`; Directional represents the second-generation Siri Remote and Micro the first generation ([supported profile key](https://developer.apple.com/documentation/bundleresources/information-property-list/gcsupportedgamecontrollers)). Apple's current Apple TV guide explicitly lists DualShock 4, DualSense, Bluetooth Xbox, Xbox Elite Series 2, Xbox Adaptive, and MFi-compatible controllers, and documents controller profiles and Buddy Controller ([Use a game controller on Apple TV 4K](https://support.apple.com/guide/tv/use-a-game-controller-atvbc9f8f810/tvos)). Apple separately lists current supported [PlayStation controllers](https://support.apple.com/en-us/111100) and [Xbox controllers](https://support.apple.com/en-ca/111101).

"Supported" in Channel 3 means the connected object exposes the profile and semantic elements needed by the current mapping. It does not mean every optional feature of the hardware works. Apple's own guidance notes that support for lights, audio jacks, and other features varies by controller and app ([wireless controller guidance](https://support.apple.com/en-ie/111099)).

## Target configuration

Add the Game Controllers capability to both app targets. Xcode sets `GCSupportsControllerUserInteraction` and uses `GCSupportedGameControllers` to declare profiles; Apple recommends configuring this through Signing & Capabilities rather than editing generated project values by hand ([Configuring game controllers](https://developer.apple.com/documentation/xcode/configuring-game-controllers), [`GCSupportsControllerUserInteraction`](https://developer.apple.com/documentation/bundleresources/information-property-list/gcsupportscontrolleruserinteraction)).

Provisional profile order:

1. `ExtendedGamepad`
2. `DirectionalGamepad` on the tvOS target
3. `MicroGamepad` on the tvOS target

`ExtendedGamepad` is the only gameplay-eligible profile. The remote profiles declare the tvOS control-plane behavior; code must still reject them during gameplay claiming. Do not set `GCSupportsMultipleMicroGamepads` unless testing proves that Channel 3 needs to distinguish the physical Siri Remote from the Control Center Remote. Apple defines that key specifically to split those devices ([Game Controller configuration keys](https://developer.apple.com/documentation/gamecontroller)).

Do not recommend a controller in iOS App Store metadata: touch is a complete alternative. Revalidate tvOS store metadata in the release spike. Apple's current `GCRequiresControllerUserInteraction` reference describes iOS recommendation and visionOS requirement, while the current HIG still discusses a tvOS Controller Required badge; this documentation mismatch is an explicit release question ([property-list reference](https://developer.apple.com/documentation/bundleresources/information-property-list/gcrequirescontrolleruserinteraction), [Game controls HIG](https://developer.apple.com/design/human-interface-guidelines/game-controls)).

## GameController architecture

```text
GCController notifications        Touch presentation
           |                              |
           v                              v
  ControllerRegistry              TouchInputSource
           |                              |
           +--------- InputRouter --------+
                         |
                  MappingResolver
                         |
                GameBoyInputSnapshot
                         |
       EmulatorSession / libretro input bridge
                         |
                SameBoy libretro core

SwiftUI or UIKit focus <---- InputOwnershipCoordinator ----> direct GC input
```

### `ControllerRegistry`

A `@MainActor` service owned for the app process:

- Seeds itself with `GCController.controllers()` at launch.
- Observes `.GCControllerDidConnect` and `.GCControllerDidDisconnect`.
- Publishes immutable descriptors for UI: session ID, display name, `productCategory`, attached status, available profile, available semantic elements, player assignment, and whether system remapping is active.
- Keeps the `GCController` instance private to the service/input adapter.
- Installs and removes all handlers symmetrically; no view directly owns notification observers or profile handlers.
- Treats `vendorName` as display text only. It is not a durable identifier.
- Filters touch/virtual-controller instances from the physical-controller chooser.

Apple says apps must inspect already-connected controllers and observe both connect and disconnect notifications; it also recommends preferring an attached controller when several are present ([Discovering game controllers](https://developer.apple.com/documentation/gamecontroller/discovering-game-controllers)).

### `InputSource` and normalized state

Define a core-independent source protocol that can supply one immutable state per emulation step:

```swift
struct GameBoyInputSnapshot: Sendable, Equatable {
    var pressed: GameBoyButtons
    var sequence: UInt64
    var timestamp: ContinuousClock.Instant
}

struct GameBoyButtons: OptionSet, Sendable {
    // up, down, left, right, a, b, start, select
}

protocol GameplayInputSource: Sendable {
    func snapshot() -> GameBoyInputSnapshot
    func neutralize()
}
```

The actual implementation may use a lock-protected or atomic bitset at the audio/emulation boundary; it must not await the main actor from the emulation loop. Never pass `GCController`, UIKit objects, or SwiftUI state into the libretro frontend or core.

Use the modern `GCController.input`/physical-input snapshot path where the iOS 18 SDK and real-device spike confirm the required semantic elements. Capture coherent state rather than reading several live elements independently: Apple documents polling as appropriate for a fixed game loop and explains that `capture()` avoids values changing between separate reads ([Handling input events](https://developer.apple.com/documentation/gamecontroller/handling-input-events)). The libretro `retro_input_poll`/`retro_input_state` bridge reads the normalized snapshot; GameController callbacks, if used, only update that state on a dedicated serial handler queue.

Rules for normalization:

- Digital D-pad wins over a thumbstick when both are active.
- The left thumbstick is an optional D-pad alias with a configurable fixed dead zone; v1 default: 0.5 after device testing.
- Simultaneous Up+Down or Left+Right resolves to neutral for that axis.
- Face/menu actions trigger on the pressed edge where appropriate. Reset and Exit are never level-triggered gameplay bits.
- Every owner transition and disconnect writes a neutral snapshot before handlers are removed.
- On resuming gameplay, ignore the selection button until every gameplay control returns to neutral, preventing the Resume press from reaching the ROM.

### Input ownership and focus boundary

Implement one `InputOwnershipCoordinator` state machine:

| State | Direct GameController input | UI responder/focus input | Emulator |
| --- | --- | --- | --- |
| `library` | Off | On | Stopped |
| `gamePreflight` | Claim gesture only | On | Stopped |
| `playing` | On for assigned physical controller; remote control-plane handler only | Off inside gameplay host | Running |
| `paused` | Off after neutralization | On for focused pause overlay | Paused |
| `interrupted` | Off after neutralization | On for recovery UI if foreground | Paused and save flushed |
| `stopping` | Off | On for progress/error UI | Stopping; save flush/sync in progress |

On tvOS, host gameplay in a `GCEventViewController` subclass bridged into SwiftUI. Set `controllerUserInteractionEnabled = false` only in `playing`, which sends events to GameController profiles; set it to `true` for the library and pause overlay so UIKit/tvOS focus owns them. Apple states the responder chain and GameController profile cannot process the same input simultaneously and provides exactly this switch for tvOS ([`GCEventViewController`](https://developer.apple.com/documentation/gamecontroller/gceventviewcontroller), [`controllerUserInteractionEnabled`](https://developer.apple.com/documentation/gamecontroller/gceventviewcontroller/controlleruserinteractionenabled)).

The same gameplay host can be used on iOS/iPadOS to keep lifecycle behavior aligned, but the tvOS routing spike is the release gate. State changes must occur on the main actor in this order:

1. Pause the core when leaving `playing`.
2. Neutralize the input source.
3. Change event routing.
4. Install/remove handlers.
5. Move or restore UI focus.
6. Resume only after an explicit Resume action and a neutral-input latch.

No invisible focusable controls may remain behind the gameplay surface. When returning to the library, restore the ROM detail/grid focus that launched the game.

## Controller claiming and player assignment

GB/GBC v1 supports Player 1 only.

### Initial choice

At Play preflight:

1. Build the eligible list from connected physical controllers with an extended profile and all required mapped elements.
2. If exactly one is eligible, show it as selected.
3. On iOS/iPadOS, prefer an attached eligible controller; otherwise prefer the most recently active eligible controller.
4. If several are eligible on tvOS, show "Press any button on the controller you want to use." Do not let a Siri Remote claim gameplay.
5. Assign the claimed controller `playerIndex = .index1`; set unused controllers to `.indexUnset` when Channel 3 no longer uses them.
6. Begin the tvOS ROM download only after a controller is ready. This avoids acquiring a session ROM the user cannot play.

Apple defines `playerIndex` as the player association and notes that it can illuminate the corresponding controller LED ([`playerIndex`](https://developer.apple.com/documentation/gamecontroller/gccontroller/playerindex)). `GCController.current` may inform the initial suggestion, but an explicit claim wins.

### Multiple controllers

- Only the assigned controller feeds Player 1 during gameplay.
- Unassigned controllers may navigate UI only when the UI owns input; they cannot inject gameplay or steal ownership.
- A new connection never replaces the active controller automatically.
- A "Change Controller" pause-menu action neutralizes the old owner, clears its player index, then enters claim mode.
- Buddy Controller is accepted as the logical controller the OS presents. Channel 3 must not try to split or independently assign its paired physical devices.

Apple TV currently supports up to four Bluetooth game controllers, but only one when a Bluetooth audio accessory is also in use, so multi-controller assumptions must be tested with audio routes ([Apple wireless-controller guidance](https://support.apple.com/en-ie/111099)).

### Disconnect and reconnect

When the assigned controller disconnects:

1. Pause on the same frame boundary or earliest safe core boundary.
2. Neutralize all GB inputs to prevent a stuck direction/button.
3. Atomically flush the battery save using the gameplay lifecycle service.
4. Change to `interrupted` and show an accessible reconnect overlay naming the disconnected controller.
5. On iOS/iPadOS offer "Continue with Touch", "Choose Controller", and "Exit". On tvOS offer "Choose Controller" and "Exit"; the remote operates the overlay.
6. Never resume on connection alone. Require an explicit claim and Resume.

A reconnecting object may not have a documented stable hardware identifier. It may be suggested when its profile/category/display name match the session descriptor, but the user still confirms it by pressing a button. If no controller returns, the paused session remains safe and exit performs the normal save/sync/cleanup flow.

Also pause and neutralize on app backgrounding, audio/session interruption that suspends emulation, screen lock, route loss that prevents correct play, and any transition that gives UI focus ownership. Duplicate notifications must be idempotent.

## Default GB/GBC mapping

Use controller-position semantics, then display the connected controller's real labels/glyphs:

| GB/GBC action | Default extended-gamepad input |
| --- | --- |
| Up/Down/Left/Right | D-pad; left thumbstick as an optional alias |
| A | Bottom face button (`buttonA` semantic position) |
| B | Right face button (`buttonB` semantic position) |
| Select | Left face button (`buttonX` semantic position) |
| Start | Top face button (`buttonY` semantic position) |
| Pause/Menu | Primary Menu button |

This layout keeps Pause/Menu aligned with Apple's expected controller UI behavior and avoids a chord or timed hold. Apple says that outside gameplay Menu opens settings or pauses, Home is reserved for system controls, A activates, B goes back, and D-pad/thumbsticks move selection ([Game controls HIG](https://developer.apple.com/design/human-interface-guidelines/game-controls)). Never bind the Home/logo button.

`buttonOptions`, shoulders, and triggers remain available for user remapping but have no gameplay default. Reset and Exit appear as pause-menu actions rather than direct default buttons, preventing accidental save-affecting exits. Reset requires confirmation. Exit uses the normal save, sync, and tvOS artifact-cleanup lifecycle.

## Pause, menu, and exit behavior

### Physical controller

- Press Menu during play: pause immediately and open the in-game menu.
- In the pause menu, normal platform navigation applies: A/select activates; B/back closes the overlay and resumes; D-pad/thumbstick changes focus.
- Resume: explicit button action, route ownership back to gameplay, wait for neutral, then resume.
- Exit: choose Exit Game; show save/sync state, stop the core, release the session files, then return to the launching ROM with focus restored.
- Home/logo remains entirely system-owned.

Do not use the deprecated `controllerPausedHandler`; bind the Menu element through the current physical input/profile API and maintain the explicit ownership state.

### Siri Remote on tvOS

The remote is always sufficient to browse, start pairing, cancel download, operate recovery UI, pause, and exit. It is not sufficient to claim Player 1 or start GB/GBC gameplay without a physical extended controller.

- In library and overlays, leave the remote on the normal tvOS responder/focus path.
- During play, Back opens the pause menu. Play/Pause may also open the pause menu if physical-device testing shows consistent behavior across supported remotes; it must not be the only escape.
- When the pause menu is open, Back closes it and resumes, matching the tvOS convention.
- Exit is a focusable menu command, not a double-Back shortcut.
- Press-and-hold Back and the TV/Home button remain system behaviors.

Apple's current remote HIG explicitly recommends that Back open an in-game pause menu during active gameplay and that Back close that menu and resume; it also reserves press-and-hold Back for returning Home ([Remotes HIG](https://developer.apple.com/design/human-interface-guidelines/remotes)). The second-generation remote can appear as a `GCDirectionalGamepad`, but Channel 3 uses that only for the control plane ([second-generation Siri Remote integration](https://developer.apple.com/documentation/gamecontroller/letting-players-use-their-second-generation-siri-remote-as-a-game-controller)).

## Remapping and persistence

### Composition order

There are two mapping layers:

1. **System customization.** Respect global and per-app controller profiles configured in iOS/iPadOS/tvOS Settings. Do not attempt to reverse or silently override them.
2. **Channel 3 mapping.** Convert the semantic GameController elements received after system customization into emulator actions.

GameController exposes `hasRemappedElements`, physical-to-alias lookup, and `GCControllerUserCustomizationsDidChange`; Apple instructs apps to update their UI when customization changes ([`GCPhysicalInputProfile`](https://developer.apple.com/documentation/gamecontroller/gcphysicalinputprofile), [customization notification](https://developer.apple.com/documentation/gamecontroller/gccontrollerusercustomizationsdidchangenotification)). On that notification, pause if playing, neutralize state, rebuild displayed glyphs/mapping resolution, and ask the user to Resume. This prevents a held control from changing meaning mid-frame.

### Local schema

Persist a versioned, Codable value in UserDefaults through a repository abstraction:

```text
ControllerMappingRecord
  schemaVersion
  emulatedSystemFamily       // gameBoy, shared by GB and GBC initially
  controllerLayoutFamily    // xbox, playStation, mfi, genericExtended
  bindings[action]          // semantic GC input name
  leftStickEnabled
  analogDeadZone
  modifiedAt
```

Do not key persistence by `GCController` object identity, `vendorName`, Bluetooth address, or serial number. `productCategory` can classify known layout families; fall back to `genericExtended`. Keep persistence local per Apple device in v1. Reset-to-default must remove the relevant record, not write a duplicate default.

The remapping screen must:

- Be operable by touch, controller, Siri Remote, VoiceOver, and Switch Control where applicable.
- Capture one input at a time only after all controls are released.
- Detect conflicts and offer Swap, Replace, or Cancel.
- Require bindings for all eight GB controls before saving.
- Preserve at least one accessible path to Pause/Menu. On tvOS the Siri Remote Back action is a fixed escape path; it is not remappable by channel3.
- Never offer Home/logo as a binding.
- Show action names plus device-appropriate symbols/labels, not color alone.
- Provide Test Mapping without launching a ROM and Reset to Defaults.

Apple recommends matching the connected controller's labeling scheme and provides controller-related SF Symbols ([Game controls HIG](https://developer.apple.com/design/human-interface-guidelines/game-controls)). The UI should derive prompts from the active physical-to-semantic mapping rather than hard-code "A button."

## Accessibility requirements

- Preserve system remapping and Buddy Controller support. Apple describes Buddy Controller as combining two controllers into one logical player input and lists Xbox Adaptive Controller as supported on Apple TV ([Apple TV controller guide](https://support.apple.com/guide/tv/use-a-game-controller-atvbc9f8f810/tvos)).
- Do not require simultaneous chords, rapid repeated presses, or long holds for any required action.
- Every gameplay session has a single-press route to the pause menu: visible touch Pause on iOS/iPadOS, controller Menu, and Siri Remote Back on tvOS.
- Announce controller connection, disconnection, claim success, mapping conflicts, and save/sync status through accessibility notifications without repeatedly stealing VoiceOver focus.
- Pause when an accessibility or system overlay takes gameplay input ownership; never continue behind a modal.
- Pause/reconnect/mapping screens use semantic controls, logical focus order, VoiceOver labels/hints, Dynamic Type where supported, sufficient contrast, and no color-only state.
- tvOS focus is visible without relying solely on scale/motion, and honors Reduce Motion.
- Touch controls use at least 44-by-44-point frequent targets, visible pressed state, and optional sound/haptic feedback. Offer left-handed layout, opacity, size, and position adjustments. Apple recommends at least 44-by-44 points for frequent touch controls and visible/tactile press feedback ([Game controls HIG](https://developer.apple.com/design/human-interface-guidelines/game-controls)).
- Keep system-level UI reachable with Switch Control. Apple's accessibility guidance notes that Switch Control can use separate hardware or game controllers, and advises familiar, consistent interactions ([Accessibility HIG](https://developer.apple.com/design/human-interface-guidelines/accessibility)).
- Add text beside unfamiliar glyphs in setup and recovery screens. Do not assume a user can identify a control by symbol, color, vibration, or audio alone.
- Accessibility acceptance applies to Channel 3 UI and control configuration. Do not claim that arbitrary emulated game content itself is VoiceOver-accessible.

## Testing strategy

### Automated tests

Unit-test without hardware using protocol fakes and captured normalized fixtures:

- Eligibility for extended, directional, micro, virtual-touch, missing-profile, and missing-element controllers.
- Default mappings for each layout family and schema migration/reset.
- System-remap plus channel3-remap composition.
- D-pad/thumbstick priority, dead zone, impossible opposite-direction neutralization, and pressed-edge behavior.
- Ownership state transitions, including duplicate/out-of-order lifecycle events.
- Claiming, player-index release, owner replacement, and unassigned-controller isolation.
- Disconnect neutralization and no-auto-resume.
- Resume-button suppression until all inputs are neutral.
- Mapping conflict validation and unbindable Home/system inputs.
- Play-duration exclusion while paused/interrupted.
- Exit always invokes save flush before core teardown and file cleanup.

Integration-test the gameplay host with a fake controller source and a stub EmulatorKit/libretro session. UI-test focus and overlays with injected registry states; do not make CI depend on Bluetooth pairing.

### Physical-device matrix

Run on the 18.0 baseline and the latest supported OS release at ship time. Simulator tests supplement but do not replace physical controller tests.

| Dimension | Required coverage |
| --- | --- |
| iPhone | Oldest supported performance class and current device; touch only; Bluetooth extended controller; attached/form-fitting controller if available |
| iPad | Compact/full-screen and multitasking layouts; touch; Bluetooth extended controller |
| Apple TV | Oldest supported Apple TV and current Apple TV 4K; second/third-generation Siri Remote as available; Control Center Remote |
| Xbox | One current Bluetooth Xbox controller; Xbox Adaptive Controller or documented accessibility lab coverage |
| PlayStation | DualShock 4 and DualSense; add DualSense Edge when lab access permits |
| MFi/generic | At least one MFi controller and one non-console extended-profile controller |
| Accessibility | System button remap, per-app remap, Buddy Controller, VoiceOver, Switch Control, Reduce Motion, increased contrast |
| Audio coexistence | HDMI audio, Bluetooth audio with one controller, controller connect/disconnect during route changes |

For every representative controller, cover:

1. Connected before launch, connected at preflight, disconnected during play, reconnected, forgotten/unpaired, and powered off.
2. Multiple eligible controllers and deliberate Player 1 claiming.
3. Library navigation, game download preflight, playing, pause-menu navigation, remapping, exit, and focus restoration.
4. System default mapping, system per-app mapping, Channel 3 custom mapping, and both layers together.
5. Background/foreground, Control Center/system overlay, sleep/wake, audio interruption, and twenty launch/exit cycles.
6. Thirty-minute gameplay soak with no stuck input, duplicate action, handler leak, focus leak, save corruption, or continuing play after disconnect.

Record controller model, firmware, connection type, OS build, product category, profile, and mapping configuration with every controller bug. Never include ROM names or save contents in telemetry.

## Parallel implementation work packages

Each package has an explicit ownership boundary so agents can work independently after the interfaces in C1 are agreed.

### C0 — Capability and routing spike

**Owner area:** disposable app-target code and ADR; no emulator-core changes.\
**Deliverables:** Game Controllers capability/profile configuration; SwiftUI-hosted `GCEventViewController`; real Apple TV proof switching between focus and direct input; Siri Remote Back pause proof; findings for the tvOS App Store declaration.\
**Gate:** a controller press reaches exactly one of focus or gameplay in every state on a physical Apple TV.

### C1 — EmulatorKit input contracts

**Owner area:** `EmulatorKit` normalized types/protocols and pure tests.\
**Deliverables:** `GameBoyButtons`, `GameBoyInputSnapshot`, player slot, gameplay/emulator commands, `GameplayInputSource`, neutralization semantics, fake source.\
**Dependencies:** none after naming review.\
**Consumers:** C2, C3, C5, C6, and the libretro input bridge.

### C2 — Controller registry and device adapters

**Owner area:** shared GameController integration; no SwiftUI screens.\
**Deliverables:** registry, descriptors, notifications, profile/element eligibility, physical source adapter, handler lifecycle, system-customization observation, test doubles.\
**Dependency:** C1 protocol.\
**Must not own:** focus routing, persistence UI, or emulator lifecycle.

### C3 — Ownership, claiming, and lifecycle

**Owner area:** gameplay-session orchestration and tvOS/iOS host bridge.\
**Deliverables:** ownership state machine, `GCEventViewController` routing, Player 1 claim/release, disconnect/interruption transitions, neutral-input resume latch, focus restoration hooks.\
**Dependencies:** C0 findings, C1, C2.\
**Coordinates with:** save/session cleanup owner through existing lifecycle protocols rather than direct file access.

### C4 — Mapping repository and resolver

**Owner area:** pure mapping logic and UserDefaults repository; no device discovery.\
**Deliverables:** defaults, layout-family classifier input contract, versioned persistence, resolver composition, migration/reset, conflict validation, glyph metadata model.\
**Dependency:** C1 action/input naming.\
**Can proceed in parallel with:** C2 and C3.

### C5 — Mapping and controller UI

**Owner area:** shared settings feature with iOS/iPadOS and tvOS presentations.\
**Deliverables:** controller list/status, claim UI, remapping capture, conflict UI, test-mapping screen, device-aware prompts, accessibility labels.\
**Dependencies:** C2 descriptors and C4 repository/resolver.\
**Must not write:** profile callbacks directly.

### C6 — iOS/iPadOS touch adapter

**Owner area:** mobile gameplay overlay only.\
**Deliverables:** D-pad, A/B, Start/Select, Pause; layout customization; pressed feedback; left-handed preset; normalized C1 source; coexistence with physical controller.\
**Dependency:** C1.\
**Spike choice:** compare Apple's Metal-oriented Touch Controller framework, whose controls surface as a `GCController`, with a custom overlay before choosing ([Touch Controller](https://developer.apple.com/documentation/TouchController)).

### C7 — Pause, reconnect, and exit presentation

**Owner area:** gameplay overlays and platform focus/touch presentation.\
**Deliverables:** pause menu, reconnect/change-controller overlay, explicit resume/exit, save/sync status, remote behavior, focus restore identifiers.\
**Dependency:** C3 state/actions; uses save state through an injected view model.

### C8 — Qualification harness

**Owner area:** fakes, integration/UI tests, test plans, and device result records.\
**Deliverables:** automated suite above, physical-device checklist, controller fixture recorder that stores no sensitive gameplay data, soak/fault test scripts.\
**Can begin with:** C1 fakes and C0 spike.

Integration rule: agents may add implementations behind agreed protocols, but only the C1/C3 owners change normalized input or ownership-state public interfaces. Cross-package API changes require a short coordination note before merge.

## Acceptance criteria

Controller support is complete for the first playable release only when all of the following are true:

- Any connected, system-supported controller with an extended profile and required elements can be claimed without a model-specific code path.
- Representative Xbox, PlayStation, MFi, attached-controller, and accessibility configurations pass the physical matrix.
- iPhone/iPad can launch, play, pause, resume, remap, and exit a GB/GBC game using touch alone.
- Apple TV never begins the play-driven ROM download until an eligible gameplay controller is ready.
- Siri Remote can complete every tvOS UI, cancellation, reconnect, pause, and exit path but cannot accidentally claim Player 1.
- In all routing states, one physical press is delivered to either UI focus or emulator input, never both.
- Default mappings make all eight GB inputs and Pause available without a chord or hold.
- App prompts reflect system remapping and the active controller's labels/glyphs.
- Channel 3 mappings survive relaunch, migrate safely, reset cleanly, and never rely on controller object identity.
- Disconnect/background/ownership change pauses, clears every pressed bit, flushes the battery save, and never auto-resumes.
- Resume does not leak the selecting press into the emulated game.
- An unassigned second controller cannot affect gameplay or steal ownership.
- Pause time is excluded from play duration; Exit follows the save/sync/session-artifact cleanup contract.
- tvOS focus returns to the launching ROM after exit and remains visible and usable with Siri Remote, controller, VoiceOver, and Switch Control.
- Thirty-minute soak and twenty launch/exit cycles show no stuck input, duplicate handlers, focus leakage, controller-retention leak, crash, or save corruption.

## Risks and mitigations

| Risk | Impact | Mitigation/gate |
| --- | --- | --- |
| tvOS focus and direct input both receive an event | Accidental navigation or duplicate gameplay action | C0 physical-device gate; single ownership state; `GCEventViewController` routing tests |
| Remote behavior differs by generation or Control Center Remote | User loses pause/exit path | Test each available category; Back is mandatory path; remote is never gameplay owner |
| Controller reconnect lacks stable identity | Wrong device silently takes Player 1 | Session-only descriptors; explicit press-to-claim; never persist object/vendor identity |
| System and Channel 3 mappings compose unexpectedly | Prompts/actions disagree | Observe customization changes; pause/neutralize; resolver tests; physical per-app-remap matrix |
| Bluetooth audio reduces Apple TV controller capacity | Multi-device setup fails | Single-player v1; include Bluetooth-audio case; show actionable system guidance |
| Callback/thread race leaves stuck input | Uncontrolled movement or core instability | Coherent snapshots/atomic bitset; neutralize on every transition; lifecycle fuzzing |
| SwiftUI host obscures UIKit first-responder/focus behavior | Remote/controller cannot navigate overlay | Isolate UIKit gameplay host; C0 proof before production integration |
| Product-specific button layout differs | Incorrect instructions | Semantic elements plus active device glyph/alias lookup; no marketing-name behavior branches |
| Touch framework constrains branded/custom layout | Poor mobile controls | C6 comparison spike; normalized source keeps presentation replaceable |
| Core or save work blocks the main actor during pause | Missed input and unsafe exit | core command boundary off main actor; atomic save flush; measured pause latency |

## Open questions

1. Does the current tvOS App Store submission flow expose a reliable "controller required" declaration despite the current property-list documentation omitting a tvOS platform key? Resolve in C0/App Store Connect before release metadata is frozen.
2. Should tvOS Play/Pause duplicate Back as Pause, or retain a secondary behavior? Default to duplicate Pause only after remote-generation testing.
3. Does the Touch Controller framework offer enough visual/layout control for Channel 3, or should the mobile target use a custom SwiftUI/UIKit overlay?
4. What left-thumbstick dead zone feels correct across the qualification devices? Start at 0.5 and decide from the device spike.
5. Should app-level mappings be shared by GB and GBC as one family (recommended) or separate them before persistence ships?
6. Which non-console MFi/attached controller and accessibility hardware will be continuously available in CI/device-lab rotation?
7. At what cadence does the SameBoy libretro core call `retro_input_poll`/`retro_input_state`, and should the frontend snapshot GameController input once per `retro_run`? The normalized contract stays the same, but C1 must choose the lowest-latency thread-safe bridge.
8. Does system per-app remapping already produce the desired device-specific glyph alias for every qualified controller, particularly generic HID and Buddy Controller? Validate before finalizing prompt rendering.
9. Should an iOS player be allowed to mix touch and a physical controller simultaneously, or should the most recently intentional source own gameplay? Recommended initial behavior: one owner at a time, with an explicit "Continue with Touch" transition.

Unless a spike changes them, the recommendations at the top of this document are the implementation defaults.
