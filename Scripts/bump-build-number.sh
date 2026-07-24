#!/usr/bin/env bash
# Increments the build number for the next upload, across both tvOS
# configurations and the iOS XcodeGen spec.
#
# It deliberately never touches MARKETING_VERSION. The marketing version stays
# 1.0 until a full release: changing it makes App Store Connect treat the build
# as a new version and hold it for a fresh Beta App Review (~24-48 h) before it
# reaches external testers, which builds sharing an already-approved version
# skip entirely. Build 30 shipped as 1.30 and paid that cost once; see
# docs/current-status.md.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly tv_project="$project_root/Romm5TV.xcodeproj/project.pbxproj"
readonly ios_spec="$project_root/project-ios.yml"
readonly ios_project="$project_root/Romm5iOS.xcodeproj"

usage() {
  cat >&2 <<'EOF'
Usage: bump-build-number.sh [--set BUILD] [--check] [--dry-run] [--no-generate]

  (no flags)    Increment the build number by one.
  --set BUILD   Use BUILD as the build number instead of incrementing.
  --check       Verify every configuration agrees on the build number and the
                marketing version, and that the iOS spec matches. Changes
                nothing.
  --dry-run     Print the number that would be written and stop.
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

spec_value() {
  sed -nE "s/^[[:space:]]*$1: '?([^']+)'?[[:space:]]*$/\1/p" "$ios_spec"
}

current_build="$(require_single_value CURRENT_PROJECT_VERSION)"
current_marketing="$(require_single_value MARKETING_VERSION)"
[[ "$current_build" =~ ^[0-9]+$ ]] || { echo "CURRENT_PROJECT_VERSION is not an integer: $current_build" >&2; exit 1; }

if [[ "$mode" == 'check' ]]; then
  if [[ "$(spec_value CURRENT_PROJECT_VERSION)" != "$current_build" ]]; then
    echo "$ios_spec build $(spec_value CURRENT_PROJECT_VERSION) does not match $current_build" >&2
    exit 1
  fi
  if [[ "$(spec_value MARKETING_VERSION)" != "$current_marketing" ]]; then
    echo "$ios_spec version $(spec_value MARKETING_VERSION) does not match $current_marketing" >&2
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

echo "build $current_build -> $new_build (version stays $current_marketing)"
[[ "$dry_run" == 'no' ]] || exit 0

if ((new_build <= current_build)); then
  echo "Refusing to reuse or lower the build number: App Store Connect build numbers are never reused" >&2
  exit 1
fi

sed -i '' -E "s/^([[:space:]]*)CURRENT_PROJECT_VERSION = [^;]+;/\1CURRENT_PROJECT_VERSION = $new_build;/" "$tv_project"
# The iOS project is generated, so the spec is the source of truth for it.
sed -i '' -E "s/^([[:space:]]*)CURRENT_PROJECT_VERSION: .*/\1CURRENT_PROJECT_VERSION: $new_build/" "$ios_spec"

if [[ "$(unique_setting_values CURRENT_PROJECT_VERSION)" != "$new_build" ]]; then
  echo "Failed to rewrite $tv_project" >&2
  exit 1
fi
if [[ "$(unique_setting_values MARKETING_VERSION)" != "$current_marketing" ]]; then
  echo "MARKETING_VERSION changed unexpectedly in $tv_project" >&2
  exit 1
fi
[[ "$(spec_value CURRENT_PROJECT_VERSION)" == "$new_build" ]] || { echo "Failed to rewrite $ios_spec" >&2; exit 1; }

if [[ "$generate" == 'no' ]]; then
  :
elif command -v xcodegen >/dev/null 2>&1; then
  (cd "$project_root" && xcodegen generate --spec project-ios.yml >/dev/null)
  echo "Regenerated $(basename "$ios_project")"
else
  echo "xcodegen not installed: regenerate $(basename "$ios_project") before building iOS" >&2
fi

echo "Set build $new_build, version $current_marketing"
