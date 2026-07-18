#!/usr/bin/env bash
# Fast regression coverage for optimized dSYM generation and the core manifest.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_root/Scripts/libretro-core-symbols.sh"

[[ ${#bundled_core_entries[@]} -eq 24 ]]
[[ "$(printf '%s\n' "${bundled_core_entries[@]}" | cut -d'|' -f1 | sort -u | wc -l | tr -d ' ')" == '24' ]]
[[ "$(printf '%s\n' "${bundled_core_entries[@]}" | cut -d'|' -f2 | sort -u | wc -l | tr -d ' ')" == '24' ]]

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

clang -O2 -fPIC -c "$project_root/Tests/CoreDSYMFixture.c" \
  -o "$test_dir/without-debug.o"
clang -O2 -g -fPIC -c "$project_root/Tests/CoreDSYMFixture.c" \
  -o "$test_dir/with-debug.o"
clang -dynamiclib "$test_dir/without-debug.o" -o "$test_dir/without-debug.dylib"
clang -dynamiclib "$test_dir/with-debug.o" -o "$test_dir/fixture.dylib"

text_hash() {
  xcrun llvm-objdump --macho --section=__text --full-contents "$1" |
    tail -n +3 |
    awk '{$1=""; print}' |
    shasum -a 256 |
    awk '{print $1}'
}

[[ "$(text_hash "$test_dir/without-debug.dylib")" == \
  "$(text_hash "$test_dir/fixture.dylib")" ]]

CORE_DSYM_ROOT="$test_dir/dSYMs" \
  finalize_core_framework_binary "$test_dir/fixture.dylib" FixtureCore YES
core_dsym_matches "$test_dir/fixture.dylib" \
  "$test_dir/dSYMs/FixtureCore.framework.dSYM"
[[ -f "$test_dir/dSYMs/FixtureCore.framework.dSYM/Contents/Resources/DWARF/FixtureCore" ]]

echo 'PASS: optimized code is unchanged and the generated dSYM matches its final binary'
