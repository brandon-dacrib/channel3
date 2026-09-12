#!/usr/bin/env bash
# Packages exact sources plus minimal Git metadata required by core build recipes.
set -euo pipefail
exec python3 "$(dirname "$0")/create-source-release.py" "$@"
