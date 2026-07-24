#!/usr/bin/env bash
# Regression coverage for Scripts/bump-build-version.sh against copies of the
# real project files, so the rewrite is exercised on the shapes it must match.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly bump="$project_root/Scripts/bump-build-version.sh"

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

mkdir -p "$test_dir/Scripts" "$test_dir/Romm5TV.xcodeproj"
cp "$bump" "$test_dir/Scripts/bump-build-version.sh"
cp "$project_root/Romm5TV.xcodeproj/project.pbxproj" "$test_dir/Romm5TV.xcodeproj/"
cp "$project_root/project-ios.yml" "$test_dir/"

readonly sandbox_bump="$test_dir/Scripts/bump-build-version.sh"
readonly pbxproj="$test_dir/Romm5TV.xcodeproj/project.pbxproj"
readonly spec="$test_dir/project-ios.yml"

setting_values() {
  sed -nE "s/^[[:space:]]*$1 = ([^;]+);.*/\1/p" "$pbxproj" | sort -u | tr '\n' ' '
}

# Start from a known state rather than whatever the repo happens to be at.
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION = [^;]+;/\1CURRENT_PROJECT_VERSION = 41;/' "$pbxproj"
sed -i '' -E 's/^([[:space:]]*)MARKETING_VERSION = [^;]+;/\1MARKETING_VERSION = 2.41;/' "$pbxproj"
sed -i '' -E 's/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: 41/' "$spec"
sed -i '' -E "s/^([[:space:]]*)MARKETING_VERSION: .*/\1MARKETING_VERSION: '2.41'/" "$spec"

"$sandbox_bump" --check >/dev/null

# --dry-run reports the next numbers without touching the files.
"$sandbox_bump" --dry-run >/dev/null
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '41 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '2.41 ' ]]

# A bump advances the build by one and follows it in the marketing version,
# preserving the existing major, across every configuration.
"$sandbox_bump" --no-generate >/dev/null 2>&1
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '42 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '2.42 ' ]]
grep -q 'CURRENT_PROJECT_VERSION: 42$' "$spec"
grep -q "MARKETING_VERSION: '2.42'\$" "$spec"
"$sandbox_bump" --check >/dev/null

# Both configurations were rewritten, not just the first match.
[[ "$(grep -c 'CURRENT_PROJECT_VERSION = 42;' "$pbxproj")" == '2' ]]
[[ "$(grep -c 'MARKETING_VERSION = 2.42;' "$pbxproj")" == '2' ]]

# --set jumps to an explicit build, still deriving the version from it.
"$sandbox_bump" --set 50 --no-generate >/dev/null 2>&1
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '50 ' ]]
[[ "$(setting_values MARKETING_VERSION)" == '2.50 ' ]]

# Build numbers are never reused, so going backwards is refused.
if "$sandbox_bump" --set 49 --no-generate >/dev/null 2>&1; then
  echo 'FAIL: lowering the build number was accepted' >&2
  exit 1
fi
[[ "$(setting_values CURRENT_PROJECT_VERSION)" == '50 ' ]]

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

echo 'PASS: build numbers increment once per upload and the version tracks them'
