#!/usr/bin/env bash
# Builds the additional EmulatorJS default cores from pinned Vendor submodules
# for tvOS device and simulator into .build/cores. Usage:
#   bash Scripts/build-libretro-cores.sh [core-id ...]
# With no arguments every core in the table is built. Gambatte, FCEUmm, and
# BlastEm keep dedicated scripts.
set -uo pipefail

readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
readonly log_dir="${CORE_LOG_DIR:-$PWD/.build/corelogs}"
readonly patch_dir="$PWD/Patches"
source "$PWD/Scripts/libretro-core-symbols.sh"
jobs="$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
readonly jobs
readonly tvos_sdk="$(xcrun --sdk appletvos --show-sdk-path)"
readonly tvos_simulator_sdk="$(xcrun --sdk appletvsimulator --show-sdk-path)"

# id|vendor subdirectory|make directory (relative to vendor)|makefile|pinned commit|extra make arguments|extra compiler flags
# -Dfdopen=fdopen keeps bundled zlib copies from replacing fdopen with NULL,
# which conflicts with the tvOS SDK's fdopen declaration.
readonly core_table=(
  'mgba|MGBA|.|Makefile.libretro|6dce57eef127dc4cc292644f38196e0e7c58590c||-DHAVE_XLOCALE'
  'puae|PUAE|.|Makefile|6dec430be96028c4f85dde817c2ae23607d2de3c||'
  'stella2014|Stella2014|.|Makefile|4a7da82595d27b8df7af1ecb467a64b642a41bc9||'
  'atari800|Atari800|.|Makefile|9d3bcf283502512052e21c6f1453fbdf7aa3122b||-Dfdopen=fdopen'
  'prosystem|ProSystem|.|Makefile|363b6dfbd3e240762e022c2b4897b4fe55722be3||'
  'virtualjaguar|VirtualJaguar|.|Makefile|18828045f76a803206ebffc9b8d57842287b7552||'
  'handy|Handy|.|Makefile|bc55d462f0b2d6b073ea93dc552ebd73cec60fd1||'
  'vice_x64sc|VICE|.|Makefile|7946cfa0d3775e958616d4d107de867a4616ae6c|EMUTYPE=x64sc|-Dfdopen=fdopen'
  'gearcoleco|Gearcoleco|platforms/libretro|Makefile|95f6ee7e7cd71736401813a1afe73fad4d42cf6d||'
  'prboom|PrBoom|.|Makefile|bd6da9131418007839f0aeb5a2feb37f9e220163||'
  'dosbox_pure|DOSBoxPure|.|Makefile|a4a0bab7f8931433588f2fcad9045c85b277373d||'
  'mednafen_ngp|BeetleNGP|.|Makefile|a50d5ac288a81f2104ddf43195a4efdd15c72227||'
  'melonds|MelonDS|.|Makefile|c9550d18923fe86a5ad9faa159399b55c12b47f1||'
  'mednafen_pcfx|BeetlePCFX|.|Makefile|650c30ea2203636a1716675854d11c608ed6eacc||'
  'pcsx_rearmed|PCSXReARMed|.|Makefile.libretro|050981b6eeb715f142854f57c68086f62921f027||'
  'bsnes|Bsnes|.|Makefile|591b7e13b6914beffaa01084e4c0b7a5d9cc0673||-Wno-invalid-specialization'
  'gearsystem|Gearsystem|platforms/libretro|Makefile|8f78e5045abc809ee8ff94034ffe8505a66655a3||'
  'mednafen_pce_fast|BeetlePCEFast|.|Makefile|0bc6c86928343ca4202c5b6ef33fa4387c47fc12||-Dfdopen=fdopen'
  'mednafen_saturn|BeetleSaturn|.|Makefile|6f0cb9d1b9689601cd7dbf08e992d232304f50f7||'
  'mednafen_vb|BeetleVB|.|Makefile|38e7a0ec9ac7079ca1c1e3dd9aaf5b56f527efca||'
  'mednafen_wswan|BeetleWSwan|.|Makefile|da6d0d9acb8d4e9bd6725ab44225a275325d8352||'
  # Mupen64Plus-Next: the ParaLLEl RDP (Vulkan) and RSP (JIT) plugins are
  # compiled out — tvOS has neither a Vulkan context nor JIT, and dropping them
  # removes the GNU lightning LGPL dependency from the closure. Angrylion
  # (HAVE_THR_AL, upstream default for tvOS) stays so the core can render on
  # the CPU until the host grows an OpenGL ES context (docs/n64-support-plan.md),
  # and LLE=1 keeps the CXD4 RSP (CC0) it needs: with no LLE RSP compiled in,
  # the core silently swaps Angrylion for GLideN64 and then fails to load.
  # -Dfdopen=fdopen: the bundled zlib copy, as with Atari800 and VICE.
  # -D__cmath__: the bundled libpng sees Apple's TARGET_OS_MAC (set on every
  # Apple platform) and reaches for the classic Mac OS <fp.h>; its guard skips
  # that when a C++ <cmath> guard is defined, and Apple's headers never use
  # this spelling. (`-include math.h` is not an option: the same flags reach
  # the assembler for the core's .S files.)
  'mupen64plus_next|Mupen64PlusNext|.|Makefile|6752836de8b224febfd5708444755b77712ac939|HAVE_PARALLEL_RDP=0 HAVE_PARALLEL_RSP=0 LLE=1|-Dfdopen=fdopen -D__cmath__=1'
)

