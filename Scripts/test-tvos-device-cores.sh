#!/usr/bin/env bash
# Runs the bundled-core lifecycle and load-entry smoke suite on a paired
# Apple TV. It installs alongside the living-room/TestFlight app rather than
# replacing it: the test host gets its own bundle identifier.
#
# This is a three-step pipeline because a plain `xcodebuild test` cannot
# install on a real device for this project. When the test action builds a
# testable app, Xcode links the EmulatorKit Swift package product (used by
# both the app and the test bundle) as a dynamic framework, and two things
# break that only surface on hardware (the simulator hides both because it
# shares the Mac filesystem):
#
#   1. The framework's CFBundleIdentifier is $(PRODUCT_BUNDLE_IDENTIFIER) —
#      identical to the app's — so installd rejects the duplicate identifier
#      ("DuplicateIdentifier", MIInstallerErrorDomain 57).
#   2. The app's only useful LC_RPATH points at the build machine's
#      .../PackageFrameworks directory instead of @executable_path/Frameworks,
#      so on device dyld cannot find the embedded framework and the test
#      runner crashes at launch ("Library not loaded: @rpath/EmulatorKit...").
#
# There is no build-setting toggle for either, so we build without installing,
# rewrite the framework's id, add the missing rpath, re-sign, then install and
# run. Runs in Release to match the shipping archive; ENABLE_TESTABILITY keeps
# `@testable import Channel3` working.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly device_id="${TVOS_DEVICE_ID:?Set TVOS_DEVICE_ID to the paired Apple TV identifier.}"
readonly bundle_identifier="${TVOS_CORE_TEST_BUNDLE_IDENTIFIER:-games.channel3.atv.coretest}"
readonly derived_data="${TVOS_CORE_TEST_DERIVED_DATA:-${TMPDIR:-/tmp}/channel3-tvos-core-tests}"
# Automatic signing needs the team; the test targets carry no team of their own.
readonly development_team="${TVOS_DEVELOPMENT_TEAM:-CSDN779BKK}"
# Which tests to run; override to widen or narrow the on-device selection.
# ServerRomGameplayTests skips itself unless ROMM_ORIGIN/ROMM_USERNAME/
# ROMM_PASSWORD are set, so it is harmless to include by default.
readonly test_selection="${TVOS_CORE_TEST_SELECTION:--only-testing:Channel3Tests/BundledCoreSmokeTests -only-testing:Channel3Tests/ServerRomGameplayTests}"

cd "$project_root"

readonly common_args=(
  -project Channel3.xcodeproj
  -scheme Channel3
  -configuration Release
  -destination "id=$device_id"
  -derivedDataPath "$derived_data"
)

echo "==> build-for-testing (Release, testable, id=$bundle_identifier)"
xcodebuild build-for-testing \
  "${common_args[@]}" \
  -allowProvisioningUpdates \
  PRODUCT_BUNDLE_IDENTIFIER="$bundle_identifier" \
  DEVELOPMENT_TEAM="$development_team" \
  CODE_SIGN_STYLE=Automatic \
  CODE_SIGNING_ALLOWED=YES \
  ENABLE_TESTABILITY=YES \
  $test_selection

readonly app="$derived_data/Build/Products/Release-appletvos/Channel3.app"
[ -d "$app" ] || { echo "error: built app not found at $app" >&2; exit 1; }

# Resolve the signing identity codesign already used for the app (written to a
# temp file rather than piped, so a closed pipe cannot trip `set -o pipefail`).
readonly cs_out="$(mktemp)"
trap 'rm -f "$cs_out"' EXIT
codesign -dvvv "$app" >"$cs_out" 2>&1 || true
identity="$(sed -n 's/^Authority=\(Apple Development.*\)$/\1/p' "$cs_out" | head -1)"
: "${identity:=Apple Development}"
echo "==> re-signing identity: $identity"

# Fix each embedded package framework whose bundle id collides with the app,
# then make sure the app can find its frameworks on device. Every framework is
# checked, not only `*PackageProduct.framework`: Xcode 27 also embeds a package
# *target* shared by two products under its plain name
# (`Channel3Domain.framework`) with the app's identifier, and installd rejects
# that one the same way. The core frameworks carry their own identifiers and
# are left alone.
resealed=0
for fw in "$app"/Frameworks/*.framework; do
  [ -d "$fw" ] || continue
  fw_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$fw/Info.plist" 2>/dev/null || true)"
  [ "$fw_id" = "$bundle_identifier" ] || continue
  suffix="$(basename "$fw" .framework | sed 's/_.*//' | tr '[:upper:]' '[:lower:]')"
  new_id="$bundle_identifier.$suffix"
  echo "==> fixing duplicate id on $(basename "$fw"): $fw_id -> $new_id"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $new_id" "$fw/Info.plist"
  codesign --force --timestamp=none --sign "$identity" "$fw"
  resealed=1
