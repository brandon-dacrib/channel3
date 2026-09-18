# Nintendo 64 support plan

Status: **Phase 0 in progress** (started September 17, 2026, build 49). Written
September 17, 2026 against `main` at build 48. This is the execution plan for shipping Nintendo 64 (`n64`,
`ique-player`) on Apple TV. It supersedes the scoping notes in
[`hardware-rendered-cores.md`](hardware-rendered-cores.md), which stay as the
background reference for the libretro hardware-render contract.

Everything in "What we verified" was checked on this date against the repo, the
tvOS 26.5 SDK, and the upstream core at the named commit. Anything not listed
there is an assumption and is called out as one.

## Decisions

1. **Core: Mupen64Plus-Next only** (`libretro/mupen64plus-libretro-nx`). It is
   the core RomM's EmulatorJS catalogue names for `n64`, so saves and states
   made in RomM's web player use the same memory layout. ParaLLEl-N64 is not
   pursued: its only accelerated path on Apple is Vulkan, which would need
   MoltenVK, and its GL plugins are the legacy ones GLideN64 replaced.
2. **Graphics: OpenGL ES 3 through `EAGLContext`, presented through Metal.**
   The tvOS 26.5 SDK still ships `OpenGLES.framework`; `EAGLContext` is marked
   deprecated since tvOS 12, not unavailable. RetroArch on the tvOS App Store
   runs this exact core as "Mupen64Plus-Next 2.6-GLES3" through GL, so there is
   App Review precedent. ANGLE is **deferred**: the official ANGLE Metal backend
   documents iOS and macOS, MetalANGLE (which has a tvOS sample) is
   unmaintained, and either adds a large embedded dylib with its own build,
   signing, and ledger rows. Revisit only if Apple removes OpenGL ES from tvOS.
3. **No Vulkan, no MoltenVK.** Build the core with `HAVE_PARALLEL_RDP=0`
   and `HAVE_PARALLEL_RSP=0` so the ParaLLEl-RDP (Vulkan) and ParaLLEl-RSP
   (JIT) plugins are never compiled. Keep `LLE=1`: it adds only the CC0 CXD4
   RSP, and Angrylion refuses to run with an HLE RSP (learned in build 49). This removes the
   `vulkan` context request, the GNU lightning LGPL dependency, and the
   `GET_HW_RENDER_INTERFACE` / context-negotiation surface from the host.
4. **CPU: cached interpreter.** tvOS App Store apps cannot JIT. The upstream
   `tvos-arm64` target already builds with `WITH_DYNAREC` empty, and the core's
   `cpucore` option defaults to `cached_interpreter` when no dynarec is
   compiled. Full-speed play is therefore a qualification result, not a given;
   the plan has an explicit gate for it.
5. **Input: extend the shared input contract with analog axes and the L2/R2
   triggers.** N64 is the first platform whose control stick is analog. The
   Siri Remote cannot drive it; N64 titles require a paired extended gamepad
   and the library must say so before launch.
6. **Ship order: prove the core with the software RDP first, then add GL.**
   Mupen64Plus-Next's Angrylion RDP plugin renders on the CPU and hands the
   frame to `video_refresh` as a pixel buffer, which the current host already
   handles. That gives a build, licensing, input, save, and state proof on real
   hardware before any graphics code exists. Angrylion is far too slow to ship
   as the default; GLideN64 is the shipping renderer.

## What we verified

### Our side (repo at build 48)

