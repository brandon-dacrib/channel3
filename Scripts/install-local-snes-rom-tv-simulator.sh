#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 /absolute/path/to/your-game.sfc [simulator-udid]" >&2
  exit 64
fi

readonly rom_path="$1"
readonly bundle_id='games.romm.romm5tv'
readonly device="${2:-booted}"

test -f "$rom_path"
case "${rom_path##*.}" in sfc|smc|SFC|SMC) ;; *) echo 'Expected an .sfc or .smc ROM.' >&2; exit 65 ;; esac

container="$(xcrun simctl get_app_container "$device" "$bundle_id" data)"
mkdir -p "$container/Documents"
cp "$rom_path" "$container/Documents/TestROM.${rom_path##*.}"
echo "Installed local ROM at $container/Documents/TestROM.${rom_path##*.}"