done

# Xcode points the app's rpath at the build machine's PackageFrameworks dir;
# add the on-device location so dyld can load the embedded frameworks. Ignore
# the error if the rpath is already present.
if otool -l "$app/$(basename "$app" .app)" | grep -q "@executable_path/Frameworks"; then
  echo "==> @executable_path/Frameworks rpath already present"
else
  echo "==> adding @executable_path/Frameworks rpath"
  install_name_tool -add_rpath @executable_path/Frameworks "$app/$(basename "$app" .app)"
  resealed=1
fi

# Bake RomM credentials into the test bundle's Info.plist (never committed; the
# built bundle lives only under the derived-data path). On a real device the
# system strips launch environment and arguments from an app it launches, so
# this Info.plist value is what actually reaches ServerRomGameplayTests, which
# reads it via `Bundle.object(forInfoDictionaryKey:)`. Absent credentials leave
# the test to skip itself.
readonly xctest_plist="$app/PlugIns/Channel3Tests.xctest/Info.plist"
if [ -f "$xctest_plist" ]; then
  injected_creds=0
  # The TVOS_AUDIO_* knobs are not credentials, but they reach the device the
  # same way: the length in seconds of the PlayStation audio test and of
  # AudioOutputDeviceTests, and the switch for the latter's legacy probe.
  for var in ROMM_ORIGIN ROMM_TOKEN ROMM_USERNAME ROMM_PASSWORD TVOS_AUDIO_SYNC_SECONDS TVOS_AUDIO_ROUTE_SECONDS TVOS_AUDIO_LEGACY_PROBE; do
    value="${!var:-}"
    [ -n "$value" ] || continue
    /usr/libexec/PlistBuddy -c "Delete :$var" "$xctest_plist" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c "Add :$var string $value" "$xctest_plist"
    injected_creds=1
    echo "==> baked $var into the test bundle Info.plist"
  done
  if [ "$injected_creds" = 1 ]; then
    codesign --force --timestamp=none --sign "$identity" "$app/PlugIns/Channel3Tests.xctest"
    resealed=1
  fi
fi

if [ "$resealed" = 1 ]; then
  echo "==> re-sealing app bundle"
  codesign --force --timestamp=none \
    --preserve-metadata=entitlements,requirements,flags \
    --sign "$identity" "$app"
fi

# Forward RomM credentials into the test runner (never written to the repo) so
# ServerRomGameplayTests can pull real ROMs at runtime; absent credentials leave
# the test to skip itself. Environment variables reach the test on the simulator
# but are stripped when an app launches on a real device, so also pass them as
# `-KEY value` launch arguments, which survive to the device and surface through
# UserDefaults.
readonly xctestrun="$(ls "$derived_data"/Build/Products/*.xctestrun 2>/dev/null | head -1)"
if [ -n "${xctestrun:-}" ]; then
  /usr/libexec/PlistBuddy -c "Add :Channel3Tests:CommandLineArguments array" "$xctestrun" 2>/dev/null || true
  for var in ROMM_ORIGIN ROMM_TOKEN ROMM_USERNAME ROMM_PASSWORD TVOS_AUDIO_SYNC_SECONDS TVOS_AUDIO_ROUTE_SECONDS TVOS_AUDIO_LEGACY_PROBE; do
    value="${!var:-}"
    [ -n "$value" ] || continue
    /usr/libexec/PlistBuddy -c "Delete :Channel3Tests:EnvironmentVariables:$var" "$xctestrun" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c "Add :Channel3Tests:EnvironmentVariables:$var string $value" "$xctestrun"
    /usr/libexec/PlistBuddy -c "Add :Channel3Tests:CommandLineArguments: string -$var" "$xctestrun"
    /usr/libexec/PlistBuddy -c "Add :Channel3Tests:CommandLineArguments: string $value" "$xctestrun"
    echo "==> forwarded $var to the test runner"
  done
fi

# A sleeping Apple TV still installs and launches the test host, but never
# brings it to the foreground, and anything timed against real audio hardware
# then measures the device's sleep (AudioOutputDeviceTests fails itself as a
# void run). Nothing here can wake it, so say so before the run rather than
# after. Captured into a variable first: a pipe into `grep -q` under pipefail
# reports failure when grep closes the pipe early.
displays="$(xcrun devicectl device info displays --device "$device_id" --timeout 20 2>/dev/null || true)"
case "$displays" in
  *"backlight is off"*)
    echo "==> WARNING: the Apple TV's display is asleep. Wake it with the remote before"
    echo "    trusting any audio or timing result from this run."
    ;;
esac

echo "==> test-without-building (install + run on $device_id)"
xcodebuild test-without-building \
  "${common_args[@]}" \
  $test_selection
