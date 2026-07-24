#!/usr/bin/env bash
# Regression coverage for Scripts/bump-build-number.sh against copies of the
# real project files, so the rewrite is exercised on the shapes it must match.
# The load-bearing case is that MARKETING_VERSION is never touched: changing it
# costs a fresh Beta App Review before external testers get the build.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly bump="$project_root/Scripts/bump-build-number.sh"

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

mkdir -p "$test_dir/Scripts" "$test_dir/Romm5TV.xcodeproj"
cp "$bump" "$test_dir/Scripts/bump-build-number.sh"
cp "$project_root/Romm5TV.xcodeproj/project.pbxproj" "$test_dir/Romm5TV.xcodeproj/"
cp "$project_root/project-ios.yml" "$test_dir/"

readonly sandbox_bump="$test_dir/Scripts/bump-build-number.sh"
readonly pbxproj="$test_dir/Romm5TV.xcodeproj/project.pbxproj"
readonly spec="$test_dir/project-ios.yml"

setting_values() {
  sed -nE "s/^[[:space:]]*$1 = ([^;]+);.*/\1/p" "$pbxproj" | sort -u | tr '\n' ' '
}

# Start from a known state rather than whatever the repo happens to be at.
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION = [^;]+;/\1CURRENT_PROJECT_VERSION = 41;/' "$pbxproj"
sed -i '' -E 's/^([[:space:]]*)MARKETING_VERSION = [^;]+;/\1MARKETING_VERSION = 1.0;/' "$pbxproj"
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: 41/' "$spec"
sed -i '' -E "s/^([[:space:]]*)MARKETING_VERSION: .*/\1MARKETING_VERSION: '1.0'/" "$spec"

"$sandbox_bump" --check >/dev/null

# --dry-run reports the next number without touching the files.
"$sandbox_bump" --dry-run >/dev/null
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '41 ' ]]

# A bump advances the build by one across every configuration and leaves the
# marketing version alone — the whole point of the script.
"$sandbox_bump" --no-generate >/dev/null 2>&1
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '42 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '1.0 ' ]]
grep -q 'CURRENT_PROJECT_VERSION: 42$' "$spec"
grep -q "MARKETING_VERSION: '1.0'\$" "$spec"
"$sandbox_bump" --check >/dev/null

# Both configurations were rewritten, not just the first match.
[[ "$(grep -c 'CURRENT_PROJECT_VERSION = 42;' "$pbxproj")" == '2' ]]
[[ "$(grep -c 'MARKETING_VERSION = 1.0;' "$pbxproj")" == '2' ]]

# A marketing version that is not 1.0 is still left exactly as found, so a real
# release can set it once and keep bumping builds underneath it.
sed -i '' -E 's/^([[:space:]]*)MARKETING_VERSION = [^;]+;/\1MARKETING_VERSION = 2.1;/' "$pbxproj"
sed -i '' -E "s/^([[:space:]]*)MARKETING_VERSION: .*/\1MARKETING_VERSION: '2.1'/" "$spec"
"$sandbox_bump" --no-generate >/dev/null 2>&1
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '43 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '2.1 ' ]]

# --set jumps to an explicit build.
"$sandbox_bump" --set 50 --no-generate >/dev/null 2>&1
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '50 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '2.1 ' ]]

# Build numbers are never reused, so standing still or going backwards is
# refused.
for rejected in 50 49; do
  if "$sandbox_bump" --set "$rejected" --no-generate >/dev/null 2>&1; then
    echo "FAIL: build number $rejected was accepted" >&2
    exit 1
  fi
done
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '50 ' ]]

# A spec that has drifted from the tvOS project is reported, not papered over.
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: 12/' "$spec"
if "$sandbox_bump" --check >/dev/null 2>&1; then
  echo 'FAIL: --check passed with a stale iOS spec' >&2
  exit 1
fi
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: 50/' "$spec"

# Configurations that disagree are a bug, not something to silently overwrite.
awk '!done && sub(/CURRENT_PROJECT_VERSION = 50;/, "CURRENT_PROJECT_VERSION = 7;") { done = 1 } { print }' \
  "$pbxproj" >"$test_dir/mismatched" && mv "$test_dir/mismatched" "$pbxproj"
[[ "$(grep -c 'CURRENT_PROJECT_VERSION = 7;' "$pbxproj")" == '1' ]]
if "$sandbox_bump" --no-generate >/dev/null 2>&1; then
  echo 'FAIL: mismatched configurations were accepted' >&2
  exit 1
fi
if "$sandbox_bump" --check >/dev/null 2>&1; then
  echo 'FAIL: --check passed with mismatched configurations' >&2
  exit 1
fi

echo 'PASS: build numbers increment once per upload and the marketing version is left alone'