mkdir -p "$core_output_dir/appletvsimulator" "$log_dir"

clean_vendor_objects() {
  # Target-triple changes do not reliably invalidate upstream objects; scrub
  # everything the previous slice produced (same rationale as the FCEUmm
  # script). Restore-then-clean keeps checked-in artifacts (PicoDrive ships
  # prebuilt gp2x objects) while removing every untracked build product.
  git -C "Vendor/$1" checkout -- .
  git -C "Vendor/$1" clean -fdxq
}

apply_core_patches() {
  local id="$1" vendor="$2"
  case "$id" in
    mednafen_pce_fast)
      # Beetle PCE Fast keeps a 1 MiB M3U list on the stack. Clang inlines
      # that path into retro_load_game(), overflowing the 1 MiB tvOS main
      # stack before any HuCard content is loaded. Reapply the tracked patch
      # after every clean so the pinned submodule itself remains pristine.
      git -C "Vendor/$vendor" apply --check "$patch_dir/beetle-pce-fast-avoid-tvos-stack-overflow.patch"
      git -C "Vendor/$vendor" apply "$patch_dir/beetle-pce-fast-avoid-tvos-stack-overflow.patch"
      ;;
  esac
}

build_slice() {
  local id="$1" vendor="$2" makedir="$3" makefile="$4" extra="$5" cc_extra="$6"
  local sdk="$7" target="$8" output="$9" expected_platform="${10}"
  local log="$log_dir/$id-$(basename "$(dirname "$output")").log"

  clean_vendor_objects "$vendor" || return 1
  apply_core_patches "$id" "$vendor" || return 1
  local make_args=(-C "Vendor/$vendor/$makedir" -f "$makefile" platform=tvos-arm64 -j "$jobs"
    IOSSDK="$sdk"
    CC="cc -target $target -isysroot $sdk -g $cc_extra"
    CXX="c++ -target $target -isysroot $sdk -g $cc_extra")
  # Extra make arguments are whitespace-separated VAR=value pairs.
  if [[ -n "$extra" ]]; then
    local extra_args
    read -ra extra_args <<<"$extra"
    make_args+=("${extra_args[@]}")
  fi
  local lto_object=''
  case "$id" in
    puae)
      # These makefiles add `-s` to optimized links. A command-line empty
      # LDFLAGS preserves PUAE's O3 compile flags while suppressing that strip.
      make_args+=(LDFLAGS=)
      ;;
    vice_x64sc)
      # VICE places both its dynamic-library flags and `-s` in LDFLAGS.
      # Restate the optimized tvOS link without the destructive strip flag.
      make_args+=("LDFLAGS=-dynamiclib -mappletvos-version-min=11.0 -lm -fPIC")
      ;;
    dosbox_pure)
      # RELEASEDBG is still O2; `true` replaces the post-link strip command.
      make_args+=(BUILD=RELEASEDBG STRIP=true)
      ;;
    mednafen_saturn)
      if [[ "$expected_platform" == '3' ]]; then
        mkdir -p "$core_output_dir/lto"
        lto_object="$core_output_dir/lto/mednafen_saturn.o"
        make_args+=("LDFLAGS=-flto -O2 -fPIC -dynamiclib -Wl,-object_path_lto,$lto_object")
      fi
      ;;
  esac
  if ! make "${make_args[@]}" >"$log" 2>&1; then
    echo "FAIL $id build ($log)"
    return 1
  fi

  local built
  built="$(find "Vendor/$vendor" -name "${id}_libretro*.dylib" -type f | head -1)"
  if [[ -z "$built" ]]; then
    echo "FAIL $id no-dylib ($log)"
    return 1
  fi
  mkdir -p "$(dirname "$output")"
  cp "$built" "$output"
  local framework
  framework="$(core_framework_for_dylib "$(basename "$output")")"
  if [[ "$expected_platform" == '3' ]]; then
    finalize_core_framework_binary "$output" "$framework" YES || return 1
  else
    finalize_core_framework_binary "$output" "$framework" || return 1
  fi
  if [[ -n "$lto_object" && -f "$lto_object" ]]; then
    rm "$lto_object"
  fi
  # grep must drain its pipe: with pipefail, an early -q exit sends nm/otool
  # SIGPIPE on large cores and fails the check spuriously.
  if ! nm -gU "$output" | grep '_retro_init$' >/dev/null; then
    echo "FAIL $id missing-retro_init ($log)"
    return 1
  fi
  if ! otool -l "$output" | grep -A4 'LC_BUILD_VERSION' | grep "platform $expected_platform" >/dev/null; then
    echo "FAIL $id wrong-platform ($log)"
    return 1
  fi
  return 0
}

