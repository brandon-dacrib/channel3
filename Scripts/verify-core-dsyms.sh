#!/usr/bin/env bash
# Verifies the 25 core dSYMs either in .build/cores or in a signed xcarchive.
set -euo pipefail

readonly project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_root/Scripts/libretro-core-symbols.sh"

usage() {
  echo "Usage: $0 [--artifacts CORE_DIRECTORY | --archive ARCHIVE_PATH]" >&2
  exit 64
}

mode="${1:---artifacts}"
path="${2:-$project_root/.build/cores}"
[[ $# -le 2 ]] || usage

case "$mode" in
  --artifacts)
    binary_root="$path"
    dsym_root="$path/dSYMs"
    ;;
  --archive)
    [[ -d "$path" ]] || { echo "Archive not found: $path" >&2; exit 1; }
    app="$(find "$path/Products/Applications" -maxdepth 1 -name '*.app' -type d | head -1)"
    [[ -n "$app" ]] || { echo "No app in archive: $path" >&2; exit 1; }
    binary_root="$app/Frameworks"
    dsym_root="$path/dSYMs"
    app_name="$(basename "$app" .app)"
    core_dsym_matches "$app/$app_name" "$dsym_root/$app_name.app.dSYM" || {
      echo "Missing or invalid app dSYM for $app_name" >&2
      exit 1
    }
    ;;
  *) usage ;;
esac

verified=0
for entry in "${bundled_core_entries[@]}"; do
  IFS='|' read -r dylib framework suffix <<<"$entry"
  if [[ "$mode" == '--archive' ]]; then
    binary="$binary_root/$framework.framework/$framework"
  else
    binary="$binary_root/$dylib"
  fi
  dsym="$dsym_root/$framework.framework.dSYM"
  core_has_final_install_name "$binary" "$framework" || {
    echo "Unexpected install name for $framework" >&2
    exit 1
  }
  core_dsym_matches "$binary" "$dsym" || {
    echo "Missing or invalid dSYM for $framework" >&2
    exit 1
  }
  verified=$((verified + 1))
done

if [[ "$mode" == '--archive' ]]; then
  dsym_count="$(find "$dsym_root" -maxdepth 1 -name '*.dSYM' -type d | wc -l | tr -d ' ')"
  [[ "$dsym_count" == '26' ]] || {
    echo "Expected exactly 26 archive dSYMs (app + 25 cores), found $dsym_count" >&2
    exit 1
  }
fi

echo "PASS: verified $verified matching core dSYMs${dsym_count:+ plus the app dSYM}"
