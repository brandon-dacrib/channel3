#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM_NAME:?}" in
  iphoneos) core_directory="$PROJECT_DIR/.build/cores/iphoneos" ;;
  iphonesimulator) core_directory="$PROJECT_DIR/.build/cores/iphonesimulator" ;;
  *) echo "Unsupported platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac

if [[ ! -f "$core_directory/gambatte_libretro_ios.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-gambatte-core.sh"
fi
if [[ ! -f "$core_directory/fceumm_libretro_ios.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-fceumm-core.sh"
fi

embed_core_framework() {
  local core_name="$1"
  local framework_name="$2"
  local bundle_identifier="$3"
  local core_path="$core_directory/$core_name"
  local framework_path="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/$framework_name.framework"
  local destination="$framework_path/$framework_name"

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

  xattr -cr "$framework_path"

  if [[ "${CODE_SIGNING_ALLOWED:-NO}" == 'YES' && -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$framework_path"
  fi
}

embed_core_framework gambatte_libretro_ios.dylib GambatteCore games.romm.romm5.core.gambatte
embed_core_framework fceumm_libretro_ios.dylib FCEummCore games.romm.romm5.core.fceumm
xattr -cr "$TARGET_BUILD_DIR/$WRAPPER_NAME"