| Fact | Where |
| --- | --- |
| The host answers exactly these environment commands: `GET_CAN_DUPE`, `GET_SYSTEM_DIRECTORY`, `SET_PIXEL_FORMAT` (0RGB1555/RGB565/XRGB8888 only), `SET_VARIABLES`, `GET_VARIABLE`, `GET_VARIABLE_UPDATE`, `GET_LOG_INTERFACE`, `SET_GEOMETRY`, `SET_SUPPORT_ACHIEVEMENTS`. Everything else, including `SET_HW_RENDER`, returns `false`. | `Packages/Channel3Shared/Sources/LibretroHostC/LibretroHost.c`, `environment()` |
| `video_refresh` treats `data` as CPU pixels and copies rows; a `RETRO_HW_FRAME_BUFFER_VALID` sentinel would be dereferenced. | same file, `video_refresh()` |
| Core options are recorded from the legacy `SET_VARIABLES` list with the first choice as the value. There is no way for Swift to override an option. | same file, `record_core_options()` |
| Input is a fixed 12-button digital struct; `input_state` ignores any device other than `RETRO_DEVICE_JOYPAD`. | `LibretroHost.h` `Channel3LibretroInput`; `input_state()` |
| Gameplay steps the core on the main actor from a 60 Hz `Timer` and presents a `CGImage`. | `LibretroSession.step`, `publishFrame`; `Channel3/App/LibraryView.swift` (`clock`) |
| `BundledLibretroCore.mupen64plusNext` already exists with framework name `Mupen64PlusNextCore`, and the slug resolver maps `nintendo-64`, `n64`, `ique-player` to it. Because the framework is absent the card reads "Core not in this build". | `LibretroSession.swift`; `LibraryView.swift` `bundledCore(forRomMPlatformSlug:)` |
| The controller layer already reads the left thumbstick, but only to synthesize d-pad presses at a 0.35 threshold; mappings persist per `GameButton` in `UserDefaults`. | `ControllerInputProvider.swift` `read(_:into:handlesShortcuts:)` |
| Cores are added by a row in `core_table` (`id|Vendor dir|makedir|makefile|pinned SHA|extra make args|extra CFLAGS`), built with `platform=tvos-arm64` and an overriding `CC`/`CXX` target triple, plus a `LibretroCores/<id>-core.json` manifest. | `Scripts/build-libretro-cores.sh`, `LibretroCores/pcsx-rearmed-core.json` |
| PCSX-ReARMed is the precedent for a no-JIT core on tvOS: its Makefile forces `DYNAREC = 0` for `tvos-arm64`. | `Vendor/PCSXReARMed/Makefile.libretro` |
| `OpenGLES.framework` is present in the tvOS 26.5 SDK; `EAGL.h` carries `OPENGLES_DEPRECATED(tvos(9.0, 12.0))`, not `API_UNAVAILABLE`. | `xcrun --sdk appletvos --show-sdk-path` |
| The `feat/hardware-rendered-cores` branch holds nothing beyond `main`. | `git log main..feat/hardware-rendered-cores` |

### Upstream (mupen64plus-libretro-nx at `6752836de8b224febfd5708444755b77712ac939`, September 12, 2026)

| Fact | Where |
| --- | --- |
| The Makefile has a `tvos-arm64` target producing `mupen64plus_next_libretro_tvos.dylib`: `GLES3=1 FORCE_GLES3=1`, `-framework OpenGLES`, `WITH_DYNAREC=` (empty), `HAVE_PARALLEL_RDP=1`, `HAVE_PARALLEL_RSP=1`, `HAVE_THR_AL=1`, `LLE=1`, `-Ofast -ffast-math`, and it sets `CC`/`CXX` itself (our command-line `CC=` override wins). | `Makefile` tvOS block |
| GLideN64 requests its context through glsm: `RETRO_HW_CONTEXT_OPENGLES3`, `depth=true`, `stencil=false`, `bottom_left_origin=true`, `cache_context=true`. If `SET_HW_RENDER` fails, `retro_load_game` returns `false` with "libretro frontend doesn't have OpenGL support". | `libretro-common/glsm/glsm.c` `glsm_state_ctx_init`; `libretro/libretro.c` `retro_load_game` |
| With the Angrylion RDP selected the core never calls `SET_HW_RENDER` and emits CPU frames via `video_cb(prescale, w, h, pitch)`. | `libretro/libretro.c` around line 2081 |
| Environment commands the core issues: `GET_VARIABLE`, `GET_VARIABLE_UPDATE`, `GET_SYSTEM_DIRECTORY`, `GET_LOG_INTERFACE`, `SET_PIXEL_FORMAT`, `SET_HW_RENDER`, `SET_HW_RENDER_CONTEXT_NEGOTIATION_INTERFACE`, `GET_HW_RENDER_INTERFACE`, `SET_CONTROLLER_INFO`, `SET_SUBSYSTEM_INFO`, `SET_CORE_OPTIONS_DISPLAY`, `SET_CORE_OPTIONS_UPDATE_DISPLAY_CALLBACK`, `POLL_TYPE_OVERRIDE`, `GET_RUMBLE_INTERFACE`, `GET_PERF_INTERFACE`, `GET_JIT_CAPABLE`, `GET_CLEAR_ALL_THREAD_WAITS_CB`, `SET_SAVE_STATE_IN_BACKGROUND`, plus `GET_INPUT_BITMASKS` from the input plugin and `GET_CORE_OPTIONS_VERSION` / `SET_CORE_OPTIONS_V2` / `SET_VARIABLES` from the options header. | `grep RETRO_ENVIRONMENT_ libretro/libretro.c`, `custom/mupen64plus-core/plugin/emulate_game_controller_via_libretro.c`, `libretro/libretro_core_options.h` |
| Options fall back to `SET_VARIABLES` when `GET_CORE_OPTIONS_VERSION` is declined, and the legacy value string lists the default first, which matches our host's "first choice" rule. | `libretro_core_options.h` `libretro_set_core_options` |
| Option defaults: `mupen64plus-rdp-plugin=gliden64`, `mupen64plus-rsp-plugin=hle`, `mupen64plus-cpucore=cached_interpreter` (no `DYNAREC`). Other keys we will set: `-43screensize`, `-169screensize`, `-aspect`, `-EnableFBEmulation`, `-pak1`. | `libretro_core_options.h` |
| Under `#ifdef IOS` the core asks `GET_JIT_CAPABLE`; declining it makes the core fall back from ParaLLEl-RSP to CXD4 or HLE. With `HAVE_PARALLEL_RSP=0` this branch is moot. | `libretro/libretro.c` around line 1003 |
| Input: control stick = `RETRO_DEVICE_ANALOG`, left index, X/Y; C-buttons = right analog stick X/Y (options can move them to face buttons); Z trigger = `JOYPAD_L2`; the plugin prefers `GET_INPUT_BITMASKS` and reads `RETRO_DEVICE_ID_JOYPAD_MASK` when granted. | `emulate_game_controller_via_libretro.c` |
| Battery save is one `saved_memory` struct (SRAM + EEPROM + FlashRAM + 4 mempaks) returned for `RETRO_MEMORY_SAVE_RAM`; `retro_get_memory_size` is `sizeof(saved_memory)`. | `libretro/libretro.c` `retro_get_memory_data/size` |
| The core runs the emulator on a libco coroutine created in `retro_load_game` (`co_create(65536 * sizeof(void*) * 16, …)`), the same mechanism bsnes already uses in our bundle. | `libretro/libretro.c` `retro_load_game` |
| License closure in the tree: top-level GPL-2.0; GLideN64 GPL-2.0 (with gles2n64, GlideHQ, Glow, GLSL-FXAA, readerwriterqueue sub-licenses under `GLideN64/licenses`); mupen64plus-core and rsp-hle `LICENSES` (GPL-2.0-or-later); rsp-cxd4 CC0; rsp-paraLLEl MIT + GNU lightning LGPL; video-paraLLEl MIT; xxHash BSD-2; libretro-common MIT. **The vendored `mupen64plus-video-angrylion` directory carries no license file** (upstream angrylion-rdp-plus is MIT); this must be resolved in the ledger before shipping. | `find … -iname LICENSE*` |
| ParaLLEl-N64 (`2f3bf60d`) also has a `tvos-arm64` target with `HAVE_PARALLEL=0`, but its only hardware context request in `libretro.c` is Vulkan. Not pursued. | `Vendor`-free clone, `Makefile`, `libretro/libretro.c` |