build_core() {
  local id="$1" vendor="$2" makedir="$3" makefile="$4" commit="$5" extra="$6" cc_extra="$7"
  if [[ "$(git -C "Vendor/$vendor" rev-parse HEAD)" != "$commit" ]]; then
    echo "FAIL $id commit-pin"
    return 1
  fi
  build_slice "$id" "$vendor" "$makedir" "$makefile" "$extra" "$cc_extra" \
    "$tvos_sdk" arm64-apple-tvos18.0 \
    "$core_output_dir/${id}_libretro_tvos.dylib" 3 || return 1
  build_slice "$id" "$vendor" "$makedir" "$makefile" "$extra" "$cc_extra" \
    "$tvos_simulator_sdk" arm64-apple-tvos18.0-simulator \
    "$core_output_dir/appletvsimulator/${id}_libretro_tvos.dylib" 8 || return 1
  clean_vendor_objects "$vendor" || return 1
  shasum -a 256 "$core_output_dir/${id}_libretro_tvos.dylib" \
    "$core_output_dir/appletvsimulator/${id}_libretro_tvos.dylib"
  echo "PASS $id"
  return 0
}

selected=("$@")
failures=0
for row in "${core_table[@]}"; do
  IFS='|' read -r id vendor makedir makefile commit extra cc_extra <<<"$row"
  if [[ ${#selected[@]} -gt 0 ]]; then
    keep=false
    for want in "${selected[@]}"; do [[ "$want" == "$id" ]] && keep=true; done
    $keep || continue
  fi
  build_core "$id" "$vendor" "$makedir" "$makefile" "$commit" "$extra" "$cc_extra" || failures=$((failures + 1))
done

exit "$failures"
