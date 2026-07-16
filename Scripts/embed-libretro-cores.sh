#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM_NAME:?}" in
  appletvos) core_directory="$PROJECT_DIR/.build/cores" ;;
  appletvsimulator) core_directory="$PROJECT_DIR/.build/cores/appletvsimulator" ;;
  *) echo "Unsupported platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac

if [[ ! -f "$core_directory/gambatte_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-gambatte-core.sh"
fi
if [[ ! -f "$core_directory/snes9x_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-snes9x-core.sh"
fi
if [[ ! -f "$core_directory/fceumm_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-fceumm-core.sh"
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
  cp "$core_path" "$destination"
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

embed_core_framework gambatte_libretro_tvos.dylib GambatteCore games.romm.romm5.core.gambatte
embed_core_framework snes9x_libretro_tvos.dylib Snes9xCore games.romm.romm5.core.snes9x
embed_core_framework fceumm_libretro_tvos.dylib FCEummCore games.romm.romm5.core.fceumm

# Xcode may have already created the app wrapper before this embedding phase.
# Clear the wrapper as well so the final signing pass sees a metadata-free app.
xattr -cr "$TARGET_BUILD_DIR/$WRAPPER_NAME"
