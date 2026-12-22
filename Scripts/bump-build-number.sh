#!/usr/bin/env bash
# Increments the build number for the next upload, across both tvOS
# configurations.
#
# It deliberately never touches MARKETING_VERSION. The marketing version
# changes only at a release, by the maintainer's decision: changing it makes
# App Store Connect treat the build as a new version and hold it for a fresh
# Beta App Review (~24-48 h) before it reaches external testers, which builds
# sharing an already-approved version skip entirely. Build 30 shipped as 1.30
# and paid that cost once. It went from 1.0 to 1.0.1 at build 58, by hand,
# because App Review had approved 1.0 and Apple then refuses every further
# 1.0 upload; see docs/release-workflow.md and docs/current-status.md.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly tv_project="$project_root/Channel3.xcodeproj/project.pbxproj"

usage() {
  cat >&2 <<'EOF'
Usage: bump-build-number.sh [--set BUILD] [--check] [--dry-run]

  (no flags)    Increment the build number by one.
  --set BUILD   Use BUILD as the build number instead of incrementing.
  --check       Verify every configuration agrees on the build number and the
                marketing version. Changes nothing.
  --dry-run     Print the number that would be written and stop.
EOF
  exit 64
}

mode='bump'
dry_run='no'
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

if [[ "$mode" == 'check' ]]; then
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

if [[ "$(unique_setting_values CURRENT_PROJECT_VERSION)" != "$new_build" ]]; then
  echo "Failed to rewrite $tv_project" >&2
  exit 1
fi
if [[ "$(unique_setting_values MARKETING_VERSION)" != "$current_marketing" ]]; then
  echo "MARKETING_VERSION changed unexpectedly in $tv_project" >&2
  exit 1
fi

echo "Set build $new_build, version $current_marketing"
