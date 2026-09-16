# RomM scraped media: what the server sends and how the app uses it

RomM 5.2's `scan.media` config widens a scan beyond the cover, screenshots, and
manual. This server's list is `box2d`, `screenshot`, `manual`, `bezel`, `video`,
`box3d`, and `title_screen`. This page records what that produces on the wire,
verified on September 16, 2026 against `https://romm.dacrib.net` (RomM 5.2.0,
ScreenScraper as the only enabled artwork source), and the traps hit while
drawing it. `current-status.md` (build 39) is the change record; this is the
reference.

## 1. Where each media type lives in `/api/roms/{id}`

| Media | Field | Form | Notes |
| --- | --- | --- | --- |
| Cover (large/small) | `path_cover_large`, `path_cover_small` | **Origin-rooted**, `?ts=<updated_at>` | Unchanged; the app already used these. |
| Screenshots | `merged_screenshots: [String]` | **Origin-rooted** | Usually one per title from ScreenScraper. |
| Gameplay clip | `path_video` | **Relative** to the resources tree | Backed by `ss_metadata.video_path`, then gamelist, then LaunchBox. |
| Bezel | `ss_metadata.bezel_path` | Relative | ScreenScraper `bezel-16-9` only; no gamelist fallback. |
| Title screen | `ss_metadata.title_screen_path`, `gamelist_metadata.title_screen_path` | Relative | |
| 3D box | `ss_metadata.box3d_path`, `gamelist_metadata.box3d_path` | Relative | Decoded, not drawn (see §5). |
| Manual | `path_manual`, `url_manual`, `has_manual` | Relative / absolute | Not used: PDF, no tvOS viewer. |

Relative paths are relative to `/assets/romm/resources/`. RomM's own frontend
prefixes them the same way (`frontend/src/v2/utils/playerBezel.ts`, fixing
rommapp/romm#3939, where the raw relative path resolved against the page URL and
the SPA fallback returned HTML instead of a PNG). `RomMGameMedia.resourcePath`
applies that rule once, at decode time, so every field ends up in the same
origin-rooted form as the cover and the one artwork loader serves all of them.

Other `MetadataMediaType` values exist (`box2d_back`, `box2d_side`, `miximage`,
`miximage_v2`, `physical`, `marquee`, `logo`, `fanart`, `video_normalized`)
and follow the same `ss_metadata.<type>_path` pattern if ever wanted.

## 2. Auth, sizes, and coverage

- **The resources tree is served without authentication.** A `curl -I` with no
  cookie or token returns `200` with `Accept-Ranges: bytes` for covers, bezels,
  and the MP4. This is why `ServerConnectionCoordinator.resourceURL(path:)` only
  needs the origin and the bearer token never has to reach `AVPlayer`.
- Observed for ROM 65 (*Golden Axe*, Genesis): bezel 1920×1080 PNG, 259 KB;
  title screen 320×224; 3D box 325×600; screenshot 4:3 JPEG; clip 9.5 MB MP4
  with range support.
- After the rescan, 335 of 400 titles carried a clip and 316 a bezel. A library
  scanned before the config change has none until it is rescanned.

## 3. Bezel geometry

ScreenScraper's `bezel-16-9` is a full 16:9 frame with a transparent window cut
for the system's picture at **full height, centred**. RomM's web player draws it
`position: absolute; inset: 0; height: 100%; width: auto` over an aspect-fitted
canvas. `LibraryGameView` already fits the frame full-height and centred on a
16:9 display, so drawing the bezel `.resizable().aspectRatio(contentMode: .fit)`
over it needs no geometry work. Draw it below the pause/resume overlays; take
save-state screenshots from the raw frame, never the composited view.

Decode it at 1920 px (`bezelArtworkPixelSize`): it spans the whole screen, and a
smaller decode blurs the window edge against the pixel-exact game.

## 4. Traps

1. **`AVPlayerLooper` plays copies.** Observing the template `AVPlayerItem`'s
   `status` never fires, because the looper enqueues copies of it; the template
   stays `.unknown` forever. `AVPlayer.timeControlStatus == .playing` fires, but
   before a frame is decoded. The signal that means "pixels are on screen" is
   `AVPlayerLayer.isReadyForDisplay`, observed by KVO on the layer.
2. **A filled image grows its stack.** `Image.resizable().scaledToFill()` inside a
   `ZStack` reports its scaled size, the stack grows to it, and a following
   `.clipped()` clips at the *grown* size. A `.frame(width:height:)` applied after
   that only positions the oversized view, so a wide cover scan spills past both
   edges. Put the image in an `.overlay` of a view that takes exactly the proposed
   size (the gradient placeholder), then clip. `RomMArtwork` does this now.
3. **`@Environment(\.isFocused)` works inside a `Button` label on tvOS**, including
   with `.buttonStyle(.plain)` and inside a `LazyHStack`. Nothing more is needed
   to drive a per-card focus effect.
4. **Swift 6 and KVO closures.** An `NSKeyValueObservation` handler runs on
   AVFoundation's queue; capturing a coordinator there is "sending 'self' risks
   causing data races". Make the coordinator `@MainActor` and hop with
   `Task { @MainActor in … }` carrying only the plain value.

## 5. Deliberately unused

- **3D box art** needs a card layout with a different aspect ratio and a
  transparent background, not a path swap into the 3:4 cover slot.
- **Manuals** are PDFs; tvOS has no PDF viewer and a manual on a TV is a poor
  read anyway.
- **YouTube ids** (`youtube_video_id`) would need a web view; the scraped MP4 is
  the right source on tvOS.

See also `tvos-ui-learnings.md` §7 (focus-driven video) and §8 (filled images in
stacks).
