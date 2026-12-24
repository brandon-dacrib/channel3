# tvOS interface learnings

What building the ten-foot interface actually taught us, as opposed to what the
SwiftUI documentation implies. Read it before changing any screen that combines
focusable controls with content that arrives asynchronously — search, browse
grids, anything with a text field.

Written after "search is not functional in the Apple TV app" turned out to be a
focus-ownership bug that every automated test in the project was structurally
incapable of catching.

## 1. A text field must not share a lazy container with the content it filters

This is the defect that made search unusable, and it is the one most likely to
be reintroduced.

The Search screen was a single `ScrollView` wrapping a `LazyVStack` that held,
in order: the section header, the search field, and the results. That reads
naturally and looks correct in a preview. On device it meant that every batch of
arriving results relaid out the lazy stack and re-identified the field inside
it — while the tvOS keyboard was up and owned by that field. Focus moved, the
keyboard dismissed, and typing stopped after a letter or two. The user-visible
symptom was "search doesn't work"; nothing was wrong with the query, the
network, or the results.

**The rule:** a focusable control that owns the keyboard belongs in a container
whose structural identity cannot change as a result of the data it drives. Put
the field in a fixed header outside the `ScrollView`, and let only the results
scroll. If the field and the results must share a parent, that parent has to be
an eager `VStack` where the field keeps a constant position among its siblings —
never a `LazyVStack`, and never behind a `switch` that swaps view types.

This generalizes past text fields. Any time focus is lost unexpectedly on tvOS,
suspect that something re-identified the focused view's ancestors, and look for
laziness or a type-changing branch above it.

## 2. Never render `EmptyView` for a loading state that replaces visible content

The same screen rendered `EmptyView()` while `.searching`. Combined with a
per-keystroke request, the grid blanked on every letter and refilled a moment
later. Even after the focus bug is fixed, that alone reads as broken.

A loading state has three cases and they are not interchangeable: nothing has
been asked yet (show an invitation), something is in flight and we have stale
results (keep showing them), something is in flight and we have nothing (show
progress). Only the third is a spinner, and none of them is blank.

Corollary that matters more than it sounds: **never show "no results" while a
request is outstanding.** It is a claim the app cannot support yet, and against
a per-keystroke query it flickers on and off constantly. Gate the empty-state
message on a settled state, not merely on an empty collection.

## 3. Do not insert or remove views beside a focused control

The progress spinner originally appeared inside the field's `HStack` via `if`.
That changes the row's layout mid-keystroke, moving the field the user is typing
into. Reserve the space unconditionally and toggle `opacity` instead. The layout
is then constant regardless of state.

## 4. The keyboard emits one change per key — answer it locally

`onChange` on a tvOS text field fires per character. Treating each one as a
server round trip is what makes search feel like a web page instead of a filter,
and debouncing only makes the delay less frequent, not absent.

The layered approach the app now uses, cheapest first:

- **An on-device index.** A RomM library is a few thousand rows of text. Pull it
  once in the background after the library loads and every keystroke is answered
  from memory. This is the tier that actually makes search feel instant.
- **An LRU cache of terms already searched.** Backspacing to widen a query is
  the common motion; it must not re-query.
- **Local narrowing of the closest cached prefix.** Every match for a term is
  also a match for its prefixes, so filtering the prefix's results locally is a
  correct approximation to show while the authoritative request is in flight.
- **A short debounce, and a stale-response guard.** Cancellation alone is not
  enough: check that the response still belongs to the term the user is on
  before publishing it.

Bound the index deliberately. A `RomMGame` carries its summary text and file
list, so it is kilobytes per title; the cap exists to protect memory on a device
where this app already bounds its artwork cache, and past the cap the server's
paginated query is the correct fallback rather than an error.

## 5. Decode images at the size they are drawn, off the main actor

Two independent faults, both of which show up worst on a screen that fills a
grid at once:

