# Controller mapping persistence schema

**Status:** design proposal (2026-07-24). Implements the mapping half of
**Next steps #5, "Harden shared input architecture."** Refines the decision of
record in [`controller-support.md`](controller-support.md): *"Store Channel 3 mappings
by controller family… The first schema is per emulated system and controller
family."* Per-game mappings remain deferred.

## The question

Should a saved mapping be keyed **per core**, **per emulated system (platform)**,
or **per platform × controller family**? A user raised per-core. The answer is
**not per core** — key by the platform's button set and the controller family.

## Why not per core

A mapping is a relationship between an **emulator button set** and the **physical
controls** of a specific controller. The button set is a property of the *console*,
not the emulator implementation. `EmulatorKit` already normalizes every core to the
same `GameButton` enum (`primary/secondary/tertiary/quaternary/leftShoulder/
rightShoulder`), so two cores for the same platform present an identical mapping
surface — keying by core would duplicate it and strand a user's mapping the moment
a platform's core is swapped.

Worse, cores are **not** 1:1 with platforms. From `LibretroSession.swift`
`contentExtensions`:

| Core | Platforms it accepts | Button set |
|------|----------------------|------------|
| gambatte | `gb`, `gbc`, `dmg` | GB/GBC — no shoulders |
| **mgba** | `gba`, `gb`, `gbc` | **GBA has L/R; GB/GBC do not** |
| bsnes | SNES | A/B/X/Y + L/R |
| blastem | Genesis/Mega Drive | A/B/C (+X/Y/Z) |
| fceumm | NES | A/B |
| gearsystem | SMS/Game Gear | 1/2 |

A single per-core key for `mgba` would have to cover both a GBA layout (with
shoulders) and a plain GB layout (without) — the classic failure of per-core
keying. Per-platform avoids it: GBA and GB are distinct platforms with distinct
button sets, so they get distinct mappings even though one core runs both.

## Recommended key: button-set signature × controller family

Rather than the platform *name*, key on the **set of `GameButton`s the platform
exposes** (its "signature") crossed with the **controller family**.

- **Button-set signature** — e.g. GB and GBC both expose `{primary, secondary}`
  (+ D-pad/Start/Select handled separately), so they *automatically share* one
  mapping a user sets once. GBA adds `{leftShoulder, rightShoulder}`, so it stays
  separate. This gives gambatte's helpful GB/GBC merge without mgba's harmful
  GBA/GB merge — for free, with no special-casing.
- **Controller family** — physical A/B positions and glyphs differ (Nintendo vs
  Xbox vs PlayStation), so the same platform needs a distinct binding per family.
  Derive the family from `GCController` profile/capabilities and product category,
  **not** a marketing name or an undocumented hardware id (per
  `controller-support.md`).

If the signature abstraction proves surprising in UI ("why did changing NES also
change GB?"), fall back to keying by **platform id × controller family** and let
platforms with identical signatures copy defaults from each other. Same storage
shape; only the key differs.

## Current state (what changes)

Persistence today is **global** — one binding regardless of platform or controller.
In `ControllerInputProvider.swift`:

- `startBindingKey` / `selectBindingKey` — single `UserDefaults` keys.
- `buttonMapKey(for:)` — one entry per `GameButton`, no platform/family qualifier.
- `shortcutKey(for:part:)` — global gameplay-shortcut chords.
- The Button-mapping UI states "Applies to every connected controller."

## Proposed shape

- Introduce a `MappingScope` = (button-set signature | platform id) × controller
  family. Compute it from the active `LibretroSession.Core`/platform and the
  claimed `GCController`.
- Namespace every persisted key by `MappingScope`
  (`games.channel3.atv.controller.<scope>.<field>`). Migrate existing global values
  as the default for the first scope that loads (one-time, non-destructive).
- `ControllerInputProvider` loads/saves against the current scope; the mapping in
  memory is the resolved mapping for the active session's scope.
- **Decision needed:** are gameplay-shortcut chords (Exit / Save / Load) scoped
  too, or global? Leaning global — they are app actions, not console buttons — but
  confirm during implementation.
- Keep a `Codable` representation (both enums are already `Codable`) so a future
  cloud-sync of mappings (explicitly deferred today) has a stable format.

## Constraints & boundaries

- Owned by `EmulatorKit`; the app passes session/platform + claimed-controller
  context, not raw persistence. Record the cross-cutting key-format decision in
  [`coordination.md`](coordination.md) before code depends on it.
- Do not encode a single-player assumption into the schema — scope is per player
  slot even though only slot 1 is active in v1.
- Add mapping-resolution unit tests: signature grouping (GB≡GBC, GBA distinct),
  family separation, and the global→scoped migration.

## Sequencing

Run the hardware qualification pass
([`controller-hardware-test.md`](controller-hardware-test.md)) against today's
global mapping first, to baseline real-controller behavior. Then implement this
schema and re-run the Button-mapping and in-gameplay sections to confirm mappings
now track platform and controller family.
