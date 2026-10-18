# Core verification learnings

What qualifying the bundled libretro cores actually taught us. Companion to
[`core-build-learnings.md`](core-build-learnings.md), which covers *building*
cores; this covers proving one **works**. Read it before changing the core
suites, the libretro host, or the ROM launch path.

Written after a user report that "Commodore 64 just black screens, with no core
for it" turned out to be one true symptom, one false claim, and three unrelated
defects underneath.

## 1. Bundling a core proves almost nothing

The inventory grew to 24 bundled cores while only 8 had ever run a real game,
and the docs and website said "supported" for all of them. The gap was invisible
because nothing measured it.

Keep the tiers in [`current-status.md`](current-status.md) honest:

- **Loads and initialises** — `retro_init`/`retro_deinit` succeed. This is a
  packaging and linkage check. It says nothing about whether a game runs.
- **Runs real content** — a real ROM from the paired server produces a real
  picture. This is the only tier that justifies calling a platform supported.
- **Cannot work as shipped** — needs firmware we do not distribute.

A core moves up a tier only by evidence. Nothing else counts.

## 2. `framesRendered > 0` is not a rendering assertion

The original on-device suite counted frames. But a core with no BIOS, a failed
autostart, or a stalled CPU still calls `video_refresh` every frame — so the
counter proves the core is spinning, not that anything was drawn. Every core
that has ever rendered a black screen passed that check.

Assert on the **picture**: sample a grid and require that at least two pixels
differ (`FrameContentInspector`). It is deliberately the weakest useful
assertion — any variation counts — because anything stricter starts failing
legitimately dark frames. Report *what* a blank frame held, too: "every sample
`#000000`" (nothing rendered) and "every sample `#6C5EB5`" (powered on, drew its
background, no content) are different diagnoses.

Because everything now rests on that helper, it is a named type with its own
tests against synthetic frames. A detector stuck at `true` silently restores the
old behaviour.

## 3. Time-to-first-pixel varies by two orders of magnitude

Measured, first drawn frame:

| Core | Frames |
| --- | --- |
| Beetle PCE Fast | 1 |
| Stella 2014 | 2 |
| Gambatte | 3 |
| FCEUmm | 18 |
| BlastEm | 21 |
| Gearsystem | 22 |
| PCSX-ReARMed | 5 |
| mGBA | 77 |
| **bsnes (ActRaiser)** | **303** |

A 180-frame (3s) budget reported bsnes as blank. It was fine — SNES and disc
titles routinely hold black through init and logos. **Judging a core inside its
boot window accuses it of a fault it does not have**, and that false positive
cost real time chasing a non-existent regression.

Budget generously and **exit early on first picture**: a ceiling is not a cost.
Home computers that boot to a prompt and then autostart from media (VICE, PUAE,
Atari800, DOSBox Pure) need thousands of frames — a C64 spends seconds in KERNAL
boot and drive load before a game appears.

## 4. The host must answer core options

`LibretroHost.c` declined `RETRO_ENVIRONMENT_GET_VARIABLE` and never implemented
`SET_VARIABLES`, so **no core ever received an option or its declared default**.

That is not cosmetic. A core's option struct is typically zero-initialised, and
cores push those zeroes into emulator state on startup. For VICE it zeroed the
VIC-II brightness, contrast and saturation resources against a factory default
of 1000 — collapsing the palette so every C64 frame rendered pure black while
the machine itself was perfectly healthy.

Cores using the v2 option interfaces need no extra handlers: leave
`GET_CORE_OPTIONS_VERSION` unanswered and each core's own libretro-common shim
converts its v2 definitions down to legacy `retro_variable` entries. Decline
unknown keys rather than answering with an empty string — a successful call
reads to a core as "the user chose this".

## 5. Cores have small path buffers, and truncate silently

PCSX-ReARMed defines `MAXPATHLEN 256` and `strncpy`s into it. A longer path is
cut without warning and the open fails with **file-not-found for a file that
exists** — indistinguishable from a bad ROM:

```
Could't open '/…/expanded-4590E4D2-B8F4-43C1-94C0-D' … No such file or directory
```

