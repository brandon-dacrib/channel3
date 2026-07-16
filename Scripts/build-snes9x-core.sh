#!/usr/bin/env bash
set -euo pipefail

readonly snes9x_commit='b5cc7651f9fc02189cb51b5a43848877db5aec42'
readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
readonly tvos_sdk="$(xcrun --sdk appletvos --show-sdk-path)"
readonly tvos_simulator_sdk="$(xcrun --sdk appletvsimulator --show-sdk-path)"

cleanup() {
  make -C Vendor/Snes9x/libretro clean platform=tvos-arm64 >/dev/null
}
trap cleanup EXIT

test "$(git -C Vendor/Snes9x rev-parse HEAD)" = "$snes9x_commit"

make -C Vendor/Snes9x/libretro clean platform=tvos-arm64
make -C Vendor/Snes9x/libretro platform=tvos-arm64 \
  CC="cc -arch arm64 -isysroot $tvos_sdk -mtvos-version-min=18.0" \
  CXX="c++ -arch arm64 -isysroot $tvos_sdk -mtvos-version-min=18.0"
mkdir -p "$core_output_dir"
cp Vendor/Snes9x/libretro/snes9x_libretro_tvos.dylib "$core_output_dir/snes9x_libretro_tvos.dylib"
install_name_tool -id '@rpath/snes9x_libretro_tvos.dylib' "$core_output_dir/snes9x_libretro_tvos.dylib"
otool -l "$core_output_dir/snes9x_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'minos 18.0'
nm -gU "$core_output_dir/snes9x_libretro_tvos.dylib" | rg -q '_retro_init$'

make -C Vendor/Snes9x/libretro clean platform=tvos-arm64
make -C Vendor/Snes9x/libretro platform=tvos-arm64 \
  CC="cc -target arm64-apple-tvos18.0-simulator -isysroot $tvos_simulator_sdk" \
  CXX="c++ -target arm64-apple-tvos18.0-simulator -isysroot $tvos_simulator_sdk"
mkdir -p "$core_output_dir/appletvsimulator"
cp Vendor/Snes9x/libretro/snes9x_libretro_tvos.dylib "$core_output_dir/appletvsimulator/snes9x_libretro_tvos.dylib"
install_name_tool -id '@rpath/snes9x_libretro_tvos.dylib' "$core_output_dir/appletvsimulator/snes9x_libretro_tvos.dylib"
otool -l "$core_output_dir/appletvsimulator/snes9x_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 8'
nm -gU "$core_output_dir/appletvsimulator/snes9x_libretro_tvos.dylib" | rg -q '_retro_init$'

shasum -a 256 "$core_output_dir/snes9x_libretro_tvos.dylib" "$core_output_dir/appletvsimulator/snes9x_libretro_tvos.dylib"
