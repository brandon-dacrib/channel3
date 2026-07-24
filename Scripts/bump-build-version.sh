#!/usr/bin/env bash
# Increments the build number and derives the marketing version from it, so an
# upload is always version <major>.<build> (build 29 ships as version 1.29).
# Keeps the tvOS project and the iOS XcodeGen spec on the same numbers.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly tv_project="$project_root/Romm5TV.xcodeproj/project.pbxproj"
readonly ios_spec="$project_root/project-ios.yml"
readonly ios_project="$project_root/Romm5iOS.xcodeproj"

usage() {
  cat >&2 <<'EOF'
Usage: bump-build-version.sh [--set BUILD] [--check] [--dry-run]

  (no flags)    Increment the build number by one and set the marketing
                version to <major>.<build>.
  --set BUILD   Use BUILD as the build number instead of incrementing.
  --check       Verify every configuration agrees and the marketing version
                already matches the build number. Changes nothing.
  --dry-run     Print the numbers that would be written and stop.
  --no-generate Leave Romm5iOS.xcodeproj stale instead of regenerating it.
EOF
  exit 64
}

mode='bump'
dry_run='no'
generate='yes'
explicit_build=''

while [[ $# -gt 0 ]]; do
  case "$1" in
    --set)
      [[ $# -ge 2 ]] || usage
      explicit_build="$2"
      [[ "$explicit_build" =~ ^[0-9]+$ ]] || { echo "Build must be an integer: $explicit_build" >&2; exit 64; }
      shift 2
      ;;
    --check) mode='check'; shift ;;
    --dry-run) dry_run='yes'; shift ;;
    --no-generate) generate='no'; shift ;;
    *) usage ;;
  esac
done

# Every value of a build setting in the tvOS project, deduplicated. All
# configurations must agree before we are willing to rewrite them.
unique_setting_values() {
  local setting="$1"
  sed -nE "s/^[[:space:]]*$setting = ([^;]+);.*/\1/p" "$tv_project" | sort -u
}

require_single_value() {
  local setting="$1" values
  values="$(unique_setting_values "$setting")"
  if [[ -z "$values" ]]; then
    echo "$setting is not set in $tv_project" >&2
    exit 1
  fi
  if [[ "$(printf '%s\n' "$values" | wc -l | tr -d ' ')" != '1' ]]; then
    echo "$setting disagrees across configurations: $(printf '%s ' $values)" >&2
    exit 1
  fi
  printf '%s' "$values"
}

current_build="$(require_single_value CURRENT_PROJECT_VERSION)"
current_marketing="$(require_single_value MARKETING_VERSION)"
[[ "$current_build" =~ ^[0-9]+$ ]] || { echo "CURRENT_PROJECT_VERSION is not an integer: $current_build" >&2; exit 1; }
major="${current_marketing%%.*}"
[[ "$major" =~ ^[0-9]+$ ]] || { echo "MARKETING_VERSION has no numeric major: $current_marketing" >&2; exit 1; }

if [[ "$mode" == 'check' ]]; then
  expected="$major.$current_build"
  if [[ "$current_marketing" != "$expected" ]]; then
    echo "Version $current_marketing does not match build $current_build (expected $expected)" >&2
    exit 1
  fi
  echo "OK: version $current_marketing, build $current_build"
  exit 0
fi

if [[ -n "$explicit_build" ]]; then
  new_build="$explicit_build"
else
  new_build=$((current_build + 1))
fi
new_marketing="$major.$new_build"

echo "version $current_marketing (build $current_build) -> version $new_marketing (build $new_build)"
[[ "$dry_run" == 'no' ]] || exit 0

if ((new_build < current_build)); then
  echo "Refusing to lower the build number: App Store Connect build numbers are never reused" >&2
  exit 1
fi

rewrite_setting() {
  local file="$1" setting="$2" value="$3"
  sed -i '' -E "s/^([[:space:]]*)$setting = [^;]+;/\1$setting = $value;/" "$file"
}

rewrite_setting "$tv_project" CURRENT_PROJECT_VERSION "$new_build"
rewrite_setting "$tv_project" MARKETING_VERSION "$new_marketing"

# The iOS project is generated, so the spec is the source of truth for it.
sed -i '' -E "s/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: $new_build/" "$ios_spec"
sed -i '' -E "s/^([[:space:]]*)MARKETING_VERSION: .*/\1MARKETING_VERSION: '$new_marketing'/" "$ios_spec"

if [[ "$(unique_setting_values CURRENT_PROJECT_VERSION)" != "$new_build" ]] ||
  [[ "$(unique_setting_values MARKETING_VERSION)" != "$new_marketing" ]]; then
  echo "Failed to rewrite $tv_project" >&2
  exit 1
fi
grep -q "CURRENT_PROJECT_VERSION: $new_build\$" "$ios_spec" || { echo "Failed to rewrite $ios_spec" >&2; exit 1; }
grep -q "MARKETING_VERSION: '$new_marketing'\$" "$ios_spec" || { echo "Failed to rewrite $ios_spec" >&2; exit 1; }

if [[ "$generate" == 'no' ]]; then
  :
elif command -v xcodegen >/dev/null 2>&1; then
  (cd "$project_root" && xcodegen generate --spec project-ios.yml >/dev/null)
  echo "Regenerated $(basename "$ios_project")"
else
  echo "xcodegen not installed: regenerate $(basename "$ios_project") before building iOS" >&2
fi

echo "Set version $new_marketing, build $new_build"