That path is truncated mid-UUID at exactly 255 characters. libretro says nothing
about path length and cores disagree, so budget against the smallest known
buffer (`ServerConnectionCoordinator.maximumCorePathLength`). Keep staging
directory names short — two UUIDs is 72 characters of pure overhead — and
shorten a staged file's name (hash suffix for uniqueness) when it would still
overflow. Only the disposable staged copy is renamed; the library keeps the real
name.

## 6. RomM serves whatever was uploaded

A "ROM" may be a ZIP, a multi-file set, or a bare disc track. A CD core is handed
a **cue sheet**, not a raw image: the cue carries track layout and sector mode.
A PlayStation title stored as a lone `.bin` with no `.cue` is common, and the
core simply rejects it.

Synthesise the missing sheet: read the first sector, require the raw-sector sync
pattern `00 FF*10 00`, take the mode byte, write a single-track cue beside the
image. An existing cue always wins — it carries real track boundaries a
synthesized sheet cannot recover. Never invent a cue for a file without the sync
pattern; that is a guess.

## 7. Read the core's own log first

Every root cause in this effort came from the core's stderr, not from reasoning
about Swift:

- `Set resource: VICIIColorBrightness => 0` → the option plumbing gap.
- `Could't open '/…-94C0-D'` → the path-length truncation.
- `cdrom precache: 12 buffers` → proof the synthesized cue *was* working, which
  stopped a wrong fix.

The host hands every core a real log callback, so this costs nothing. Two hours
of source reading were spent on hypotheses one log line would have settled.

**Beware the plausible red herring.** PCSX-ReARMed logs `No BIOS files found.`
on every launch. It is informational — its HLE BIOS is fine and PlayStation runs
with no firmware at all — but it sat directly above the real error and nearly
led to PS1 being wrongly classified as BIOS-blocked.

**Addendum (September 17, 2026):** the app never showed the log, so on a
television "the bundled core rejected this ROM" was the whole diagnosis. The
host now keeps a core's last `RETRO_LOG_ERROR` line and appends it to the
rejection message, and `probeBundledCoreLoadFailure` returns it, so a
content-free probe can assert *why* a bad ROM was refused. That is how
Mupen64Plus-Next's silent Angrylion-to-GLideN64 fallback (HLE RSP requested,
no LLE RSP compiled in) became a one-line finding instead of a device
mystery. Probes also pin the same `launchCoreOptions` as a real launch,
because a core's default configuration can be one the host never runs.

## 8. Distinguish "needs firmware" from "broken"

Three bundled cores cannot boot without files Channel 3 does not distribute:
Gearcoleco (`colecovision.rom`), Beetle Saturn (`sega_101.bin`/`mpr-17933.bin`),
Beetle PC-FX (`pcfx.rom`). Gearcoleco is the dangerous one: it logs "BIOS not
found" and **keeps running**, so it reaches the user as a black screen rather
than an error. These are blocked before launch by `PlatformSupport.requiresBIOS`.

Cores with a built-in replacement are *not* blocked and must not be: PCSX-ReARMed
(HLE BIOS), melonDS (FreeBIOS), PUAE (embedded AROS Kickstart), VICE (embedded
C64 KERNAL/BASIC/chargen). Read the vendored source before classifying a core
either way — the filenames in `requiredBIOSFileNames` each came from the core's
own load path, and a regression test fails if a submodule bump changes them.

## 9. An untested core must not read as a passing one

A core with no matching ROM on the server used to be skipped silently. That is
exactly how VICE stayed unverified across five builds while the platform was
advertised. The suite now **fails** on a coverage gap, and a rejected load counts
as a failure rather than as "exercised" — a platform the user cannot play is a
failure, however cleanly it declines.

Equally, one flaky download must not abort the run: losing twenty cores'
coverage to a dropped connection reads as a core fault when it is a network
fault. Downloads fail per-core.

## 10. The simulator is the right first instrument

Emulation logic is deterministic and identical, so a core that renders black on
hardware renders black in the simulator — and iteration is far faster. The C64
root cause was found entirely off-device, with no ROM and no server, by booting
VICE from a synthesized empty disk (a C64 draws READY from ROM with no media).

