#!/usr/bin/env bash
set -euo pipefail

readonly sameboy_commit='213a12ce93d66b105a113debd9396306066a7cfc'
readonly rgbds_commit='d1829ed92327a9f9210ffd45d865331f24dfa4e6'
readonly bison_path='/opt/homebrew/opt/bison/bin/bison'
readonly rgbds_build_dir="${RGBDS_BUILD_DIR:-$PWD/.build/rgbds}"
readonly rgbds_source_dir="${RGBDS_SOURCE_DIR:-$PWD/.build/rgbds-source}"
readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
readonly tvos_sdk="$(xcrun --sdk appletvos --show-sdk-path)"
readonly tvos_simulator_sdk="$(xcrun --sdk appletvsimulator --show-sdk-path)"

cleanup() {
  make -C Vendor/SameBoy/libretro clean platform=tvos-arm64 \
    BOOTROMS_DIR="$PWD/Vendor/SameBoy/build/bin/BootROMs" >/dev/null
}
trap cleanup EXIT

test "$(git -C Vendor/SameBoy rev-parse HEAD)" = "$sameboy_commit"
test "$(git -C Vendor/rgbds rev-parse HEAD)" = "$rgbds_commit"
test -x "$bison_path"
test "$($bison_path --version | sed -n '1s/.* //p')" = '3.8.2'

# RGBDS' upstream CMake setup writes generated parsers and binaries beside its
# source. Build a disposable copy so a core build never dirties the pinned
# submodule checkout.
if [[ ! -d "$rgbds_source_dir" ]]; then
  mkdir -p "$(dirname "$rgbds_source_dir")"
  cp -R Vendor/rgbds "$rgbds_source_dir"
fi

cmake -S "$rgbds_source_dir" -B "$rgbds_build_dir" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DBISON_EXECUTABLE="$bison_path"
cmake --build "$rgbds_build_dir"

make -C Vendor/SameBoy bootroms RGBDS="$rgbds_source_dir/"
make -C Vendor/SameBoy/libretro clean platform=tvos-arm64 \
  BOOTROMS_DIR="$PWD/Vendor/SameBoy/build/bin/BootROMs"
make -C Vendor/SameBoy/libretro platform=tvos-arm64 \
  CC="cc -arch arm64 -isysroot $tvos_sdk -mtvos-version-min=18.0" \
  BOOTROMS_DIR="$PWD/Vendor/SameBoy/build/bin/BootROMs"

mkdir -p "$core_output_dir"
cp Vendor/SameBoy/sameboy_libretro_tvos.dylib "$core_output_dir/sameboy_libretro_tvos.dylib"
install_name_tool -id '@rpath/sameboy_libretro_tvos.dylib' "$core_output_dir/sameboy_libretro_tvos.dylib"

file "$core_output_dir/sameboy_libretro_tvos.dylib" | rg -q 'arm64'
otool -l "$core_output_dir/sameboy_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'minos 18.0'
nm -gU "$core_output_dir/sameboy_libretro_tvos.dylib" | rg -q '_retro_init$'
shasum -a 256 "$core_output_dir/sameboy_libretro_tvos.dylib"

make -C Vendor/SameBoy/libretro clean platform=tvos-arm64 \
  BOOTROMS_DIR="$PWD/Vendor/SameBoy/build/bin/BootROMs"
make -C Vendor/SameBoy/libretro platform=tvos-arm64 \
  CC="cc -target arm64-apple-tvos18.0-simulator -isysroot $tvos_simulator_sdk" \
  BOOTROMS_DIR="$PWD/Vendor/SameBoy/build/bin/BootROMs"

mkdir -p "$core_output_dir/appletvsimulator"
cp Vendor/SameBoy/sameboy_libretro_tvos.dylib "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib"
install_name_tool -id '@rpath/sameboy_libretro_tvos.dylib' "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib"

file "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib" | rg -q 'arm64'
otool -l "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 8'
nm -gU "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib" | rg -q '_retro_init$'
shasum -a 256 "$core_output_dir/appletvsimulator/sameboy_libretro_tvos.dylib"
