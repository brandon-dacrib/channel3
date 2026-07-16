#!/usr/bin/env bash
set -euo pipefail

readonly core_source="Packages/Romm5Shared/Sources/TestCoreC/TestCore.c"
readonly core_header="Packages/Romm5Shared/Sources/TestCoreC/include/TestCore.h"

test -f "$core_source"
test -f "$core_header"

# The prototype's only executable core is compiled from reviewed source. Keep this
# guard tight: no downloaded core, dynamic loader, or JIT must enter this slice.
if rg -n 'dlopen|dlsym|MAP_JIT|mmap\(|URLSession|https?://' Packages/Romm5Shared/Sources/TestCoreC; then
  echo 'Test core must stay source-built, static, and network-free.' >&2
  exit 1
fi

rg -q 'void test_core_reset\(void\)' "$core_source"
rg -q 'void test_core_step\(TestCoreInput input\)' "$core_source"
rg -q 'const uint32_t \*test_core_framebuffer\(void\)' "$core_source"
rg -q 'uint64_t test_core_checksum\(void\)' "$core_source"

echo 'Verified one deterministic, source-built test core.'