### External

- RetroArch on the tvOS App Store runs Mupen64Plus-Next through GL on tvOS 17.2;
  the Metal driver is force-switched to GL for this core ([issue #512](https://github.com/libretro/mupen64plus-libretro-nx/issues/512), January 2024, still open). That is our App Review precedent for shipping GLES on Apple TV.
- The test RomM server's N64 coverage is unknown; `ROMM_TOKEN` was not available
  in this session to query `/api/platforms`. Phase 0 starts by confirming at
  least one N64 ROM exists there (see
  [`on-device-testing.md`](on-device-testing.md)).

## Phases

Each phase ends with something runnable and a commit. Phases 1 through 3 are the
new work; everything else is the standard core-admission path this repo already
follows. Sizes are relative: S is a day or less, M a few days, L a week or more.

### Phase 0 — Build, admit, and prove the core with the software RDP (M)

Goal: a real N64 ROM from RomM boots on the paired Apple TV and draws frames,
with no GL code in the app. Speed is irrelevant here.

**Progress (build 49, September 17, 2026):** steps 1–6 are done and on `main`
(submodule pinned, build table row with the ParaLLEl plugins compiled out,
manifest, ledger + admission record + gap register G22/G23, option overrides
pinned at session creation, analog sticks and L2/R2 in the input contract,
library gate `requiresHardwareRenderer`). The core builds for device and
simulator; all 25 cores pass the simulator smoke suite. Build findings are in
`core-build-learnings.md` (libpng `TARGET_OS_MAC`, assembler flags, stale
`lightning/gnulib` gitlink that broke `git submodule status --recursive`).
**Build 49 device result:** every N64 launch failed with "the bundled core
rejected this ROM". Cause: Angrylion + HLE RSP makes the core fall back to
GLideN64 (no LLE RSP was compiled in), which then fails for want of a GL
context — logged only to stderr. Build 50 compiles in CXD4 (`LLE=1`), pins
`mupen64plus-rsp-plugin=cxd4`, carries the core's last logged error into
the rejection message, probes with the launch options, and adds
`testNintendo64CoreSelectsItsSoftwareRendererBeforeReadingTheROM`.
**Build 50 device result:** GoldenEye 007 boots, renders, and takes input on
the Apple TV 4K — Phase 0's core exit criterion is met (slow, as expected).
The save/state round trips are still unverified. Controls are wrong for the
three reasons recorded in `current-status.md` (stick-to-D-pad synthesis,
the core's A-on-B/B-on-Y default layout, unconfirmed C-stick sign); fix
those before the GL work, since they are cheap and block real testing.
Deviation
from the plan: at the maintainer's request build 49 offers N64 for play
through Angrylion (only ParaLLEl N64 and PPSSPP stay behind
`requiresHardwareRenderer`), so internal testers can try it before the GL
host exists. Treat every result from that build as Phase 0 qualification
data, not as the shipping experience.

1. Add `Vendor/Mupen64PlusNext` as a submodule pinned to
   `6752836de8b224febfd5708444755b77712ac939` (or a newer commit chosen the
   same day, recorded in the manifest).
2. Add the `core_table` row in `Scripts/build-libretro-cores.sh`:
   `mupen64plus_next|Mupen64PlusNext|.|Makefile|<sha>|HAVE_PARALLEL_RDP=0 HAVE_PARALLEL_RSP=0 LLE=0|`.
   Expect quirks (`docs/core-build-learnings.md` §Building): the tvOS block
   passes `-mappletvos-version-min=8.0` while our triple says 18.0, and
   `-Ofast` is upstream's choice. Confirm the make-line overrides actually
   disable the ParaLLEl plugins by checking `nm` for `parallel_` symbols.
   Keep `HAVE_THR_AL=1` for this phase so Angrylion is selectable.
3. Add `LibretroCores/mupen64plus-next-core.json` (extensions `n64`, `z64`,
   `v64`, `zip`; license `GPL-2.0-or-later`; upstream repo and commit).
4. Licensing, in the same change: a "New-core admission record" subsection in
   `docs/license.md` covering every component above, and the user-facing
   notice in `THIRD_PARTY_NOTICES.md`. Resolve the missing Angrylion license
   file (cite upstream angrylion-rdp-plus and its MIT text, or drop
   `HAVE_THR_AL` before shipping). Note that GLideN64's GPL-2.0 has no
   non-commercial clause, unlike the cores removed in July.
5. Host additions needed even for the software path:
   - A Swift-settable option override (`channel3_libretro_set_option(key,
     value)`) applied before `retro_load_game`, so gameplay can pin
     `mupen64plus-rdp-plugin`, `-rsp-plugin`, `-cpucore`, `-aspect`,
     `-43screensize`/`-169screensize`, `-EnableFBEmulation`, `-pak1`.
     Persisted core options need a unit test in `Packages/Channel3Shared`.
   - Answer `GET_INPUT_BITMASKS` (return `true`, and handle
     `RETRO_DEVICE_ID_JOYPAD_MASK` in `input_state`) or leave it declined; both
     are valid, pick one and test it.
   - Decline cleanly (return `false`, no side effects) everything else the
     core asks for that we do not implement: `SET_CONTROLLER_INFO`,
     `SET_SUBSYSTEM_INFO`, `SET_CORE_OPTIONS_DISPLAY`,
     `SET_CORE_OPTIONS_UPDATE_DISPLAY_CALLBACK`, `POLL_TYPE_OVERRIDE`,
     `GET_RUMBLE_INTERFACE`, `GET_PERF_INTERFACE`, `GET_JIT_CAPABLE`,
     `GET_CLEAR_ALL_THREAD_WAITS_CB`, `SET_SAVE_STATE_IN_BACKGROUND`. The
     current `default: return false` already does this; the task is to
     confirm none of them is load-fatal with Angrylion selected.
6. Input (the part of Phase 5 that the core needs to boot at all): extend
   `Channel3LibretroInput` with `int16_t left_x, left_y, right_x, right_y` and
   `bool l2, r2`, and teach `input_state` to answer `RETRO_DEVICE_ANALOG`
   (device 5) for left/right index, X/Y ids. Fill the axes from the
   thumbsticks in `ControllerInputProvider` (libretro range is −0x7FFF…0x7FFF,
   Y positive is down). Existing cores ignore the new fields, so no behavior
   changes for them; add a unit test asserting that.
7. Wire a smoke test into `Channel3Tests/BundledCoreSmokeTests.swift` and the
   on-device `ServerRomGameplayTests` selection (`TVOS_CORE_TEST_SELECTION`),
   with the option override forcing `angrylion`. Run
   `Scripts/test-tvos-device-cores.sh` on the paired Apple TV.

Exit: frames render (Angrylion, slow), the battery save round-trips against a
`.srm` downloaded from RomM (byte size equal to `sizeof(saved_memory)`), and a
RomM save state loads through the existing RASTATE unwrap. Do **not** ship
this build; keep `n64` hidden in the library (the resolver can gate on a
"software-only" flag until Phase 3).

### Phase 1 — Hardware-render negotiation in the C host (M)

Goal: the host accepts `SET_HW_RENDER` for `OPENGLES3` and gives the core a
framebuffer to draw into. Keep all GL calls in C/Objective-C; Swift never
imports OpenGLES.

1. New target `LibretroGLHostC` (or a file inside `LibretroHostC` guarded by
   `TARGET_OS_TV`) owning: `EAGLContext` (`kEAGLRenderingAPIOpenGLES3`), an FBO
   with a color texture and a depth attachment sized to
   `retro_get_system_av_info().geometry.max_width/height`, resize on
   `SET_GEOMETRY` / `SET_SYSTEM_AV_INFO`.
2. In `environment()`: handle `SET_HW_RENDER` (accept only `OPENGLES3` and
   `OPENGLES2`; reject `VULKAN`, `OPENGL`, `OPENGL_CORE`), store the core's
   `context_reset` / `context_destroy`, and fill in
   `get_current_framebuffer` (returns our FBO id) and `get_proc_address`
   (`dlsym(RTLD_DEFAULT, name)` against the linked OpenGLES framework).
   `GET_PREFERRED_HW_RENDER` should answer `OPENGLES3`.
3. Call `context_reset` once the context is current and the FBO exists, after
   `retro_load_game` returns. Call `context_destroy` before `retro_unload_game`
   in `channel3_libretro_destroy`.
4. `video_refresh`: when `data == RETRO_HW_FRAME_BUFFER_VALID`, record
   width/height, mark the frame as GPU-resident, and bump `frame_count`; when
   `data == NULL` keep the last frame (dupe); otherwise the existing CPU path.
5. Make the context current on the thread calling `retro_run` (see Phase 4)
   and `glFlush` after the core returns.
6. Unit tests: a fake core (already the pattern in `FrameRenderingTests`) that
   issues `SET_HW_RENDER` and draws a solid color; read the FBO back and assert
   the pixel. Runs on the simulator, which has a working GLES implementation.

Exit: GLideN64 initializes (`retro_load_game` succeeds with
`rdp-plugin=gliden64`) on the simulator and the device, and `glReadPixels`
from our FBO after one `retro_run` is not black.

### Phase 2 — Presentation (M)

Goal: the GPU frame reaches the screen without a per-frame CPU copy, inside the
existing SwiftUI gameplay view.

1. First slice, for correctness: `glReadPixels` the FBO into the host's
   `frame` buffer with a vertical flip (`bottom_left_origin=true`) and let
   `LibretroSession.publishFrame` build the `CGImage` as today. This is enough
   to compare Angrylion and GLideN64 output and to run the frame-content
   inspector tests. It will not hit 60 fps at 720p+.
2. Real path: back the FBO's color texture with an `IOSurface`
   (`EAGLContext texImageIOSurface:…`, available on tvOS 11+), wrap the same
   surface as an `MTLTexture`, and present it through a `CAMetalLayer` hosted in
   a `UIViewRepresentable` that replaces the `Image(cgImage)` for HW cores.
   The session exposes a `frameSource` enum (`.cpu(CGImage)` /
   `.surface(IOSurface)`) so the view picks the renderer; the CPU cores keep
   the current path untouched.
3. Aspect and letterboxing: reuse `displayAspectRatio`; GLideN64 honors
   `mupen64plus-aspect` (`16:9 adjusted` is the right tvOS default) and
   `-169screensize` for the render resolution. Start at 960×540 and qualify
   upward.

Exit: GLideN64 frames display in gameplay on the device with no `glReadPixels`
in the steady-state path.

### Phase 3 — Threading and lifecycle (M)

Goal: the GL context is current on the thread that runs `retro_run`, and
backgrounding cannot crash the process.

1. Today `step()` runs on the main actor from a `Timer`. For the first
   integration keep that and make the EAGL context current on the main thread
   at session start. Measure. If main-thread stepping cannot hold 60 fps with
   the cached interpreter, move stepping to a dedicated emulation thread with
   the context current there and publish frames back to the main actor. That
   change benefits every core and should be its own commit.
2. tvOS does not lose GL contexts on background, but issuing GL commands while
   backgrounded terminates the app. Stop the step clock in
   `willResignActive`, `glFinish`, and resume in `didBecomeActive`. Because
   the core requests `cache_context=true`, do **not** issue `context_reset` on
   foreground; only on genuine teardown/recreate.
3. Run the existing 20-launch teardown gate with a GL core and check with
   Instruments that EAGL objects and IOSurfaces are released.

Exit: 20 consecutive launch/quit cycles and 10 background/foreground cycles on
the device without leak growth or a crash.

### Phase 4 — Input model and controller settings (M)

Goal: a player with an extended gamepad can play every N64 control, and one
without is told why they cannot.

**Status (build 51, September 17, 2026):** item 2 is done and part of item 1
with it. `LibretroInputProfile.nintendo64` (applied in `LibretroSession.step`,
selected by `BundledLibretroCore.inputProfile`) translates the player's
RetroPad map into the ids the core reads under `mupen64plus-alt-map=True`,
and the stick-to-D-pad synthesis now lives in the `.retroPad` profile so the
N64 never sees it. Default layout: A/B → N64 A/B, Y → C-up, X → C-left,
shoulders → L/R, left trigger → Z, right stick → C-buttons. What remains of
item 1 is N64-named `GameButton` cases so Settings can label and remap Z and
each C-button; items 3 and 4 are untouched.

Facts from the core's input plugin (`emulate_game_controller_via_libretro.c`,
`inputGetKeys_default`, verified September 17, 2026): with
`mupen64plus-alt-map=False` (the default) N64 A ← libretro **B**, N64 B ←
libretro **Y**, Z ← L2, L/R ← L/R, Start ← Start, D-pad ← D-pad ids;
C-buttons ← right stick (dead zone half travel) or, while R2 is held, the
face buttons per `mupen64plus-{r,l,d,u}-cbutton`. With `alt-map=True`: A/B
on B/Y, C-buttons on A/X/L/R, R on R2, L on Select. Libretro A and X are
otherwise unused. Our provider also synthesises D-pad presses from the
left stick for every core, which the N64 core passes to the game as real
D-pad input — that must be off for this core.

1. Add `GameButton` cases for the Z trigger (`l2`) and the second right
   shoulder (`r2`), with remapping in `ControllerSettingsView` and defaults
   that match the core's descriptors (Z → left trigger, R → right shoulder,
   C-buttons → right stick). Consider a "C-buttons on face buttons" preset
   using the core's `mupen64plus-c-button-*` options for controllers without a
   comfortable right stick.
2. Analog dead zone and range mapping (`GCControllerAxisInput.value` is
   −1…1 → −0x7FFF…0x7FFF). Keep the existing stick-to-d-pad synthesis for
   digital cores; for N64 the d-pad must stay the d-pad.
3. Capability gate: `BundledLibretroCore.requiresAnalogController` (true only
   for `mupen64plusNext`). The library card and launch path check for a
   connected `GCExtendedGamepad`; with only the Siri Remote, show a "Connect a
   game controller" state instead of launching. Reuse the pattern that gates
   BIOS-dependent cores (`requiresBIOS`).
4. Rumble (`GET_RUMBLE_INTERFACE` → `GCDeviceHaptics`) is optional; leave it
   declined unless it is cheap once the rest works.

Exit: on-device playthrough of a controller-heavy title (a public-domain or
homebrew N64 ROM from the review library, per
`review-library-marketing-safe-titles`) with every control verified.

### Phase 5 — Library, docs, and release (S)

1. Flip `n64` / `ique-player` from "Core not in this build" to supported in
   `docs/platform-support.md`, the resolver in `LibraryView.swift`, and the
   slug test (all three together, per `CLAUDE.md`). Add the
   controller-required copy.
2. Update `docs/current-status.md` with what was verified and on which
   device/OS, `docs/core-build-learnings.md` with the Makefile quirks found, and
   `docs/core-verification-learnings.md` with the N64 frame budget (the
   interpreter's first frame is slow; budget generously and exit early on the
   first picture, as that doc already advises).
3. Run the full `docs/release-workflow.md` checklist: tests, build-number
   bump, commit, push, archive, internal TestFlight upload, merge to `main`.
   External TestFlight remains behind the release gates.

### Phase 6 — Qualification on Apple TV 4K (3rd gen) (L, overlaps 2–5)

This is where the plan can still fail. Record every result in
`docs/current-status.md`.

- **Speed:** sustained frame rate with the cached interpreter across at least
  three titles of different CPU load, at 960×540 and 1280×720 render sizes.
  If a title cannot hold speed, the fallbacks are (in order) lower render
  resolution, `pure_interpreter` is *slower* so never that, and finally
  documenting the title as unsupported. There is no dynarec option on tvOS.
- **Thermal:** 30 minutes continuous play; watch for throttling.
- **Audio:** the core's sample rate is set by the game (typically 32–44.1 kHz)
  and can change; confirm `LibretroAudioPlayer` handles a rate change
  mid-session.
- **Saves:** RomM `.srm` download → play → upload → load in RomM's web player;
  RomM save state (RASTATE) both directions.
- **Lifecycle:** the 20-cycle teardown gate and the background/foreground gate
  from Phase 3.
- **Simulator caveat:** the simulator's GLES works and is fine for the host
  unit tests, but timing, thermal, and context lifecycle are device-only
  results (`docs/on-device-testing.md`).

## Risks and open questions

| Risk | Mitigation |
| --- | --- |
| Cached interpreter is not fast enough on the A15 for popular titles. | Phase 0 measures it before any GL work is spent; the decision to continue is made on that number. RetroArch tvOS users run the same configuration, so the expectation is "most titles playable, not all". |
| Apple removes OpenGL ES from a future tvOS. | Precedent is that deprecated-but-shipping frameworks stay for years; the ANGLE route stays documented as the escape hatch. Keep all GL code in one C/Objective-C target so a swap is contained. |
| App Review objects to deprecated API usage. | Not a rejection reason in Apple's guidelines; RetroArch ships this. Note it in the submission material in `docs/legal/`. |
| GLideN64 needs a GLES3 feature Apple's implementation lacks (e.g. specific texture formats, `glDrawBuffers`, buffer storage). | Apple's GLES3 is complete for 3.0; GLideN64 already runs on tvOS RetroArch. If a feature is missing, GLideN64 has fallbacks driven by core options (`EnableFBEmulation`, `EnableCopyColorToRDRAM`, `EnableHWLighting`). |
| The `-Ofast -ffast-math` upstream flags cause differences from the reference build. | Accept upstream's flags; they are what every other tvOS build of this core uses. |
| Missing Angrylion license file in the vendored tree. | Resolve in the ledger in the Phase 0 change, or build with `HAVE_THR_AL=0` and use GLideN64 for the proof instead (costs the no-GL proof step). |
| Analog input changes the shared `Channel3LibretroInput` struct and every caller. | Additive fields with zero defaults; a unit test pins that digital cores see identical input before and after. |
| The test RomM server may have no N64 ROMs. | First task of Phase 0: add at least one marketing-safe N64 title (homebrew or public-domain) to the server before starting. |

Open questions to settle during Phase 0:

- Keep Angrylion in the shipped binary as a user-selectable "accuracy" renderer,
  or strip it (`HAVE_THR_AL=0`) once GLideN64 works? Stripping shrinks the
  binary and the license closure.
- Does `GET_INPUT_BITMASKS` need to be granted for the input plugin to behave
  well, or is the per-button path fine? (Either is legal; test both.)
- Which render resolution is the tvOS default: 960×540 (2× N64) or 1280×720?

## Session learnings and Phase 1 hand-off (September 17, 2026)

Phase 0 landed in build 49 (commits 6bb1f3a, db528d0, 2717520, 37ee5b8). The
OpenGL ES work (Phases 1–3) is deliberately deferred to a fresh session; start
it from this section.

### What is true now

- Mupen64Plus-Next is bundled, pinned at `6752836`, with ParaLLEl RDP/RSP and
  the lightning JIT compiled out. Build quirks are in
  [`core-build-learnings.md`](core-build-learnings.md) (bundled zlib `fdopen`,
  libpng's `TARGET_OS_MAC`, flags reaching the assembler, make-argument
  splitting, the stale `lightning/gnulib` gitlink).
- The app **offers N64 for play** through Angrylion (deviation from the plan,
  at the maintainer's request), so build 49 is the first real-hardware
  qualification of the core. No real game had run against it at upload time;
  the maintainer's TestFlight session is that test. Whatever it shows goes in
  `current-status.md` before Phase 1 starts.
- `requiresHardwareRenderer` now means "has no software renderer" and lists
  only ParaLLEl N64 and PPSSPP. When GLideN64 becomes the default, keep
  Angrylion selectable rather than deleting it: it is the only renderer that
  works without a GL context and the only way to bisect "GL bug" from "core
  bug".
- Host: `channel3_libretro_create_with_options` pins options **before**
  `retro_set_environment`/`retro_init`. Applying them after creation was
  wrong; the fixture core, which reads options in `retro_init`, caught it.
  `channel3_libretro_set_option` on a live session sets a one-shot
  `GET_VARIABLE_UPDATE`. Analog sticks and L2/R2 are in
  `Channel3LibretroInput`, answered for `RETRO_DEVICE_ANALOG` and joypad ids
  12/13; digital cores see nothing new (`AnalogInputTests`).
- Input is translated per core: `LibretroSession.step` runs every snapshot
  through the core's `LibretroInputProfile` (`.retroPad` keeps the left
  stick doubling as the D-pad; `.nintendo64` does not, and remaps to the
  alt-map ids). The provider itself reports the D-pad and sticks separately
  and knows nothing about cores (`InputProfileTests`, build 51).
- Provenance scripts walk submodules with `core_submodule_status_recursive`
  (bash) / `submodule_status_recursive` (Python), never
  `git submodule status --recursive`. Notice embedding covers header-only
  licenses (xxHash, libretro-common, zlib, libpng) and GlideHQ's
  `gpl-2.0.txt`. All release gates expect 25 cores / 26 dSYMs.
- Ledger findings G22 (Angrylion has no license text in the tree; upstream is
  MIT) and G23 (gles2n64 GPLv3 text inside GPLv2-declared GLideN64) block
  external distribution of this core, not internal testing.
- The simulator app is paired to the review server
  (`channel3-review.longhair-tet.ts.net`), and its bearer token lives in the
  app's Keychain (`KeychainCredentialStore`, service `games.channel3.atv`,
  account `StorageKey.deviceCredentials`, JSON `{origin, session.accessToken}`).
  `ServerRomGameplayTests` reads only env / `UserDefaults` / Info.plist. A
  simulator-only fallback that reads that Keychain item would let the
  server-ROM suite run without pasting a token; it was started and not
  finished. On device it cannot work (different bundle id, separate Keychain).

