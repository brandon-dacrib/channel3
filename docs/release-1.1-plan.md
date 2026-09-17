# Channel 3 1.1 plan — "more beautiful, more functional"

_Written September 17, 2026, the day after 1.0 (build 44) went to App Review.
Owner: maintainer. Status of each item lives in `current-status.md` once it
ships; this file is the plan, not the ledger._

1.0 proved the pipeline: pairing, library, ROM acquisition, saves, and 24
cores on a real Apple TV. 1.1 is about how the app *feels* on the sofa. The
theme is polish: fix the small things people notice in the first minute, give
the library a focus treatment worthy of the cover art, and close the
functional gaps that make a large library feel truncated.

## What is wrong with the two headline bugs

**The pairing QR code is not centered.** Two causes stack up in
`Channel3/App/ServerConnectionView.swift`:

- Pressing *Start Pairing* removes that button from the hierarchy as the
  state moves to `.waiting`. tvOS loses focus and picks the nearest focusable
  control, which is *Test Connection* at the top of the form. Focus drives
  scrolling on tvOS, so the view snaps back up and overrides the programmatic
  `scrollTo("pairing-section")`.
- The QR sits inside a card inside a long form. Even when the scroll lands,
  the layout was never designed to centre it.

**The selected game is not always on the top layer.** Every card uses
`.buttonStyle(.plain)`, which on tvOS renders the focused card as a lifted
white plate. Cards in a `LazyHStack`/`LazyVGrid` are drawn in order, so the
lifted card is overlapped by the sibling to its right or below (visible on the
build 44 simulator: the focused shelf card's plate is clipped by the next
card). The white plate also washes out cover art, which is the single biggest
reason the library looks less finished than the artwork deserves.

## Track 1 — a real card focus system (ships first)

Everything later depends on how cards look, so this goes first.

- **One custom focus style** for `GameCard`, `PlatformCard`, `CollectionCard`,
  the featured hero, and the settings rows: scale, soft drop shadow, a thin
  accent ring, and no white plate. Artwork keeps its colour when focused.
- **Raise the focused card** with `zIndex` so it always sits above its
  neighbours. This closes the "not on top" bug.
- **Generated placeholder covers** for games with no art: the title on a
  platform-tinted gradient instead of a flat blue rectangle with a controller
  glyph. Roughly half the review library is placeholders, so this changes the
  whole feel of a shelf.
- **Hero backdrop.** Stop upscaling a portrait box cover into a wide banner.
  Use the title screen or first screenshot RomM already sends (blurred) with
  the cover inset.
- **Platform card typography.** Long names shrink to 30 % while "DOS" is
  huge. Use a fixed two-line layout. Fix the "1 games" pluralisation while
  there.

## Track 2 — the small things

- **Pairing becomes a dedicated centred screen:** QR and code in the middle,
  *Cancel* focused by default, the address form left behind. Closes the QR
  bug properly instead of fighting focus.
- **ROM detail** gets the library's gradient and a blurred artwork backdrop
  instead of flat black, plus metadata chips (last played, rating, status).
- **Pause overlay** shows the cover and title and gains *Save Point* / *Load
  Save Point* buttons. Today those exist only as controller shortcuts, so a
  Siri Remote user has no way to reach them.
- Consistent section spacing; the sidebar connection pill truncates the
  hostname today.

## Track 3 — functional gaps found in the code

- **Browse paging.** Platform and collection browsing is capped at 80 games
  (`browse(platform:)` / `browse(collection:)` in
  `ServerConnectionCoordinator.swift`) with no paging. A 300-game NES library
  silently shows 80. Load further pages as the grid scrolls.
- **Sort and filter inside a platform:** name, recently added, last played;
  favorites, played, with saves. (Unplayed was dropped: RomM's ROM endpoint
  has no such filter, and a client-side filter would fight paging.)
- **Home shelves for Now Playing and Backlog.** The context menu already sets
  these flags on RomM; nothing displays them.
- **Save-state picker on the detail screen.** RomM can hold several states
  per game; the launch path offers only the newest.
- **Top Shelf extension** showing Continue Playing on the tvOS home screen.
  Deferred in the 1.0 plan (`channel3-Plan.md` §3.3) but the most visible
  polish an Apple TV app can ship. Ships as its own build after the rest of
  Track 3: it needs an extension target, an App Group entitlement, and
  changes to the dSYM/inventory gates.
- **Recapture App Store screenshots** against the review server — already
  logged as a 1.0.1 task in `legal/app-store-submission-pack.md`.

## Sequencing and verification

Three internal TestFlight builds, one per track, following
`release-workflow.md` for each. Track 1 first, since every later screenshot
depends on it.

- Focus, lift, and z-order must be checked on the real Apple TV. The
  simulator renders the focus engine differently and `tvos-ui-learnings.md`
  §6 already warns it cannot prove this class of change.
- Paging and sort get unit tests in `Packages/Channel3Shared`.
- The pairing screen gets a UI test asserting *Cancel* holds focus after
  *Start Pairing*.

## Out of scope for 1.1

CRT shaders, multiple server profiles, and hardware-rendered cores (N64, PSP)
stay deferred. None of them makes the app feel more finished, and the last
two need architecture the software frontend does not have.
