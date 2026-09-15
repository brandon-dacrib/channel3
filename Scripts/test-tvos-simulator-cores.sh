#!/usr/bin/env bash
# Runs the bundled-core smoke suite and the server-ROM gameplay suite on the
# tvOS simulator.
#
# This is the fast counterpart to Scripts/test-tvos-device-cores.sh. None of
# that script's install workarounds apply here — the simulator shares the Mac
# filesystem, so the duplicate-bundle-id and rpath faults it works around do
# not occur — but the credential plumbing is the same, and is the reason this
# cannot be a plain `xcodebuild test`: ServerRomGameplayTests reads
# ROMM_ORIGIN/ROMM_USERNAME/ROMM_PASSWORD from the test runner's environment,
# and xcodebuild does not forward the shell environment to it. (TEST_RUNNER_*
# does not reach an app-hosted test bundle either; it was tried.) So build,
# patch the generated .xctestrun with the credentials, then run.
#
# What the simulator can and cannot tell you:
#
#   CAN  — whether a core loads real content and draws a picture. Emulation
#          logic is deterministic and identical here, so a core that renders a
#          black screen on hardware renders one here too. This is the right
#          first instrument for "why is this platform blank?".
#   CANNOT — qualify a core for hardware. The faults that motivated the device
#          suite (the Beetle PCE Fast main-thread stack overflow, the reported
#          GB/GBA launch crash) are device-only by nature. A green run here is
#          not a substitute for Scripts/test-tvos-device-cores.sh.
#
# Credentials are read from the environment and written only into the build
# directory's .xctestrun, never into the repository.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly derived_data="${TVOS_CORE_TEST_DERIVED_DATA:-${TMPDIR:-/tmp}/channel3-tvos-sim-core-tests}"
readonly simulator_name="${TVOS_SIMULATOR_NAME:-Apple TV 4K (3rd generation)}"
# Debug by default: the cores are prebuilt dylibs, so the configuration changes
# only the Swift app code around them, and Debug builds far faster.
readonly configuration="${TVOS_CORE_TEST_CONFIGURATION:-Debug}"
readonly test_selection="${TVOS_CORE_TEST_SELECTION:--only-testing:Channel3Tests/BundledCoreSmokeTests -only-testing:Channel3Tests/ServerRomGameplayTests}"

cd "$project_root"

readonly common_args=(
  -project Channel3.xcodeproj
  -scheme Channel3
  -configuration "$configuration"
  -destination "platform=tvOS Simulator,name=$simulator_name,OS=latest"
  -derivedDataPath "$derived_data"
)

echo "==> build-for-testing ($configuration, $simulator_name)"
xcodebuild build-for-testing \
  "${common_args[@]}" \
  ENABLE_TESTABILITY=YES \
  $test_selection

# Forward RomM credentials into the test runner. Without them
# ServerRomGameplayTests skips itself, so an unconfigured run is still useful
# for the content-free smoke suite.
readonly xctestrun="$(find "$derived_data/Build/Products" -maxdepth 1 -name '*.xctestrun' 2>/dev/null | head -1)"
[ -n "${xctestrun:-}" ] || { echo "error: no .xctestrun produced by build-for-testing" >&2; exit 1; }

for var in ROMM_ORIGIN ROMM_TOKEN ROMM_USERNAME ROMM_PASSWORD; do
  value="${!var:-}"
  [ -n "$value" ] || continue
  /usr/libexec/PlistBuddy -c "Delete :Channel3Tests:EnvironmentVariables:$var" "$xctestrun" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :Channel3Tests:EnvironmentVariables:$var string $value" "$xctestrun"
  echo "==> forwarded $var to the test runner"
done

# Run from the patched .xctestrun rather than the scheme. Passing
# -project/-scheme here instead makes xcodebuild regenerate the .xctestrun from
# the scheme, silently discarding the credentials just written into it — the
# test then skips itself and the run looks like a pass.
echo "==> test-without-building"
xcodebuild test-without-building \
  -xctestrun "$xctestrun" \
  -destination "platform=tvOS Simulator,name=$simulator_name,OS=latest" \
  $test_selection