### Strategy learnings (from the maintainer's questions)

- Charging for the app is not the licensing problem; every N64 component is
  GPL/MIT/BSD/CC0 and the GPL permits sale. The open question is Apple's
  terms versus GPL (counsel brief §5.1/§5.2, Tier 1), price or not.
- Downloading cores at runtime was considered and rejected: tvOS refuses
  unsigned native code at `dlopen`, tvOS has no WebKit, Guideline 2.5.2
  forbids it, and it would not cure a non-commercial clause anyway.
- A paid **streaming client** with emulation on the user's own server is the
  only route with no copyleft in the app; RomM 5.1's Emulator Streaming is
  browser-only and has no N64 container today. ares (ISC) is the only
  permissively licensed N64 engine, needs Vulkan (MoltenVK) and a JIT it
  cannot have on tvOS, so it is a spike, not a plan.

### Phase 1 starting checklist

0. **Input first.** Build 50 proved the core draws; the three control
   problems in `current-status.md` (build 50 entry) are cheap and block
   every further play test: stop the stick-to-D-pad synthesis for analog
   cores, map physical A/B to N64 A/B (libretro B/Y), confirm the C-stick
   sign in Super Mario 64. Ship that as its own internal build.
1. Read `current-status.md` for the latest device result.
2. Branch from `main`; bump the build number only when a build ships.
3. Implement the C-side contract from **Phase 1** above in a new
   `LibretroGLHostC` target (or a `TARGET_OS_TV`-guarded file in
   `LibretroHostC`): accept `SET_HW_RENDER` for `OPENGLES3`/`OPENGLES2`,
   create an `EAGLContext`, an FBO with colour texture + depth renderbuffer
   sized from `max_width`/`max_height`, answer `get_current_framebuffer` and
   `get_proc_address` (`dlsym(RTLD_DEFAULT, …)`), call `context_reset` after
   `retro_load_game`, `context_destroy` before `retro_unload_game`, make the
   context current on the stepping thread, and handle
   `RETRO_HW_FRAME_BUFFER_VALID` / `NULL` in `video_refresh`. Answer
   `GET_PREFERRED_HW_RENDER` with `OPENGLES3`.
