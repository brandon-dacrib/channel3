#!/usr/bin/env bash
# Runs the bundled-core lifecycle and load-entry smoke suite on a dedicated,
# paired Apple TV. It does not target the living-room/TestFlight app: the
# debug test host gets its own bundle identifier by default.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly device_id="${TVOS_DEVICE_ID:?Set TVOS_DEVICE_ID to the paired Apple TV identifier.}"
readonly bundle_identifier="${TVOS_CORE_TEST_BUNDLE_IDENTIFIER:-games.romm.romm5.coretest}"
readonly derived_data="${TVOS_CORE_TEST_DERIVED_DATA:-${TMPDIR:-/tmp}/romm5-tvos-core-tests}"

cd "$project_root"

xcodebuild \
  -project Romm5TV.xcodeproj \
  -scheme Romm5TV \
  -configuration Debug \
  -destination "id=$device_id" \
  -derivedDataPath "$derived_data" \
  PRODUCT_BUNDLE_IDENTIFIER="$bundle_identifier" \
  CODE_SIGNING_ALLOWED=YES \
  -only-testing:Romm5TVTests/BundledCoreSmokeTests \
  test
