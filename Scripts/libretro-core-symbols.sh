#!/usr/bin/env bash
# Shared manifest and dSYM helpers for the externally built libretro frameworks.

readonly bundled_core_entries=(
  'gambatte_libretro_tvos.dylib|GambatteCore|gambatte'
  'bsnes_libretro_tvos.dylib|BsnesCore|bsnes'
  'fceumm_libretro_tvos.dylib|FCEummCore|fceumm'
  'mgba_libretro_tvos.dylib|MGbaCore|mgba'
  'puae_libretro_tvos.dylib|PUAECore|puae'
  'stella2014_libretro_tvos.dylib|Stella2014Core|stella2014'
  'atari800_libretro_tvos.dylib|Atari800Core|atari800'
  'prosystem_libretro_tvos.dylib|ProSystemCore|prosystem'
  'virtualjaguar_libretro_tvos.dylib|VirtualJaguarCore|virtualjaguar'
  'handy_libretro_tvos.dylib|HandyCore|handy'
  'vice_x64sc_libretro_tvos.dylib|ViceX64scCore|vicex64sc'
  'gearcoleco_libretro_tvos.dylib|GearColecoCore|gearcoleco'
  'prboom_libretro_tvos.dylib|PrBoomCore|prboom'
  'dosbox_pure_libretro_tvos.dylib|DOSBoxPureCore|dosboxpure'
  'mednafen_ngp_libretro_tvos.dylib|MednafenNGPCore|mednafenngp'
  'melonds_libretro_tvos.dylib|MelonDSCore|melonds'
  'mednafen_pcfx_libretro_tvos.dylib|MednafenPCFXCore|mednafenpcfx'
  'pcsx_rearmed_libretro_tvos.dylib|PCSXReARMedCore|pcsxrearmed'
  'blastem_libretro_tvos.dylib|BlastEmCore|blastem'
  'gearsystem_libretro_tvos.dylib|GearsystemCore|gearsystem'
  'mednafen_pce_fast_libretro_tvos.dylib|MednafenPCEFastCore|mednafenpcefast'
  'mednafen_saturn_libretro_tvos.dylib|MednafenSaturnCore|mednafensaturn'
  'mednafen_vb_libretro_tvos.dylib|MednafenVBCore|mednafenvb'
  'mednafen_wswan_libretro_tvos.dylib|MednafenWSwanCore|mednafenwswan'
  'mupen64plus_next_libretro_tvos.dylib|Mupen64PlusNextCore|mupen64plusnext'
)

core_framework_for_dylib() {
  local wanted="$1" entry dylib framework suffix
  for entry in "${bundled_core_entries[@]}"; do
    IFS='|' read -r dylib framework suffix <<<"$entry"
    if [[ "$dylib" == "$wanted" ]]; then
      printf '%s\n' "$framework"
      return 0
    fi
  done
  echo "No framework mapping for $wanted" >&2
  return 1
}

core_uuid_set() {
  xcrun dwarfdump --uuid "$1" 2>/dev/null |
    sed -E 's/^UUID: ([^ ]+) \(([^)]+)\).*/\1 \2/' |
    sort
}

core_dsym_matches() {
  local binary="$1" dsym="$2"
  [[ -f "$binary" && -d "$dsym" ]] || return 1
  [[ -n "$(core_uuid_set "$binary")" ]] || return 1
  [[ "$(core_uuid_set "$binary")" == "$(core_uuid_set "$dsym")" ]] || return 1
  xcrun dwarfdump --verify "$dsym" >/dev/null 2>&1 || return 1
  xcrun dwarfdump --debug-info "$dsym" 2>/dev/null |
    grep 'DW_TAG_compile_unit' >/dev/null
}

core_has_final_install_name() {
  local binary="$1" framework="$2"
  [[ "$(otool -D "$binary" 2>/dev/null | tail -1)" == \
    "@rpath/$framework.framework/$framework" ]]
}

finalize_core_framework_binary() {
  local binary="$1" framework="$2" generate_dsym="${3:-NO}"
  local dsym_root="${CORE_DSYM_ROOT:-$(dirname "$binary")/dSYMs}"
  local dsym="$dsym_root/$framework.framework.dSYM"

  install_name_tool -id "@rpath/$framework.framework/$framework" "$binary"
  core_has_final_install_name "$binary" "$framework"

  [[ "$generate_dsym" == 'YES' ]] || return 0

  mkdir -p "$dsym_root"
  if [[ -d "$dsym" ]]; then
    rm -rf "$dsym"
  fi

  # dsymutil names the DWARF payload after its input. Use the final framework
  # executable name while the upstream object files referenced by the debug
  # map still exist. Copying does not alter the Mach-O UUID.
  local symbol_input_dir
  symbol_input_dir="$(mktemp -d)"
  cp -X "$binary" "$symbol_input_dir/$framework"
  local dsymutil_output
  local dsymutil_args=("$symbol_input_dir/$framework" -o "$dsym")
  # Xcode 16.4 incorrectly merges DOSBox's Serialize<anonymous struct> debug
  # types across translation units, producing invalid .debug_names entries.
  # Preserve distinct types in this dSYM; this does not change executable code.
  if [[ "$framework" == 'DOSBoxPureCore' ]]; then
    dsymutil_args+=(--no-odr)
  fi
  if ! dsymutil_output="$(xcrun dsymutil "${dsymutil_args[@]}" 2>&1)"; then
    echo "$dsymutil_output" >&2
    rm -rf "$symbol_input_dir"
    return 1
  fi
  rm -rf "$symbol_input_dir"
  if [[ -n "$dsymutil_output" ]]; then
    echo "$dsymutil_output" >&2
    echo "dsymutil emitted diagnostics for $framework" >&2
    return 1
  fi

  if ! core_dsym_matches "$binary" "$dsym"; then
    echo "Generated dSYM does not match $framework" >&2
    xcrun dwarfdump --uuid "$binary" "$dsym" >&2
    xcrun dwarfdump --verify "$dsym" 2>&1 | tail -60 >&2
    return 1
  fi
}

# `git submodule status --recursive` aborts on a gitlink that has no
# .gitmodules mapping, and Mupen64Plus-Next's pinned tree carries one
# (mupen64plus-rsp-paraLLEl/lightning/gnulib). This walks the same tree,
# reporting every mapped submodule at every depth and listing unmapped
# gitlinks explicitly instead of failing, so provenance still shows them.
core_submodule_status_recursive() {
  local repo="$1" prefix="${2:-}"
  local line path
  # Each pipeline is guarded: under `set -eo pipefail` a git failure on the
  # unmapped gitlink would otherwise abort the calling script.
  { git -C "$repo" submodule status 2>/dev/null || true; } | while IFS= read -r line; do
    printf '%s%s\n' "$prefix" "$line"
  done
  { git -C "$repo" ls-files -s 2>/dev/null || true; } | awk '$1 == "160000" { print $4 }' | while IFS= read -r path; do
    if git -C "$repo" config --file .gitmodules --get-regexp '^submodule\..*\.path$' 2>/dev/null |
      awk '{ print $2 }' | grep -Fxq "$path"; then
      if [[ -f "$repo/$path/.git" || -d "$repo/$path/.git" ]]; then
        core_submodule_status_recursive "$repo/$path" "$prefix  "
      fi
    else
      printf '%s  (unmapped gitlink, not checked out) %s %s\n' "$prefix" \
        "$(git -C "$repo" ls-files -s -- "$path" 2>/dev/null | awk '{ print $2 }' || true)" "$path"
    fi
  done
}
