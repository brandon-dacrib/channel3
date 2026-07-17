#!/usr/bin/env bash
# Creates a clean exact-source archive, including every tracked submodule file.
set -euo pipefail

readonly revision="${1:-HEAD}"
readonly release_name="${2:-romm5-source-$(git rev-parse --short=12 "$revision")}"
readonly output_dir="${SOURCE_RELEASE_DIR:-$PWD/.build/source-release}"
readonly archive="$output_dir/$release_name.tar.gz"
readonly manifest="$output_dir/$release_name.manifest.txt"
file_list="$(mktemp)"
trap 'rm -f "$file_list"' EXIT

if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
  echo 'Refusing to package a dirty working tree.' >&2
  exit 1
fi
if git submodule status --recursive | grep -E '^[+-]' >/dev/null; then
  echo 'Refusing to package missing or mismatched submodules.' >&2
  exit 1
fi
test "$(git rev-parse "$revision")" = "$(git rev-parse HEAD)"

mkdir -p "$output_dir"
git ls-files --recurse-submodules -z > "$file_list"
tar -czf "$archive" --null -T "$file_list"

{
  echo "archive: $(basename "$archive")"
  echo "romm5 commit: $(git rev-parse HEAD)"
  echo "created UTC: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo
  echo 'submodules:'
  git submodule status --recursive
  echo
  shasum -a 256 "$archive"
} > "$manifest"

echo "$archive"
echo "$manifest"
