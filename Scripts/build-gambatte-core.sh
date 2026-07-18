#!/usr/bin/env bash
set -euo pipefail

readonly gambatte_commit='dfc165599f3f1068c40a0b7ad6fe5f161283d483'
readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
source "$PWD/Scripts/libretro-core-symbols.sh"

cleanup() {
  make -C Vendor/Gambatte clean platform=tvos-arm64 >/dev/null
}
trap cleanup EXIT

test "$(git -C Vendor/Gambatte rev-parse HEAD)" = "$gambatte_commit"

build_core() {
  local platform="$1"
  local sdk="$2"
  local target="$3"
  local source_name="$4"
  local output="$5"
  local framework_name="${6:-}"
  local generate_dsym="${7:-NO}"

  make -C Vendor/Gambatte clean platform="$platform"
  make -C Vendor/Gambatte platform="$platform" IOSSDK="$sdk" \
    CC="cc -target $target -isysroot $sdk -g" \
    CXX="c++ -target $target -isysroot $sdk -g"
  mkdir -p "$(dirname "$output")"
  cp "Vendor/Gambatte/$source_name" "$output"
  if [[ -n "$framework_name" ]]; then
    finalize_core_framework_binary "$output" "$framework_name" "$generate_dsym"
  else
    install_name_tool -id "@rpath/$(basename "$output")" "$output"
  fi
  file "$output" | rg -q 'arm64'
  local symbols_file
  symbols_file="$(mktemp)"
  nm -gU "$output" > "$symbols_file"
  rg -q '_retro_init$' "$symbols_file"
  rm "$symbols_file"
}

readonly tvos_sdk="$(xcrun --sdk appletvos --show-sdk-path)"
readonly tvos_simulator_sdk="$(xcrun --sdk appletvsimulator --show-sdk-path)"
readonly ios_sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
readonly ios_simulator_sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"

build_core tvos-arm64 "$tvos_sdk" arm64-apple-tvos18.0 \
  gambatte_libretro_tvos.dylib "$core_output_dir/gambatte_libretro_tvos.dylib" \
  GambatteCore YES
build_core osx "$tvos_simulator_sdk" arm64-apple-tvos18.0-simulator \
  gambatte_libretro.dylib "$core_output_dir/appletvsimulator/gambatte_libretro_tvos.dylib" \
  GambatteCore
build_core ios-arm64 "$ios_sdk" arm64-apple-ios18.0 \
  gambatte_libretro_ios.dylib "$core_output_dir/iphoneos/gambatte_libretro_ios.dylib"
build_core osx "$ios_simulator_sdk" arm64-apple-ios18.0-simulator \
  gambatte_libretro.dylib "$core_output_dir/iphonesimulator/gambatte_libretro_ios.dylib"

otool -l "$core_output_dir/gambatte_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 3'
otool -l "$core_output_dir/appletvsimulator/gambatte_libretro_tvos.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 8'
otool -l "$core_output_dir/iphoneos/gambatte_libretro_ios.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 2'
otool -l "$core_output_dir/iphonesimulator/gambatte_libretro_ios.dylib" | rg -A4 'LC_BUILD_VERSION' | rg -q 'platform 7'
shasum -a 256 "$core_output_dir/gambatte_libretro_tvos.dylib" \
  "$core_output_dir/appletvsimulator/gambatte_libretro_tvos.dylib" \
  "$core_output_dir/iphoneos/gambatte_libretro_ios.dylib" \
  "$core_output_dir/iphonesimulator/gambatte_libretro_ios.dylib"
