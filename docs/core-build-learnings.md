# Libretro core build and qualification learnings

**Recorded:** July 16–18, 2026, during the EmulatorJS default-core expansion
and TurboGrafx-16 hardware crash investigation. These are the non-obvious
findings future core work should not have to rediscover. Provenance for each
core is in
[`../LibretroCores/`](../LibretroCores/); compliance status is in
[`license.md`](license.md).

## Building libretro cores for tvOS

- **The common Makefile template mostly just works.** All 23 cores had
  `platform=tvos-arm64` support in their Makefiles. The working recipe is the
  FCEUmm pattern: pass `platform=tvos-arm64`, `IOSSDK=<sdk path>`, and override
  `CC`/`CXX` with an explicit `-target arm64-apple-tvos18.0[-simulator]
  -isysroot <sdk>`. `Scripts/build-libretro-cores.sh` is the table-driven
  form; per-core quirks live in its table, not in per-core scripts.
- **Bundled zlib copies break against modern Apple SDKs.** Several cores
  (MAME 2003-Plus, Atari800, VICE, Beetle PCE Fast) vendor an old zlib whose
  `zutil.h` defines `fdopen(fd,mode) NULL` on Apple targets, which then
  collides with the SDK's real `fdopen` declaration. Adding `-Dfdopen=fdopen`
  to the compiler flags neutralizes the macro without patching upstream.
- **mGBA needs `-DHAVE_XLOCALE`** on tvOS: its `formatting.h` typedefs a fake
  `locale_t` unless it knows `xlocale.h` exists, and the fake conflicts with
  the SDK's.
- **Objects must be scrubbed between target slices.** Upstream `clean` targets
  do not reliably invalidate objects when only the Apple target triple changes
  (device vs simulator), which can link simulator objects into a device
  binary. Clean with git: `git checkout -- . && git clean -fdxq` inside the
  submodule. A plain `find -name '*.o' -delete` is wrong because some
  submodules *track* prebuilt objects (PicoDrive ships gp2x `.o` files that
  must be restored, not deleted).
- **`pipefail` + `grep -q` is a trap in verification pipelines.** For large
  dylibs (MAME, Beetle Saturn), `grep -q` exits at the first match, `nm`/
  `otool` die with SIGPIPE, and `pipefail` marks the check failed. Let grep
  drain the pipe (`grep pattern >/dev/null`) instead of `-q`.
- Editing a bash script **while a previous invocation is still running**
  corrupts the running instance's parse position. Don't.
- **Mupen64Plus-Next (September 17, 2026)** needed three things on top of the
  common recipe. Its bundled zlib has the same `fdopen` macro as Atari800 and
  VICE (`-Dfdopen=fdopen`). Its bundled libpng 1.6.34 checks
  `defined(TARGET_OS_MAC)`, which Apple's `TargetConditionals.h` defines on
  *every* Apple platform, and then includes the classic Mac OS `<fp.h>`; its
  own guard skips that when `__cmath__` is defined, and nothing in the SDK uses
  that spelling, so `-D__cmath__=1` neutralises it. `-include math.h` looked
  cleaner but is wrong: the same `CC` flags reach the assembler for the core's
  `.S` files, which then choke on C typedefs. Finally, the table's "extra make
  arguments" column was passed to `make` as one word; it is now split on
  whitespace so `HAVE_PARALLEL_RDP=0 HAVE_PARALLEL_RSP=0 LLE=0` (Vulkan RDP and
  JIT RSP compiled out) reaches make as three variables. Upstream's tvOS block
  sets `-mappletvos-version-min=8.0` and `-Ofast`; both only warn under our
  `-target arm64-apple-tvos18.0`. The core links `OpenGLES.framework` for
  GLideN64 (129 undefined `gl*` symbols) — harmless while the Angrylion
  software RDP is selected, and the reason the library keeps N64 hidden until
  the host provides a GL context (`n64-support-plan.md`).

## Host (EmulatorKit/LibretroHostC) requirements the new cores exposed

