#!/usr/bin/env bash
set -euo pipefail

readonly derived_data="${DERIVED_DATA_PATH:-$PWD/.build/DerivedData}"
readonly simulator_destination="${TVOS_SIMULATOR_DESTINATION:-platform=tvOS Simulator,name=Apple TV 4K (3rd generation),OS=latest}"

for tool in rg python3 xcodebuild; do
  command -v "$tool" >/dev/null || { echo "Missing build prerequisite: $tool" >&2; exit 1; }
done

bash Scripts/test-bump-build-number.sh
python3 Scripts/test-release-readiness.py

bash Scripts/build-gambatte-core.sh
bash Scripts/build-libretro-cores.sh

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

xcodebuild \
  -project Romm5iOS.xcodeproj \
  -scheme Romm5iOS \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$derived_data/ios-device" \
  CODE_SIGNING_ALLOWED=NO \
  build

xcodebuild \
  -project Romm5iOS.xcodeproj \
  -scheme Romm5iOS \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$derived_data/ios-simulator" \
  CODE_SIGNING_ALLOWED=NO \
  build