It cannot *qualify* a core: the faults that justify the hardware suite (the
Beetle PCE Fast main-thread stack overflow) are device-only by nature. Find bugs
on the simulator; confirm fixes on the Apple TV.

## 11. Content-free probes go a long way

`docs/coordination.md` forbids bundling ROM content, and that constraint turned
out to be a feature. A synthesized empty D64 (683 blocks of zeroes — a formatted
floppy's structure, no content) reproduced the entire C64 fault, and synthetic
2352-byte sector headers cover the cue logic. Reach for a generated probe before
reaching for a real game.

## 12. Options must be answerable before `retro_init`

Cores read their options at different points: Mupen64Plus-Next in
`retro_load_game`, the fixture core in `retro_init`, others on the first
`retro_run`. A host-side override that is applied after
`channel3_libretro_create` therefore works for some cores and silently does
nothing for others. The host now takes overrides at creation
(`channel3_libretro_create_with_options`), before `retro_set_environment`
runs, and `channel3_libretro_set_option` on a live session flags a one-shot
`GET_VARIABLE_UPDATE`. The regression test is
`CoreOptionTests.hostOverridesWinOverDeclaredDefaults`, which only passes
because the fixture asks at the earliest possible moment.

## 13. Analog input is part of the shared contract now

`Channel3LibretroInput` carries both sticks (libretro range ±0x7FFF, positive
Y down) and L2/R2. `GameInput` keeps controller-framework orientation
(positive Y up) and `GameInput.libretroAxis` does the scaling and flip, so
the two conventions never meet outside one function. Cores that only read
joypad ids are unaffected, and `AnalogInputTests` pins that an idle
`GameInput` is byte-identical to the pre-analog contract from the core's
point of view. When a core "ignores the stick", check the device index and
id it asks for before touching the controller code: Mupen64Plus-Next reads
index 0 for the control stick and index 1 for the C-buttons.

## 14. A software renderer is the bisection tool for hardware-rendered cores

Mupen64Plus-Next carries a CPU RDP (Angrylion) beside its OpenGL ES one.
Pinning `mupen64plus-rdp-plugin=angrylion` let the core be built, licensed,
input-tested, and shipped to internal testers before a single line of GL
existed, and once the GL host lands it stays the way to tell a GL-context
fault from an emulation fault. Keep it selectable.

## 15. Listing options means keeping the whole declaration, and v1/v2 never arrive

The host answered `GET_VARIABLE` from a table that kept only each option's
key and default; the description and the other choices were parsed away in
`record_core_options`. The in-game menu (issue #5) needs all of it, so the
table now holds the declaration whole (`Channel3CoreOptionDeclaration`:
key, description, the unsplit `a|b|c` list, default) and two accessors
enumerate it with the value `GET_VARIABLE` would answer right now. Three
things to keep straight when touching this:

- **The strings belong to the session.** They live until the core next
  calls `SET_VARIABLES` (some cores re-declare after load) or the session is
  destroyed. `LibretroSession.refreshCoreOptions` copies them into Swift
  immediately; never hand the raw pointers up.
- **v1/v2 options reach the host as v0.** The host does not answer
  `GET_CORE_OPTIONS_VERSION` (52), so a core built with libretro-common's
  `libretro_set_core_options` helper treats the frontend as version 0 and
  converts its `retro_core_option_definition`/`_v2` table into
  `retro_variable`s before calling `SET_VARIABLES`. That is why the fixture
  core and every bundled core so far list their options with the v0
  "Description; a|b|c" strings. Answering version 1 or 2 would stop that
  fallback, and until the host also parses the v1/v2 structs every option
  list would silently become empty — the C64-goes-black defect of §4 again.
  Categories and sublabels from v2 are the price of staying at v0.
- **`set_option` on a live core is not the whole story.** It pins the value
  and raises `GET_VARIABLE_UPDATE` once, which is enough for options a core
  re-reads per frame or on the next `retro_run`. Options read only during
  `retro_init` (§12) change nothing until the next launch; `CoreOptionStore`
  keeps the choice and `init(core:…)` pins it before `retro_init`, which is
  the same path `launchCoreOptions` uses. The menu says so rather than
  pretending every change is immediate.
