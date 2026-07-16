#!/usr/bin/env bash
set -euo pipefail

case "${PLATFORM_NAME:?}" in
  appletvos) core_directory="$PROJECT_DIR/.build/cores" ;;
  appletvsimulator) core_directory="$PROJECT_DIR/.build/cores/appletvsimulator" ;;
  *) echo "Unsupported platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac

if [[ ! -f "$core_directory/sameboy_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-sameboy-core.sh"
fi
if [[ ! -f "$core_directory/snes9x_libretro_tvos.dylib" ]]; then
  bash "$PROJECT_DIR/Scripts/build-snes9x-core.sh"
fi

for core_name in sameboy_libretro_tvos.dylib snes9x_libretro_tvos.dylib; do
  core_path="$core_directory/$core_name"
  test -f "$core_path"
  destination="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/$core_name"
  mkdir -p "$(dirname "$destination")"
  cp "$core_path" "$destination"
  if [[ "${CODE_SIGNING_ALLOWED:-NO}" == 'YES' && -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$destination"
  fi
done
