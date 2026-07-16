#!/usr/bin/env bash
set -euo pipefail

readonly derived_data="${DERIVED_DATA_PATH:-$PWD/.build/DerivedData}"
readonly simulator_destination="${TVOS_SIMULATOR_DESTINATION:-platform=tvOS Simulator,name=Apple TV 4K (3rd generation),OS=latest}"

bash Scripts/verify-test-core.sh
bash Scripts/build-sameboy-core.sh

xcodebuild \
  -project Romm5TV.xcodeproj \
  -scheme Romm5TV \
  -configuration Release \
  -destination 'generic/platform=tvOS' \
  -derivedDataPath "$derived_data/device" \
  CODE_SIGNING_ALLOWED=NO \
  build

xcodebuild \
  -project Romm5TV.xcodeproj \
  -scheme Romm5TV \
  -configuration Debug \
  -destination "$simulator_destination" \
  -derivedDataPath "$derived_data/simulator" \
  CODE_SIGNING_ALLOWED=NO \
  test
