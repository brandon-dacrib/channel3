# Hardware-rendered cores (N64, PSP, and friends)

Status: **design reference / not implemented.** This document scopes what it
would take to host libretro cores that render through a GPU context instead of
a CPU framebuffer. The executable plan for Nintendo 64 is
[`n64-support-plan.md`](n64-support-plan.md) (September 17, 2026); where the two
disagree, the plan wins. Corrections found while writing it:

- The host has implemented `SET_VARIABLES` / `GET_VARIABLE` since the C64 fix,
  so core options are no longer part of the gap; what is missing is a way for
  Swift to override an option before load.
- tvOS does not lose GL contexts on background. The real constraint is that
  issuing GL commands while backgrounded terminates the process, so the step
  clock must stop first. Mupen64Plus-Next requests `cache_context=true` and
  must not receive a spurious `context_reset` on foreground.
- Mupen64Plus-Next's Angrylion RDP renders on the CPU and hands
  `video_refresh` a pixel buffer, so the core can be built, licensed, and
  proven on the existing software host before any GL work.
- Vulkan is avoidable entirely by building with `HAVE_PARALLEL_RDP=0
  HAVE_PARALLEL_RSP=0 LLE=0`; ParaLLEl-N64 is not pursued.
- tvOS App Store apps cannot JIT; the upstream `tvos-arm64` target already
  builds without a dynarec and defaults to the cached interpreter.

## Why we don't support them today

EmulatorKit's frontend is a **software-only** libretro host. The C shim
(`Packages/Channel3Shared/Sources/LibretroHostC/LibretroHost.c`) speaks exactly one
video dialect:

- The environment callback handles a small whitelist and its `default` case
  returns `false` (`LibretroHost.c:158`). It never answers
  `RETRO_ENVIRONMENT_SET_HW_RENDER`.
- `SET_PIXEL_FORMAT` accepts only `XRGB8888` / `RGB565` (`LibretroHost.c:144`) —
  CPU pixel formats.
- `video_refresh` treats the core's `data` pointer as a **CPU-side pixel array**,
  reads it row-by-row, and converts it into our texture (`LibretroHost.c:162`).
  It is then surfaced to Swift as a `CGImage` in `LibretroSession.publishFrame`
  (`LibretroSession.swift:301`).

libretro and RetroArch support N64/PSP fine — the gap is entirely on our side.
Cores such as **mupen64plus-next**, **parallel-n64**, and **PPSSPP** call
`RETRO_ENVIRONMENT_SET_HW_RENDER` at load time to request an OpenGL(ES)/Vulkan
context, render into a frontend-provided framebuffer object, and then signal
`video_refresh(RETRO_HW_FRAME_BUFFER_VALID, …)` — a sentinel, *not* a pixel
pointer. With our host, `SET_HW_RENDER` returns `false`, so the core either
refuses to initialize or has no valid context, and even if it limped past that,
`video_refresh` would try to `memcpy` a GPU handle as if it were raw pixels.

> Note: `BundledLibretroCore` (`LibretroSession.swift:47-52`) already *enumerates*
> `mupen64plusNext`, `parallelN64`, and `ppsspp` with framework names, but no
> build script produces those frameworks and the host cannot run them. They are
> dead enum cases today, not partial support — supporting them means the work
> below, not a build-table entry.

## The contract we have to implement