**Decoding on the main actor starves the focus engine.** A `@MainActor`
coordinator that calls ImageIO inline decodes every cover on the thread that has
to keep focus responsive. Hand the decode to a detached task; only the cache
write needs the actor.

**One decode size for every surface is the wrong size for most of them.** Cover
art drawn at 210pt on a card and at 360×480pt on the detail screen is not the
same image. Decoding everything at detail resolution costs several times the
memory a card can use, and — this is the part that looks like a different bug —
a full page of results evicts itself from the cache while the user is still
scrolling it, so covers reload continuously. Key the cache by size as well as
path and let each surface ask for what it draws.

Also de-duplicate in-flight requests. Cards appear, scroll away, and come back;
without a shared task map, each pass is another download of an image already on
its way.

When bounding such a cache, let the byte cost be the real limit and set the
count limit high enough that it is only a backstop. A count limit tuned below a
screenful silently turns the cache into a thrash generator.

## 6. What the simulator cannot prove

The simulator validates layout, logic, and state machines. It does **not**
validate focus movement, keyboard ownership, or anything about how the Siri
Remote and the focus engine interact — which is precisely the class the search
bug belonged to. A screen can pass every unit test, build clean, and be unusable
in the living room.

Unit-test the parts that are honestly testable — extract the decision logic
(cache hit, narrowing, ranking, eviction) into pure types and cover them
properly, as `LibrarySearchTests` does. Then say plainly in the release notes
that the focus behavior is unverified until someone has typed on the actual
device. Do not let a green suite imply more than it covers.

## 7. Focus-driven video: debounce it, allow one player, and release on focus loss

RomM can scrape a gameplay clip per title (`path_video`, an MP4 of several
megabytes). Playing it over a card the moment focus lands is a trap on tvOS: a
swipe across a shelf moves focus through every card in between, and each one
would open a stream, allocate a decoder, and start buffering before focus has
even settled. The shelf then stutters exactly when it should feel instant.

The rules that keep it fast, as implemented by `FocusVideoPreview`:

- **Nothing happens until focus has rested for a second.** The card's `.task`
  keys on `isFocused` and sleeps for the delay first; moving on cancels the task
  before any network request is made. One second matches RomM's own gallery.
- **At most one player exists.** Only the focused card can be past its delay, so
  there is never more than one `AVQueuePlayer` alive. Do not keep a player per
  card "ready" — the memory and decoder cost scales with the shelf, not with
  what is on screen.
- **Release, do not pause, on focus loss.** The player and its looper are set
  to nil. A paused player still holds its decoder and buffer, and a long browse
  would accumulate them.
- **Fade in on `readyToPlay`, never on a timer.** Showing the layer before the
  first frame replaces the cover with a black rectangle while buffering, which
  looks worse than the cover alone.
- **Muted, looping, no transport controls, unfocusable.** Use a bare
  `AVPlayerLayer` host; AVKit's `VideoPlayer` takes focus and shows controls,
  neither of which belongs inside a card.
- **Respect Reduce Motion and the user's toggle**, and render nothing at all
  for a title without a clip: the cover underneath is untouched, so a library
  with patchy media looks the same as it did before.

The simulator can show that the clip plays after the delay and that the cover
stays put without one. It cannot prove the shelf stays smooth under a real Siri
Remote swipe (§6); that is a living-room check.

## 8. A filled image inside a stack grows the stack

`Image(...).resizable().scaledToFill()` does not fill the space it was offered;
it reports its own scaled size, and a `ZStack` around it grows to match. A
`.clipped()` on that stack then clips at the grown size, and a later
`.frame(width: 360, height: 480)` only positions the oversized result. The
detail screen's cover showed this: Contra III's cover scan is a front-and-back
sheet, so the 360pt slot drew 653pt wide, spilled 146pt past each edge, and ran
under the title. It had been that way since the detail screen shipped and was
only noticed with a wide scan in front of it.