- **Both audio callbacks must be registered.** Cores choose freely between
  `retro_set_audio_sample` (per-frame) and `retro_set_audio_sample_batch`;
  a never-registered callback is a NULL function pointer, not a graceful
  fallback. The host now forwards single samples into the batch buffer.
- **`RETRO_ENVIRONMENT_GET_LOG_INTERFACE` is effectively mandatory.** PUAE's
  fallback logger writes through a `FILE *` it never opens and crashed in
  `vfprintf` during `retro_init` when the host declined the interface. The
  host now provides a real stderr-backed log callback.
- **`GET_CAN_DUPE` is safe to advertise** — the host's `video_refresh` already
  keeps the previous frame on a NULL dupe submission.
- **A content-less probe is a cheap, high-value qualification gate.**
  `channel3_libretro_probe` (dlopen → symbol resolution → callback registration →
  `retro_init` → `retro_deinit`) caught the PUAE crash immediately. The
  app-hosted `BundledCoreSmokeTests` runs it for all 24 bundled cores on the
  Apple TV simulator in under a second. It qualifies startup only: gameplay
  still needs real ROM content, and CD systems additionally need user-supplied
  BIOS files that Channel 3 does not distribute.
- **Probe the load entry point too, on both Simulator and hardware.** Beetle
  PCE Fast declared its 1 MiB M3U playlist buffer on the stack. Clang inlined
  the CD branch into `retro_load_game`, so a normal HuCard launch overflowed
  tvOS's 1 MiB main-thread stack before the core examined the content. The
  tracked build patch moves that list to the heap. BundledCoreSmokeTests now
  gives PCE Fast a one-byte disposable .pce file and requires the real
  retro_load_game entry/return path to complete; content rejection is allowed
  because no ROMs are bundled. The lifecycle probe still runs for every core.
  Do not use one arbitrary fake file to test every core's content path: VICE,
  for example, aborts in its unsupported .rom reload path. Add a core-specific,
  redistributable fixture before qualifying another core's content path.
  Scripts/test-tvos-device-cores.sh runs the suite in a separately identified
  debug host on a dedicated Apple TV.

## Libretro-core troubleshooting playbook

When a core fails, first identify the furthest lifecycle stage it reaches. Do
not start by changing the ROM path or replacing the dylib: the stage and the
exception usually distinguish packaging, host-contract, core-input, and
platform-runtime failures.

1. **Load the module without content.** The lifecycle probe should cover
   `dlopen`/symbol lookup, callback registration, `retro_init`, and
   `retro_deinit`. A failure here points to architecture/platform packaging,
   missing symbols, or a host callback/environment contract. Inspect the
   artifact with `file`, `otool -L`, `otool -l`, `nm -gU`, and
   `codesign --verify`; confirm the device slice is `arm64`, the simulator
   slice is `arm64`-simulator, the load commands name the expected platform,
   and all non-system dependencies are embedded or otherwise available.
2. **Enter `retro_load_game` with a core-appropriate fixture.** A lifecycle
   pass does not prove content loading. Use a valid, redistributable fixture
   and the correct extension for that core. A one-byte probe is appropriate
   only when the goal is to exercise entry/return safety; it must not be used
   as a universal content fixture. The VICE `.rom` abort demonstrated that a
   malformed generic probe can create a false regression.
3. **Read the exception before changing code.** `dyld` errors and missing
   symbols indicate packaging or ABI problems. A null callback, `EXC_BAD_ACCESS`,
   or a crash in `retro_init`/`retro_load_game` indicates a host contract,
   core bug, or invalid input. `malloc` messages such as “pointer being freed
   was not allocated” often mean an unsupported-content error path was reached;
   reproduce with a valid fixture before attributing it to the host. “Thread
   stack size exceeded” or a `__chkstk_darwin` frame means inspect local arrays
   and compiler-generated stack allocation, especially when an optimizer may
   inline a rarely used branch into the common load path.