4. First slice: `glReadPixels` into the existing CPU frame with a vertical
   flip (`bottom_left_origin=true`), so `FrameContentInspector` and the
   simulator suites work unchanged. Add a fixture-core test that requests
   `SET_HW_RENDER`, clears to a colour, and asserts the read-back pixel.
5. Flip `launchCoreOptions` for Mupen64Plus-Next to
   `mupen64plus-rdp-plugin=gliden64` **and** `-rsp-plugin=hle` (HLE is the
   fast RSP and only Angrylion needs LLE), add `mupen64plus-aspect=16:9
   adjusted` and a `-169screensize` of `960x540` to start, keep
   `-cpucore=cached_interpreter`. Keep the Angrylion + CXD4 pair reachable
   as an override for tests and bisection; the renderer-selection smoke test
   must then assert on whichever pair the app pins.
6. Then Phase 2 (IOSurface shared with a `CAMetalLayer`) and Phase 3
   (stop the step clock before background; no `context_reset` on
   foreground because the core asked for `cache_context=true`).
7. Open questions still open: `GET_INPUT_BITMASKS` grant or decline (test
   both); whether to ship Angrylion as a user-selectable renderer; default
   render resolution.

## Files this plan touches

- `Vendor/Mupen64PlusNext` (new submodule), `.gitmodules`
- `Scripts/build-libretro-cores.sh` (table row, any patch under the patch dir)
- `LibretroCores/mupen64plus-next-core.json` (new)
- `docs/license.md`, `THIRD_PARTY_NOTICES.md`
- `Packages/Channel3Shared/Sources/LibretroHostC/LibretroHost.c`, `include/LibretroHost.h`
- `Packages/Channel3Shared/Sources/LibretroGLHostC/` (new: EAGL context, FBO, IOSurface)
- `Packages/Channel3Shared/Sources/EmulatorKit/LibretroSession.swift`, `ControllerInputProvider.swift`, `LibretroAudioPlayer.swift`
- `Packages/Channel3Shared/Tests/` (host GL tests, input contract tests, option override tests)
- `Channel3/App/LibraryView.swift` (resolver, gameplay surface, controller gate), `ControllerSettingsView.swift`
- `Channel3Tests/BundledCoreSmokeTests.swift`, `ServerRomGameplayTests`
- `docs/platform-support.md`, `docs/current-status.md`, `docs/core-build-learnings.md`, `docs/core-verification-learnings.md`, `docs/hardware-rendered-cores.md`