Give the image to an `.overlay` of a view that takes exactly the proposed size
(a `Color` or gradient placeholder), then clip. The placeholder sets the bounds;
the overlay may overflow them; the clip removes the overflow. `RomMArtwork`
does this, so every card, hero, and strip that uses it is safe.

The same shape bites anywhere a "fill" image sits in an `HStack`/`VStack`/`ZStack`
that is supposed to have a fixed size: check the stack, not the image.

## 9. Cards need their own focus style, and the focused card needs `zIndex`

`.buttonStyle(.plain)` is not "no style" on tvOS. A focused plain button is
lifted onto a white plate, which is right for a text button and wrong for a
cover: the art loses its colour behind the plate, and a shelf of covers reads
as a shelf of white slabs with one picture on each. Give cards a
`ButtonStyle` of their own (`CardFocusStyle`): scale, shadow, and a glow,
with nothing drawn over the label. `@Environment(\.isFocused)` inside the
style's body sees the button's focus, the same way the video preview does
inside the label.

Growing the focused card exposes the second problem: siblings in a
`LazyHStack`/`LazyVGrid` are drawn in order, so the card after the focused
one paints over its right or bottom edge. A `zIndex` fixes it, but it has to
be set on the card where it is a sibling, and a button style only sees the
label inside. `.raisedWhenFocused()` binds a `@FocusState` to the button and
sets `zIndex(isFocused ? 1 : 0)`; `zIndex` is not animatable, which is what
you want — the card must be on top from the first frame of the grow.

A custom style is also the classic way to lose focus on tvOS (a style whose
body is not focusable, or one that swallows the press). Keep a UI test that
moves the remote onto a styled card, asserts `hasFocus`, and presses Select
(`testCardStyledHeroTakesFocusAndActivates`).

## 10. A detail screen is one screen, or its top scrolls away

tvOS keeps the focused control near the vertical centre of a `ScrollView`.
On the ROM detail screen the only focusable control near the top is Play,
so a page taller than 1080 pt scrolled the showcase — the clip, the cover,
the title — off the top the moment the screen appeared with Play focused.
The fix is layout, not scrolling: budget the screen to fit (showcase 440 pt,
Play row, then About and the leftover screens in a column *beside* Play
rather than below it), and keep unfocusable prose short enough that nothing
worth seeing lives below the fold. If content genuinely needs to scroll,
give the top something focusable so the user can scroll back to it.

## 11. Accessibility modifiers on a stack apply to every child

`.accessibilityIdentifier("channel3-pairing-screen")` on the pairing
screen's outer `VStack` did not name the screen; SwiftUI applied it to each
child element, and the code label's own `channel3-pairing-code` identifier
stopped matching in XCUITest. The same propagation holds for labels and
hints. Put identifiers on the leaf views the test queries, and if a
container needs one, make it an element first with
`.accessibilityElement(children: .contain)`.

## 12. Stock `List` and tinted `Toggle` are not readable on this palette

A stock tvOS `List` draws its section headers and navigation title in a
dark grey that vanishes on the app's dark background, and its focused row
becomes a white plate. Build the screen from the same cards the library
uses (`BrandPageBackground`, card rows with `CardFocusStyle`) — the
Privacy & Legal screen was the one stock list left, and the least legible
screen in the app.

`Toggle(...).tint(...)` on tvOS paints the whole "on" plate in the tint
and the label in the same colour, so the text disappears until focus
inverts it. Leave toggles untinted, and do not wrap them in another plate:
the toggle draws its own and inverts it under focus.

## 13. During gameplay the Siri Remote reaches the app only through `GCMicroGamepad`

`ControllerRoutingCoordinator.beginGameplay()` turns
`controllerUserInteractionEnabled` off on the root `GCEventViewController`, so
remote presses are delivered by the Game Controller framework and not as UIKit
focus events. In that state the gameplay view's SwiftUI modifiers —
`onPlayPauseCommand`, `onTapGesture`, `onMoveCommand` — never fire; they are
left over from before the routing change. The remote's only live path is the
microGamepad handler that `GameControllerRootViewController` installs, which
handles Menu (pause). The remote therefore **cannot press Start**, and every
game waits on its title screen — which App Review, testing without a
controller, reported as "the loading bar for this game is stuck"
([`app-review-learnings.md`](app-review-learnings.md) §2).