4. **Compare simulator and device deliberately.** The simulator is useful for
   repeatable lifecycle and API tests, but it can mask stack limits, signing,
   framework loading, audio timing, and controller behavior. A simulator pass
   does not clear hardware. Reproduce on a signed, separately identified Apple
   TV and preserve the full crash report, thread backtrace, core UUID, app
   build number, tvOS version, ROM extension, and whether the failure occurred
   before or after `retro_load_game` returned. Do not use the day-to-day or
   TestFlight device as the development target.
5. **Use the smallest reproducer, then instrument the right layer.** Reduce a
   failing launch to one core, one fixture, and one host operation. Add logging
   around module load, callback registration, `retro_init`, `retro_load_game`,
   and teardown. For simulator-only memory faults, Address Sanitizer or an
   LLDB breakpoint at the libretro entry point can identify the invalid access;
   keep the production/device build free of sanitizer-only behavior. For stack
   faults, inspect the generated prologue/disassembly and move oversized
   temporary state to a checked heap allocation rather than merely increasing
   an unrelated host buffer.
6. **Keep the regression layers separate.** CI should run the all-core
   lifecycle test on every change, plus focused load-entry tests for known
   regressions. Gameplay/content tests should be per-core and fixture-backed.
   A dedicated hardware runner should repeat the same test bundle on a signed
   Apple TV; reserve manual hardware sessions for controller, audio/video
   timing, signing, and real-game validation. When a local source fix is needed,
   keep it as a tracked patch, rebuild both device and simulator slices, and
   submit the focused change upstream when the bug is general rather than
   channel3-specific.

## Rendering constraints

- The frontend is software-rendered (0RGB1555/RGB565/XRGB8888 → CGImage). Cores
  that require `SET_HW_RENDER` (OpenGL/Vulkan) cannot work at all:
  **mupen64plus_next / parallel_n64 (N64) and PPSSPP (PSP) are excluded** and
  their platforms intentionally show the missing-core error.
- **The host must handle 0RGB1555 — it is the libretro *default*, not an
  opt-in.** A core that never calls `SET_PIXEL_FORMAT` is declaring 0RGB1555
  (15-bit). bsnes does exactly this and outputs `uint16` pixels. Build 11
  shipped a host that only knew RGB565/XRGB8888 and defaulted an unset format to
  XRGB8888, so every bsnes (SNES) frame was read as 4-byte pixels and came out
  garbled — a visible regression from the snes9x core it replaced, which had set
  the format explicitly. The conversion now lives in the unit-testable
  `channel3_libretro_convert_frame`, and `FrameRenderingTests` pins the output of
  all three formats plus an end-to-end CGImage render. Adding a new core: if it
  does not call `SET_PIXEL_FORMAT`, it is 0RGB1555; confirm real frames render
  in color before shipping.

## Simulator and release process findings

- **Unsigned simulator apps lost Keychain access on the tvOS 26.5 runtime.**
  `CODE_SIGNING_ALLOWED=NO` test runs fail device pairing with `-34018`
  (errSecMissingEntitlement) because the unsigned app has no
  application-identifier entitlement. This reproduces at the pre-expansion
  baseline, so it is runtime drift, not an app regression. CI's pinned Xcode
  16.4 runtime is unaffected. Locally: run simulator tests signed (omit
  `CODE_SIGNING_ALLOWED=NO`).
- **iCloud Drive corrupts code signing when build products live under
  `~/Documents`.** The repo sits in an iCloud-synced Documents folder; the
  file provider stamps `com.apple.FinderInfo` and `com.apple.fileprovider.fpfs#P`
  attributes onto freshly built bundles *while the build is running*, and
  codesign rejects them as "resource fork, Finder information, or similar
  detritus" — intermittently, whichever file the sync daemon touches first.
  `xattr -cr` cannot win the race (and cannot remove the SIP-protected
  `com.apple.provenance` attribute at all). Mitigations now in place: the
  embed scripts copy dylibs with `cp -X` so xattrs never enter the wrapper,
  and local builds/archives should use derived-data and archive paths
  *outside* any synced folder (Xcode's default `~/Library/Developer` derived
  data is safe; a repo-local `.build/DerivedData-*` path is not).
