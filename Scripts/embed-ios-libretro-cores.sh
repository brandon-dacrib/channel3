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

core_path="$core_directory/gambatte_libretro_ios.dylib"
framework_path="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/GambatteCore.framework"
destination="$framework_path/GambatteCore"

mkdir -p "$framework_path"
cp "$core_path" "$destination"
install_name_tool -id '@rpath/GambatteCore.framework/GambatteCore' "$destination"

plutil -create xml1 "$framework_path/Info.plist"
plutil -insert CFBundleDevelopmentRegion -string en "$framework_path/Info.plist"
plutil -insert CFBundleExecutable -string GambatteCore "$framework_path/Info.plist"
plutil -insert CFBundleIdentifier -string games.romm.romm5.core.gambatte "$framework_path/Info.plist"
plutil -insert CFBundleInfoDictionaryVersion -string 6.0 "$framework_path/Info.plist"
plutil -insert CFBundleName -string GambatteCore "$framework_path/Info.plist"
plutil -insert CFBundlePackageType -string FMWK "$framework_path/Info.plist"
plutil -insert CFBundleShortVersionString -string 1.0 "$framework_path/Info.plist"
plutil -insert CFBundleVersion -string 1 "$framework_path/Info.plist"
plutil -insert MinimumOSVersion -string 18.0 "$framework_path/Info.plist"

if [[ "${CODE_SIGNING_ALLOWED:-NO}" == 'YES' && -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]]; then
  codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$framework_path"
fi
