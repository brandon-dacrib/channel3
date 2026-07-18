#!/usr/bin/env bash
set -euo pipefail

readonly fceumm_commit='afe65ef1b4328c0bf2df05fb47a6b31a45bccf47'
readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
source "$PWD/Scripts/libretro-core-symbols.sh"

cleanup() {
  make -C Vendor/FCEUmm -f Makefile.libretro clean platform=tvos-arm64 >/dev/null
}
trap cleanup EXIT

test "$(git -C Vendor/FCEUmm rev-parse HEAD)" = "$fceumm_commit"

build_core() {
  local platform="$1"
  local sdk="$2"
  local target="$3"
  local source_name="$4"
  local output="$5"
  local framework_name="${6:-}"
  local generate_dsym="${7:-NO}"

  # FCEUmm stores all target objects next to its source. Its upstream `clean`
  # target does not reliably invalidate objects when only the Apple target
  # triple changes, which can otherwise link simulator objects into a device
  # binary (and vice versa).
  find Vendor/FCEUmm -type f \( -name '*.o' -o -name 'fceumm_libretro_*.dylib' \) -delete
  make -C Vendor/FCEUmm -f Makefile.libretro platform="$platform" IOSSDK="$sdk" \
    CC="cc -target $target -isysroot $sdk -g" \
    CXX="c++ -target $target -isysroot $sdk -g"
  mkdir -p "$(dirname "$output")"
  cp "Vendor/FCEUmm/$source_name" "$output"
  if [[ -n "$framework_name" ]]; then
    finalize_core_framework_binary "$output" "$framework_name" "$generate_dsym"
  else
    install_name_tool -id "@rpath/$(basename "$output")" "$output"
  fi
  nm -gU "$output" | rg -q '_retro_init$'
}

readonly tvos_sdk="$(xcrun --sdk appletvos --show-sdk-path)"
readonly tvos_simulator_sdk="$(xcrun --sdk appletvsimulator --show-sdk-path)"
readonly ios_sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
readonly ios_simulator_sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"

build_core tvos-arm64 "$tvos_sdk" arm64-apple-tvos18.0 \
  fceumm_libretro_tvos.dylib "$core_output_dir/fceumm_libretro_tvos.dylib" \
  FCEummCore YES
build_core tvos-arm64 "$tvos_simulator_sdk" arm64-apple-tvos18.0-simulator \
  fceumm_libretro_tvos.dylib "$core_output_dir/appletvsimulator/fceumm_libretro_tvos.dylib" \
  FCEummCore
build_core ios-arm64 "$ios_sdk" arm64-apple-ios18.0 \
  fceumm_libretro_ios.dylib "$core_output_dir/iphoneos/fceumm_libretro_ios.dylib"
build_core ios-arm64 "$ios_simulator_sdk" arm64-apple-ios18.0-simulator \
  fceumm_libretro_ios.dylib "$core_output_dir/iphonesimulator/fceumm_libretro_ios.dylib"

for output in \
  "$core_output_dir/fceumm_libretro_tvos.dylib" \
  "$core_output_dir/appletvsimulator/fceumm_libretro_tvos.dylib" \
  "$core_output_dir/iphoneos/fceumm_libretro_ios.dylib" \
  "$core_output_dir/iphonesimulator/fceumm_libretro_ios.dylib"; do
  file "$output" | rg -q 'arm64'
done

otool -l "$core_output_dir/fceumm_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 3'
otool -l "$core_output_dir/appletvsimulator/fceumm_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 8'
otool -l "$core_output_dir/iphoneos/fceumm_libretro_ios.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 2'
otool -l "$core_output_dir/iphonesimulator/fceumm_libretro_ios.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 7'
shasum -a 256 "$core_output_dir/fceumm_libretro_tvos.dylib" \
  "$core_output_dir/appletvsimulator/fceumm_libretro_tvos.dylib" \
  "$core_output_dir/iphoneos/fceumm_libretro_ios.dylib" \
  "$core_output_dir/iphonesimulator/fceumm_libretro_ios.dylib"