- **Removing a framework from the embed list leaves a stale, unlaunchable
  wrapper** in existing derived data (a framework directory with no
  executable fails app install). Delete the built `Channel3.app` from derived
  data products after changing the embedded-core set.
- **Every device core must ship a UUID-matched dSYM.** The core builders now
  preserve DWARF while retaining their upstream release optimization levels,
  finalize the framework install name, and invoke `dsymutil` before cleaning
  object files. `Scripts/embed-libretro-cores.sh` copies those dSYMs into
  Xcode's archive output and fails when UUIDs differ. This resolves the
  per-framework `Upload Symbols Failed` warnings seen through build 22 and
  restores useful symbolication for crashes inside a bundled core.
- TestFlight flow: run `Scripts/bump-build-number.sh`, archive Release for
  `generic/platform=tvOS`, then `xcodebuild -exportArchive` with
  `.build/ExportOptions.plist` (`method=app-store-connect`,
  `destination=upload`, automatic signing).

### Rebuilding and verifying core dSYMs

The repeatable release path is:

1. Run the appropriate core builder. All builders use the shared 24-core manifest and
   symbol helpers in `Scripts/libretro-core-symbols.sh`.
2. Require `Scripts/verify-core-dsyms.sh --artifacts .build/cores` to report 24
   matching artifact/dSYM UUID sets. A directory's existence is not sufficient.
3. Run `Scripts/test-core-dsym-pipeline.sh`. Its optimized fixture compares `__text`
   hashes from `-O2` builds with and without `-g`, then validates the final dSYM, so
   debug metadata cannot silently change the shipped optimization level.
4. After archiving, require
   `Scripts/verify-core-dsyms.sh --archive <archive>` to report exactly 25 valid
   dSYMs: `Channel 3` plus 24 core frameworks. Only then export/upload.

Several upstream makefiles needed narrowly scoped link changes so debug maps survive:
PUAE and VICE retain O3 while omitting their destructive `-s`; DOSBox Pure uses its
O2 `RELEASEDBG` mode with post-link stripping disabled; Beetle Saturn retains O2/LTO
and preserves the linker's LTO object through `dsymutil`. Gambatte and FCEUmm remain
O2. These exceptions belong in the table-driven builder, not manual release commands.

## Licensing findings that gate distribution decisions

Five evaluated cores carry non-commercial terms (exact pinned license files
linked): [Snes9x](https://github.com/snes9xgit/snes9x/blob/b5cc7651f9fc02189cb51b5a43848877db5aec42/LICENSE),
[Opera/FreeDO](https://github.com/libretro/opera-libretro/blob/1edda8a2a6c6b9ae259d5c7cd7d54dcba9ee7e32/libopera/opera_arm.c),
[MAME 2003-Plus](https://github.com/libretro/mame2003-plus-libretro/blob/2cca4441706b952c2eaf8264713b53fd5452e0bd/LICENSE.md),
[PicoDrive](https://github.com/libretro/picodrive/blob/f0d4a0118a9733a1f10bce5a4ac772c474f9300d/COPYING),
[Genesis Plus GX](https://github.com/libretro/Genesis-Plus-GX/blob/fa4dca561e08d5be9077419f7b255e1da213ed21/LICENSE.txt).
Opera, MAME 2003-Plus, and PicoDrive were **dropped from the bundle the same
day** (their platforms — 3DO, Arcade, Sega CD/32X — are unsupported for now);
Snes9x and Genesis Plus GX were removed from the build on July 17 and replaced by
bsnes (GPL-3.0-only) for SNES, BlastEm (GPL-3.0-or-later) for Genesis, and
Gearsystem (GPL-3.0-or-later) for SMS/GG. These replacements permit charging but
retain the separate GPL/App-Store review gate. Current MAME (GPL-2.0+) remains the
known substitution path for Arcade; no
differently licensed 3DO or Sega CD/32X core is known. Details in
[`license.md`](license.md).
