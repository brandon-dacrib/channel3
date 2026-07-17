#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM_NAME:?}" in
  appletvos) core_directory="$PROJECT_DIR/.build/cores" ;;
  appletvsimulator) core_directory="$PROJECT_DIR/.build/cores/appletvsimulator" ;;
  *) echo "Unsupported platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac

# dylib|framework executable name (must match BundledLibretroCore)|bundle identifier suffix
readonly cores=(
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
)

if [[ ! -f "$core_directory/gambatte_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-gambatte-core.sh"
fi
if [[ ! -f "$core_directory/fceumm_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-fceumm-core.sh"
fi
if [[ ! -f "$core_directory/mednafen_wswan_libretro_tvos.dylib" || \
      ! -f "$core_directory/bsnes_libretro_tvos.dylib" || \
      ! -f "$core_directory/gearsystem_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-libretro-cores.sh"
fi
if [[ ! -f "$core_directory/blastem_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-blastem-core.sh"
fi

embed_core_framework() {
  local core_name="$1"
  local framework_name="$2"
  local bundle_identifier="$3"
  local core_path="$core_directory/$core_name"
  local framework_path="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/$framework_name.framework"
  local destination="$framework_path/$framework_name"

  test -f "$core_path"
  mkdir -p "$framework_path"
  # -X keeps extended attributes (e.g. SIP-protected com.apple.provenance,
  # which xattr -cr cannot remove) out of the app wrapper; codesign rejects
  # them as detritus.
  cp -X "$core_path" "$destination"
  install_name_tool -id "@rpath/$framework_name.framework/$framework_name" "$destination"

  plutil -create xml1 "$framework_path/Info.plist"
  plutil -insert CFBundleDevelopmentRegion -string en "$framework_path/Info.plist"
  plutil -insert CFBundleExecutable -string "$framework_name" "$framework_path/Info.plist"
  plutil -insert CFBundleIdentifier -string "$bundle_identifier" "$framework_path/Info.plist"
  plutil -insert CFBundleInfoDictionaryVersion -string 6.0 "$framework_path/Info.plist"
  plutil -insert CFBundleName -string "$framework_name" "$framework_path/Info.plist"
  plutil -insert CFBundlePackageType -string FMWK "$framework_path/Info.plist"
  plutil -insert CFBundleShortVersionString -string 1.0 "$framework_path/Info.plist"
  plutil -insert CFBundleVersion -string 1 "$framework_path/Info.plist"
  plutil -insert MinimumOSVersion -string 18.0 "$framework_path/Info.plist"

  # Core artifacts can inherit Finder metadata from a local build directory;
  # Apple code signing rejects that metadata inside an app framework.
  xattr -cr "$framework_path"

  if [[ "${CODE_SIGNING_ALLOWED:-NO}" == 'YES' && -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$framework_path"
  fi
}

for entry in "${cores[@]}"; do
  IFS='|' read -r dylib framework suffix <<<"$entry"
  embed_core_framework "$dylib" "$framework" "games.romm.romm5.core.$suffix"
done

# Xcode may have already created the app wrapper before this embedding phase.
# Clear the wrapper as well so the final signing pass sees a metadata-free app.
xattr -cr "$TARGET_BUILD_DIR/$WRAPPER_NAME"

bash "$PROJECT_DIR/Scripts/embed-license-notices.sh"
