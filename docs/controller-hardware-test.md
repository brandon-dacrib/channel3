# Controller qualification on a physical Apple TV

A manual, interactive test pass for controller routing on real hardware. A
simulator build is **not** a substitute — this qualifies input ownership, the
gameplay/menu focus handoff, disconnect handling, and the button-remapping UI
(build 25) that only behave correctly against a real `GCController`.

This is the work behind **Next steps #1–#2** in
[`current-status.md`](current-status.md). It does **not** depend on the
per-platform mapping-schema change (see
[`controller-mapping-schema.md`](controller-mapping-schema.md)); run it against
today's global mapping to establish a baseline first.

## Environment

- **Device:** paired Apple TV 4K (3rd generation), "Living Room",
  `2689CF01-CD58-5851-8F83-F68421C44B03`.
- **Build:** the interactive app (TestFlight build or a Debug install), not the
  `coretest` XCTest bundle. Controller behavior is a UI/ownership property of the
  real app, so drive it by hand, not through `Scripts/test-tvos-device-cores.sh`.
- **Controllers to qualify (run the full matrix per controller):**
  - [ ] 8BitDo (the model that surfaced the Select/Options question) — record the
        exact model + firmware and its connection mode (Switch / D-input / X-input).
  - [ ] One console pad (DualSense or Xbox) as a second family for glyph/layout
        differences.
- **Content:** launch a real GB/GBC title from the paired RomM server (never a
  bundled ROM). GB/GBC is the first-playable target and needs only A, B, Start,
  Select, and the D-pad, so it exercises the core mapping without shoulders.

## What "pass" means

The connected object must expose an `extendedGamepad` profile and every element
the active mapping needs. tvOS input ownership is split: **gameplay uses direct
Game Controller input; library/settings/pause use tvOS focus routing**, and the
state machine must switch them atomically. The invariants below are the release
gate.

## A. Detection & the Raw Input Inspector

Open **Settings → Controller Settings**. The Raw Input Inspector shows `LAST
INPUT`, `LAST ELEMENT`, and `RAW EVENTS`.

- [ ] Header shows the controller as connected with the correct name/count.
- [ ] Press each face button, shoulder, trigger, and stick-click; confirm `LAST
      ELEMENT` names the physical element and `RAW EVENTS` increments.
- [ ] **Select/Options open question:** press the control you intend as `Select`
      (the `-`/View button). Record the raw callback count, the `LAST ELEMENT`
      name, and whether it registers at all. If it is absent, note the controller
      model and connection mode and test another mode. **Do not** treat a
      Share/Capture control as Select.
- [ ] Repeat for the `Start` control (`+`/Menu/Options).

## B. Button mapping UI (build 25)

Still in Controller Settings → **Button mapping** (maps the emulator face/shoulder
buttons `A/B/Y/X/L/R`; D-pad, stick, Start, and Select are set elsewhere).

- [ ] Change a face-button binding (e.g. swap A and B), launch the GB title, and
      confirm the in-game action follows the new binding.
- [ ] **Reset to defaults** restores A→A, B→B, Y→Y, X→X, L→L, R→R.
- [ ] Note today's UI states "Applies to every connected controller" — the mapping
      is global. Confirm that observed behavior matches (this is the limitation the
      per-platform schema will replace).

## C. In-gameplay input & the "B never exits" rule

Launch the GB/GBC title.

- [ ] D-pad up/down/left/right move as expected.
- [ ] A and B perform the GB A/B actions.
- [ ] Start and Select register in-game (GB uses both).
- [ ] **B (and every other face button) never leaves gameplay.** Mash B — the app
      must stay in the game.
- [ ] The only ways out are the **Exit shortcut chord** (default Menu + Options)
      and the **remote Back** route. Confirm each returns to the library.
- [ ] Save-state chord (default L + R shoulders) and load-state chord (default L +
      R triggers) fire once per press and are held back from the game while pressed.

## D. Focus handoff (gameplay ↔ menu)

- [ ] Exiting gameplay returns tvOS focus to the library cleanly (no dead focus,
      no stuck direct-input capture).
- [ ] Re-entering gameplay reclaims direct input; the D-pad drives the game, not
      focus.
- [ ] The Siri Remote can always reach the pause/exit route but is **not** a
      promised gameplay controller.

## E. Connect / disconnect / interruption

- [ ] Disconnect the controller mid-game: input **neutralizes** (no stuck held
      buttons) and the game does not keep receiving input.
- [ ] Reconnect: the app **does not auto-resume** merely because a controller came
      back — resuming is an explicit user action.
- [ ] With multiple controllers, connection order sets player order; disconnecting
      P1 promotes the next controller.
- [ ] Trigger a system interruption (e.g. Control Center / a system dialog) and
      confirm input neutralizes and does not resume on its own.

## Results capture

For each controller, record model + firmware + connection mode, then per section:
pass/fail and any deviation. File failures against the relevant Next step. The two
signals most worth capturing:

1. The Select/Options detection result (Section A) — resolves the long-standing
   8BitDo mapping question and tells us whether it is an app bug or an OS/controller
   exposure limit.
2. Any case where a face button leaves gameplay, or input fails to neutralize on
   disconnect — these are release-gate regressions.
