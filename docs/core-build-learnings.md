# Libretro core build and qualification learnings

**Recorded:** July 16, 2026, during the EmulatorJS default-core expansion
(23 new cores). These are the non-obvious findings future core work should
not have to rediscover. Provenance for each core is in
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
  `romm5_libretro_probe` (dlopen → symbol resolution → callback registration →
  `retro_init` → `retro_deinit`) caught the PUAE crash immediately. The
  app-hosted `BundledCoreSmokeTests` runs it for all 26 bundled cores on the
  Apple TV simulator in under a second. It qualifies startup only: gameplay
  still needs real ROM content, and CD systems additionally need user-supplied
  BIOS files that romm5 does not distribute.

## Rendering constraints

- The frontend is software-rendered (XRGB8888/RGB565 → CGImage). Cores that
  require `SET_HW_RENDER` (OpenGL/Vulkan) cannot work at all:
  **mupen64plus_next / parallel_n64 (N64) and PPSSPP (PSP) are excluded** and
  their platforms intentionally show the missing-core error.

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
  executable fails app install). Delete the built `Romm5TV.app` from derived
  data products after changing the embedded-core set.
- **dSYM upload warnings for core frameworks are expected.** Cores are built
  by make without dSYM generation; App Store Connect uploads succeed with
  per-framework "Upload Symbols Failed" warnings (seen for VICE and Virtual
  Jaguar on build 7).
- TestFlight flow: bump `CURRENT_PROJECT_VERSION`, archive Release for
  `generic/platform=tvOS`, then `xcodebuild -exportArchive` with
  `.build/ExportOptions.plist` (`method=app-store-connect`,
  `destination=upload`, automatic signing).

## Licensing findings that gate distribution decisions

Five evaluated cores carry non-commercial terms (exact pinned license files
linked): [Snes9x](https://github.com/snes9xgit/snes9x/blob/b5cc7651f9fc02189cb51b5a43848877db5aec42/LICENSE),
[Opera/FreeDO](https://github.com/libretro/opera-libretro/blob/1edda8a2a6c6b9ae259d5c7cd7d54dcba9ee7e32/libopera/opera_arm.c),
[MAME 2003-Plus](https://github.com/libretro/mame2003-plus-libretro/blob/2cca4441706b952c2eaf8264713b53fd5452e0bd/LICENSE.md),
[PicoDrive](https://github.com/libretro/picodrive/blob/f0d4a0118a9733a1f10bce5a4ac772c474f9300d/COPYING),
[Genesis Plus GX](https://github.com/libretro/Genesis-Plus-GX/blob/fa4dca561e08d5be9077419f7b255e1da213ed21/license.txt).
Opera, MAME 2003-Plus, and PicoDrive were **dropped from the bundle the same
day** (their platforms — 3DO, Arcade, Sega CD/32X — are unsupported for now);
Snes9x and Genesis Plus GX remain bundled under the free-distribution posture
and stay blocked for any commercial release. Known substitution paths for a
paid build: bsnes (GPL-3.0) for SNES, BlastEm (GPL-3.0) for Genesis,
Gearsystem (GPL-3.0) for SMS/GG, current MAME (GPL-2.0+) for Arcade; no
differently licensed 3DO or Sega CD/32X core is known. Details in
[`license.md`](license.md).