Two consequences:

- Until the remote is a controller, the app has to say so. Build 52's
  `ControllerRequirementNotice` overlays "Connect a game controller to play"
  whenever the core runs unpaused with `ControllerInputProvider.controllerNames`
  empty, and the detail screen captions Play the same way.
- If remote gameplay is wanted, adopt the microGamepad in
  `ControllerInputProvider` (`dpad`, `buttonA` → A, `buttonX` play/pause →
  Start) only while no extended gamepad is connected, and qualify it on a real
  Apple TV: the simulator's remote is a UIKit press and would make the dead
  SwiftUI handlers look alive.

## 15. An accessibility identifier on a container overwrites its children's

`VStack { Text("Aspect ratio"); HStack { chips… } }.accessibilityIdentifier("video-aspect-chips")`
does not name the stack; SwiftUI applies the identifier to every
accessibility element the stack produces, and it wins over the identifiers
set on the chips inside. The Video settings page's first UI-test run found
four buttons all called `video-aspect-chips` and none called
`video-aspect-fourByThree`. Put identifiers on the elements a test will
address (the `Button`, the `Toggle`) and leave the layout containers
unnamed — or make the container a single element first with
`.accessibilityElement(children: .combine/.contain)` if the group itself is
what should be found.

The symptom looks like "the page did not open": the hierarchy snapshot the
test bundle attaches (`App UI hierarchy …`, exported with `xcresulttool
export attachments`) is the quick way to tell a missing screen from a
mis-named element.
## 14. A screen that dismisses on `remoteBackCount` must stand down while it has pushed a child

`ControllerRoutingCoordinator.remoteBackCount` ticks on every Siri Remote
Menu press, in and out of gameplay, because the root `GCEventViewController`
installs the microGamepad handler for the whole process. The Controller
Settings screen dismisses itself when the count changes (its gameplay-era
exit path) *and* on `onExitCommand`. That was fine while it was a leaf. Once
it pushes the profile screens (Per platform → a platform → its editor), a
Menu press on the deepest screen pops it through the stack as usual — and
the parent's `onChange(of: remoteBackCount)` fires too, because a covered
view is still in the hierarchy, dismissing the parent along with the child.

Gate the count-driven dismiss on "nothing pushed" (`pushedScreen == nil`),
and do not give pushed children a `remoteBackCount` handler at all; the
stack's own pop is enough for them. Verified in the simulator only, whose
remote is a UIKit press (§6, §13): the double pop is a code-reading
conclusion that still needs a Menu press on the real remote to prove either
way.


## 16. A page opened from gameplay lives in the overlay, not on the navigation stack

`LibraryGameView` is drawn *beside* the library's `NavigationStack` (a
sibling in the root `ZStack`, so controller input stays inside the one
`GCEventViewController`, §13). A `NavigationLink` from the pause menu would
push onto the library's stack underneath the game, and the moment anything
covers the gameplay view its `onDisappear` ends the session and uploads the
battery save. The in-game menu (issue #5) therefore hosts
`ControllerProfileEditorView` inside the overlay with its own Back button,
and the Video page is a panel of the same chips Settings › Video uses, not a
push to that screen.

Two rules follow for anything else that joins the menu:

- **One level per press.** The remote's Menu and the "open game menu" chord
  both reach `handleMenuPress()`, which already debounces the remote's two
  delivery paths. While the menu is up that press closes a confirmation,
  else a page, else resumes — never two of those at once — the same
  stand-down rule as §14. `GameplayOverlayState.back()` is the pure form.
- **Drive sections from a probe, not a server.** The simulator cannot press
  a chord and no UI test should need a RomM server to reach gameplay.
  `CHANNEL3_UI_TEST_GAMEPLAY_PROBE=stella2014:a26:4096` starts the app on a
  zero-filled file the Atari 2600 core accepts as a 4K cartridge; the test
  then uses `XCUIRemote` Menu to open the menu and the pages' Back buttons
  to leave them. Use Back rather than Menu to leave a page in a test: if
  focus is lost inside a hosted page, a Menu press falls through to the
  app's root and backgrounds it.
- **The library underneath must not take focus.** The game is a sibling of
  the library's `NavigationStack`, which stays in the hierarchy so the round
  trip lands on the same card — and the focus engine does not know it is
  covered. From the top chip of the Video page one Up press landed on the
  sidebar's Settings entry behind the game (the UI test found it: the
  "focused" element in the hierarchy dump was `nav-settings`). The stack is
  `.disabled` and `.accessibilityHidden` while `activeGame` is set.
