#!/usr/bin/env bash
# Build the maintained portable BlastEm core for tvOS device and simulator.
set -euo pipefail

readonly blastem_commit='bcd8eed619e7eb3443ad52255753c9a0b0d4dba2'
readonly core_output_dir="${CORE_OUTPUT_DIR:-$PWD/.build/cores}"
readonly log_dir="${CORE_LOG_DIR:-$PWD/.build/corelogs}"
source "$PWD/Scripts/libretro-core-symbols.sh"
jobs="$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
readonly jobs

test "$(git -C Vendor/BlastEm rev-parse HEAD)" = "$blastem_commit"
mkdir -p "$core_output_dir/appletvsimulator" "$log_dir"

clean_vendor_objects() {
  git -C Vendor/BlastEm checkout -- .
  git -C Vendor/BlastEm clean -fdxq
}

build_slice() {
  local sdk_name="$1" target="$2" destination="$3" expected_platform="$4" slice_name="$5"
  local generate_dsym="${6:-NO}"
  local sdk log cflags
  sdk="$(xcrun --sdk "$sdk_name" --show-sdk-path)"
  log="$log_dir/blastem-$slice_name.log"
  cflags="-target $target -isysroot $sdk -mappletvos-version-min=18.0 -std=gnu99 -O2 -g -include stdlib.h -DHAVE_UNISTD_H -DNEW_CORE -Drender_thread=void* -Wreturn-type -Werror=return-type -Werror=implicit-function-declaration -Wno-unused-value -Wpointer-arith -Werror=pointer-arith -Wno-logical-op-parentheses"

  clean_vendor_objects
  make -C Vendor/BlastEm m68k.c z80.c upd78k2.c \
    CPU=arm64 NEW_CORE=1 OS=Darwin LIBRETRO=1 >>"$log" 2>&1
  sed -e 's/"/\\"/g' \
    -e 's/^\(.*\)$/"\1\\n"/' \
    -e '1s/^\(.*\)$/const char rom_db_data[] = \1/' \
    -e '$s/^\(.*\)$/\1;/' \
    Vendor/BlastEm/rom.db > Vendor/BlastEm/rom.db.c
  mkdir -p Vendor/BlastEm/obj/release/lib/zlib
  clang -target "$target" -isysroot "$sdk" -mappletvos-version-min=18.0 \
    -O2 -g -fPIC -c Scripts/BlastEmTVOSShims.c \
    -o Vendor/BlastEm/obj/release/lib/terminal.o >>"$log" 2>&1
  make -C Vendor/BlastEm libblastem.dylib -j "$jobs" \
    OS=Darwin CPU=arm64 LIBRETRO=1 NEW_CORE=1 NOLTO=1 CC=clang \
    CFLAGS="$cflags" \
    LDFLAGS="-target $target -isysroot $sdk -mappletvos-version-min=18.0 -lm" \
    >>"$log" 2>&1

  cp Vendor/BlastEm/libblastem.dylib "$destination"
  finalize_core_framework_binary "$destination" BlastEmCore "$generate_dsym"
  nm -gU "$destination" | grep '_retro_init$' >/dev/null
  otool -l "$destination" | grep -A4 'LC_BUILD_VERSION' | grep "platform $expected_platform" >/dev/null
  shasum -a 256 "$destination"
}

build_slice appletvos arm64-apple-tvos18.0 \
  "$core_output_dir/blastem_libretro_tvos.dylib" 3 appletvos YES
build_slice appletvsimulator arm64-apple-tvos18.0-simulator \
  "$core_output_dir/appletvsimulator/blastem_libretro_tvos.dylib" 8 appletvsimulator
clean_vendor_objects
echo 'PASS blastem'