This is the documented, public libretro hardware-render contract (see
`libretro.h` / <https://docs.libretro.com>). During `retro_load_game`, a HW core
calls `RETRO_ENVIRONMENT_SET_HW_RENDER` with a `struct retro_hw_render_callback`:

| Field | Who provides it | What we must do |
| --- | --- | --- |
| `context_type` | core | Create a matching context: `OPENGLES2` / `OPENGLES3` / `OPENGL` / `VULKAN`. Reject types we don't back. |
| `version_major/minor`, `depth`, `stencil`, `bottom_left_origin`, `cache_context` | core | Honor when building the FBO and when flipping the presented image. |
| `context_reset` | core | Call **after** the context is live, and again after any context loss. |
| `context_destroy` | core | Call before we tear the context down. |
| `get_current_framebuffer` | **frontend** | Return the GL FBO id the core should render into this frame. |
| `get_proc_address` | **frontend** | Resolve GL/GLES entry points (dlsym / eglGetProcAddress). |

Per frame after this handshake: the core binds our FBO, renders, and calls
`video_refresh(RETRO_HW_FRAME_BUFFER_VALID, w, h, 0)`. We then present the FBO's
color attachment. Vulkan cores negotiate differently, via
`RETRO_ENVIRONMENT_GET_HW_RENDER_INTERFACE` returning a
`retro_hw_render_interface_vulkan` — meaningfully more surface than GL.

HW cores also require a much larger environment-callback whitelist than we
implement today: `SET_CORE_OPTIONS` / `SET_CORE_OPTIONS_V2` /
`GET_CORE_OPTIONS_VERSION` and `GET_VARIABLE` (GLideN64 selects its RDP plugin
and resolution through core options — non-negotiable), `GET_PREFERRED_HW_RENDER`,
`SET_HW_SHARED_CONTEXT`, `GET_INPUT_BITMASKS`, `GET_RUMBLE_INTERFACE`. Each is a
small addition to the `switch` in `LibretroHost.c`.

## The graphics-backend decision (do this first)

Apple deprecated OpenGL ES on iOS/tvOS 12. It still links and runs, but it is the
single biggest risk to this feature and gates everything else. Three routes:

1. **OpenGL ES directly (EAGLContext).** Least code — GLES2/GLES3 cores talk to a
   real GLES context; render into a GLES FBO; `glReadPixels` back into the
   existing `CGImage` path for a first slice, or present via `CAEAGLLayer` later.
   Downside: uses deprecated Apple API. App Store still accepts it *today*; it is
   a long-term liability and could be pulled in a future OS.
2. **ANGLE (GLES-over-Metal).** Bundle `libEGL`/`libGLESv2`; cores still think
   they speak GLES, ANGLE translates to Metal. No deprecated Apple API. Cost: a
   large third-party binary dependency, its own build + provenance + license
   rows, and codesigning of the embedded dylibs.
3. **MoltenVK (Vulkan-over-Metal).** Required for `VULKAN`-context cores
   (parallel-n64's paraLLEl-RDP, PPSSPP Vulkan backend). Also large; Apache-2.0.

**Recommendation:** spike route 1 (EAGL + GLES3) for a mupen64plus-next vertical
slice to validate the whole pipeline cheaply, while treating ANGLE (route 2) as
the shippable target for the App Store. Defer Vulkan/MoltenVK (route 3) — it only
buys parallel-n64/PPSSPP-Vulkan and roughly doubles the graphics surface.

## Work breakdown

**Phase 0 — Backend spike.** Stand up one GLES3 context, prove `get_proc_address`
and an FBO round-trip with a throwaway triangle, decide EAGL-now / ANGLE-later.

**Phase 1 — HW-render host (C shim).** Implement `SET_HW_RENDER` negotiation,
context creation, FBO allocation sized to `max_width`/`max_height` from
`retro_get_system_av_info`, `get_current_framebuffer` / `get_proc_address`, and
`context_reset` / `context_destroy` dispatch. Add the `RETRO_HW_FRAME_BUFFER_VALID`
branch to `video_refresh`. Expand the environment whitelist (core options, etc.).

**Phase 2 — Presentation.** First slice: `glReadPixels` → reuse
`LibretroSession.publishFrame`'s `CGImage` path (correct, slow, honors
`bottom_left_origin` with a flip). Real answer: a Metal-backed presentation layer
that composites the GPU texture without a CPU round-trip.

**Phase 3 — Threading & lifecycle.** The GL context must be current on the thread
that calls `retro_run`; today `step()` runs on `@MainActor`. iOS/tvOS **lose the
GL context on background** — we must catch that, tear down, and re-issue
`context_reset` on foreground. Prove teardown across repeated launches (the
existing 20-cycle gate).

**Phase 4 — Input model expansion.** `GameInput` / `Channel3LibretroInput`
(`LibretroSession.swift:5`, `LibretroHost.c`) is a fixed **12-button digital**
struct. N64 needs an **analog stick + C-buttons + Z + L/R**; PSP needs an analog
stick. This is a real API change to the input structs *and* to controller mapping
— coordinate with controller support, it is not localized to EmulatorKit.

**Phase 5 — Core integration & licensing.** Add the core as a pinned `Vendor/`
submodule with a build script and `LibretroCores/*-core.json` provenance manifest;
record every artifact in `docs/license.md` and `THIRD_PARTY_NOTICES.md` in the
same change (per the licensing-ledger rule). mupen64plus-next + GLideN64 are
GPLv2; ANGLE is BSD-family; MoltenVK is Apache-2.0. **None carry the
non-commercial clauses that got Snes9x / Genesis Plus GX pulled** — but confirm
each per `docs/license.md` before adding.

**Phase 6 — Qualification.** Sustained full-speed play on Apple TV 4K (3rd gen),
thermal behavior, background/foreground context-loss recovery, audio timing, and
clean teardown. Real hardware, not just the simulator, for anything touching
context lifecycle.

## Using RetroArch as a reference — not a source

RetroArch has a complete, working implementation of all of the above, including
Apple GL/Metal context management. **Study it to understand the contract; do not
copy code.** RetroArch is GPL-licensed and this project is AGPL-3.0-only; lifting
its source would create a provenance and license-compatibility problem we do not
want. What we may freely rely on: the *public, documented* libretro API in
`libretro.h`, the docs at libretro.com, and our own reading of how the callbacks
are *meant* to behave. Anything we write is original and gets its own license
ledger row. If any snippet is ever adapted rather than authored fresh, it must be
recorded in `docs/license.md` with its upstream provenance and license — no
exceptions.

## Open questions to resolve on the branch

- EAGL-now vs. ANGLE-first — how much App Store deprecation risk are we willing to
  ship on for the initial beta?
- Does the first target stay N64-only (mupen64plus-next + GLideN64, GL) so we can
  avoid Vulkan/MoltenVK entirely for v1?
- Where does analog input live in the shared input contract, and does it change
  the persisted controller-mapping format?
- Presentation: is a `glReadPixels` bridge acceptable for the beta, or do we need
  the Metal compositor before N64 is playable at full speed on Apple TV 4K?