- **A container the test looks up needs `.accessibilityElement(children:
  .contain)`.** An `accessibilityIdentifier` on a plain `VStack` creates no
  element, so `app.otherElements["gameplay-pause-overlay"]` never existed
  even with the menu on screen. Every page root in the overlay carries the
  `.contain` modifier, as `gameplay-surface` already did.
- **Focus walks in a test need to sweep both ways on every row.** The menu's
  Save/Load/All slots row is reachable only by Down then Right, and each
  page's Back is at a different corner (top-left on Controller, bottom on
  the rest), so `GameplayOverlayUITests.focus` tries the corners first and
  then a row-by-row snake long enough to pass Stella's sixteen core options.

## 17. The tvOS 27 SDK refuses to launch an app without the scene life cycle — and the older simulator will not tell you

Build 53 was the first archive made with Xcode 27 (`DTSDKName appletvos27.0`).
On a real Apple TV running tvOS 27 it opened and vanished: `devicectl device
process launch` reported the process ending within ~1.5 s with **exit code 0**,
no crash report, no core dump. The cause is a launch-time policy, not a bug in
the code that changed: an app linked against the 27 SDK must adopt the UIScene
life cycle, and the system terminates one that still builds its `UIWindow` from
`application(_:didFinishLaunchingWithOptions:)`. The unified log on a tvOS 27
simulator says it plainly:

```
Channel3: (UIKitCore) failure in _UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption
Application failed to launch: UIScene life cycle is required for apps built with this SDK.
```

Why every gate passed: Xcode 27 shipped with the **tvOS 26.5** simulator runtime,
and the check is enforced by the OS the app runs on. The 26.5 simulator launched
the same binary happily; only the device, on tvOS 27, refused it.

What the fix looks like (build 54): `SceneDelegate: UIWindowSceneDelegate` owns
the window (`UIWindow(windowScene:)`), `Channel3App` keeps the process-wide
`ControllerInputProvider` and server coordinator and returns the
`UISceneConfiguration` from `application(_:configurationForConnecting:options:)`,
and `Info.plist` declares `UIApplicationSceneManifest` with one configuration
naming `SceneDelegate` (the class is `@objc(SceneDelegate)` so the name does not
depend on the module). The `GCEventViewController` root and the single
`ControllerInputProvider` rule are unchanged; the scene delegate asks the app
delegate for the root rather than creating providers of its own.

Rules that follow:

- After any Xcode major update, run `xcrun simctl runtime list` and download the
  matching OS (`xcodebuild -downloadPlatform tvOS`) before trusting a simulator
  pass; the new SDK's launch policies are enforced by the new OS, not the
  toolchain. `SceneLifecycleTests` now pins the wiring regardless of runtime.
- A device process that ends with exit code 0 and no `.ips` under
  `devicectl device info files --domain-type systemCrashLogs` is a launch-policy
  termination, not a crash. Look in the unified log (a tvOS 27 simulator, or
  `sudo log collect --device-udid`) for `Application failed to launch`.
