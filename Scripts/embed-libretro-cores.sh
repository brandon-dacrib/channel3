#!/usr/bin/env bash
set -euo pipefail

source "$PROJECT_DIR/Scripts/libretro-core-symbols.sh"

case "${PLATFORM_NAME:?}" in
  appletvos) core_directory="$PROJECT_DIR/.build/cores" ;;
  appletvsimulator) core_directory="$PROJECT_DIR/.build/cores/appletvsimulator" ;;
  *) echo "Unsupported platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac

if ! core_dsym_matches "$PROJECT_DIR/.build/cores/gambatte_libretro_tvos.dylib" \
  "$PROJECT_DIR/.build/cores/dSYMs/GambatteCore.framework.dSYM"; then
  bash "$PROJECT_DIR/Scripts/build-gambatte-core.sh"
fi
if ! core_dsym_matches "$PROJECT_DIR/.build/cores/fceumm_libretro_tvos.dylib" \
  "$PROJECT_DIR/.build/cores/dSYMs/FCEummCore.framework.dSYM"; then
  bash "$PROJECT_DIR/Scripts/build-fceumm-core.sh"
fi
missing_generic=()
for entry in "${bundled_core_entries[@]}"; do
  IFS='|' read -r dylib framework suffix <<<"$entry"
  id="${dylib%_libretro_tvos.dylib}"
  case "$id" in gambatte|fceumm|blastem) continue ;; esac
  if ! core_dsym_matches "$PROJECT_DIR/.build/cores/$dylib" \
    "$PROJECT_DIR/.build/cores/dSYMs/$framework.framework.dSYM"; then
    missing_generic+=("$id")
  fi
done
if [[ ${#missing_generic[@]} -gt 0 ]]; then
  bash "$PROJECT_DIR/Scripts/build-libretro-cores.sh" "${missing_generic[@]}"
fi
if ! core_dsym_matches "$PROJECT_DIR/.build/cores/blastem_libretro_tvos.dylib" \
  "$PROJECT_DIR/.build/cores/dSYMs/BlastEmCore.framework.dSYM"; then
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
  core_has_final_install_name "$destination" "$framework_name"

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

  if [[ "$PLATFORM_NAME" == 'appletvos' ]]; then
    local dsym_source="$PROJECT_DIR/.build/cores/dSYMs/$framework_name.framework.dSYM"
    core_dsym_matches "$destination" "$dsym_source"
    mkdir -p "$DWARF_DSYM_FOLDER_PATH"
    if [[ -d "$DWARF_DSYM_FOLDER_PATH/$framework_name.framework.dSYM" ]]; then
      rm -rf "$DWARF_DSYM_FOLDER_PATH/$framework_name.framework.dSYM"
    fi
    cp -R -X "$dsym_source" "$DWARF_DSYM_FOLDER_PATH/"
    core_dsym_matches "$destination" \
      "$DWARF_DSYM_FOLDER_PATH/$framework_name.framework.dSYM"
  fi
}

for entry in "${bundled_core_entries[@]}"; do
  IFS='|' read -r dylib framework suffix <<<"$entry"
  embed_core_framework "$dylib" "$framework" "games.channel3.atv.core.$suffix"
done

# Xcode may have already created the app wrapper before this embedding phase.
# Clear the wrapper as well so the final signing pass sees a metadata-free app.
xattr -cr "$TARGET_BUILD_DIR/$WRAPPER_NAME"

bash "$PROJECT_DIR/Scripts/embed-license-notices.sh"