- `xcrun devicectl device process launch --console <bundle id>` and
  `devicectl device info processes` are the quickest way to tell "won't open"
  apart from "opens then crashes" when the Apple TV is paired and Xcode is
  running.

## 18. A row of titled buttons breaks mid-word before it overflows — and art has a shape of its own

A photograph of the detail screen on a television (December 24, 2026, a North
American Nintendo 64 title) showed several things wrong at once, all of them
layout that had only ever been looked at with a portrait cover and no
arithmetic:

- **Buttons do not truncate, they hyphenate.** Play, Add Favorite, More and
  Controller shared an `HStack` in the column beside About. Their natural
  widths add up to more than a thousand points; the column had 876. SwiftUI
  shared the shortfall out, and a tvOS button label with nowhere to go wraps by
  character: "Add Fa-vorite", "Con-trolle-r", in a row of three heights. Nothing
  warns about this. A row of buttons needs `lineLimit(1)` and `fixedSize()` on
  every label, one stated label height (`ROMDetailLayout.actionLabelHeight`),
  and then the sum actually checked against the width it has.
- **The usable width is 1644 pt, not 1804.** The screen's horizontal padding
  (58) sits inside tvOS's 80 pt safe area. Every earlier budget for this
  screen assumed the padding alone.
- **A label that changes with state changes the row.** "Add Favorite" and
  "Remove Favorite" are different widths. The toggle now keeps its word and
  fills its heart, so pressing it moves nothing under the focus (§3). More is
  the bare ellipsis; with those two, and About narrowed from 720 to 640 pt,
  the row ends about a hundred points short of About. Leave that margin: the
  custom-layout check mark on Controller and the Bold Text setting both
  spend some of it.
- **Fixed slots crop or letterbox whatever is not their shape.** The cover was
  filled into 270×360, which cut a landscape box to the middle of its title;
  the still was fitted into 600×360, which put a bar on each side of every 4:3
  screen. Both slots now take the image's own shape inside a bounding box
  (`ROMDetailLayout.coverSize`, `.mediaSize`), with limits so a sleeve scan or
  a banner cannot become a sliver. `RomMArtwork(onImageSize:)` reports the
  decoded size; the cover's shape is usually known before that, from the copy
  the card the user came from already cached
  (`ServerConnectionCoordinator.cachedArtworkSize`).
- **Secondary text set in a larger style than the title.** The core line was
  `.title3` (48 pt on tvOS) under a 46 pt title. Check the point sizes the
  text styles resolve to on tvOS before using them for hierarchy: `.title3`
  is 48, `.headline` 38, `.callout` 31, `.body` 29, `.caption` 25.

What was kept: §10's rule. The row is still one row, because a second one puts
the save slots past the bottom of the screen (the lower section has about
480 pt, and Play's row plus the slot picker measures about 425). For the same reason
a download's progress bar and a failure's message take the row to themselves;
the actions come back beside Play.

**Seeing the screen without a server.** `CHANNEL3_UI_TEST_DETAIL_FIXTURE=slug:cover:title`
(Debug builds) opens the detail screen on a drawn game: `n64:wide`, `gb:tall`,
`n64:square:long`, `gb:none`. `CHANNEL3_UI_TEST_DETAIL_PHASE` is `downloading`,
`preparing` or `failed`; `CHANNEL3_UI_TEST_DETAIL_STATES=3` adds save slots.
`ROMDetailLayoutUITests` drives these and attaches a screenshot of each, so
`xcresulttool export attachments` gives the whole screen in every state in
about a minute. Draw fixture art whose lettering runs edge to edge: a crop
then reads as missing letters, which a gradient would hide.

Two XCUITest details from writing those tests: a SwiftUI `Menu` holds focus on
an unnamed wrapper element around its button, so `button.hasFocus` stays false
on a menu that is visibly focused (compare the focused element's frame
instead); and a focused button's frame is the enlarged one, so compare centres,
not edges, with its unfocused neighbours.
