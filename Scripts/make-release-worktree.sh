#!/usr/bin/env bash
# Builds a detached git worktree of this repository outside the iCloud-synced
# ~/Documents tree, with every submodule checked out from the local clone, the
# prebuilt cores and the export options staged, so xcodebuild can archive a
# release when it hangs on the project in place (docs/release-workflow.md,
# "When xcodebuild will not open the project").
#
#   bash Scripts/make-release-worktree.sh <commit> [worktree-dir]
#
# Defaults the worktree to /tmp/channel3-wt. Prints SUBMODULES-IDENTICAL when
# the worktree's recursive submodule listing matches this checkout's, which is
# the equivalence proof the workflow asks for, and WORKTREE-READY at the end.
set -euo pipefail
R=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SHA=${1:?usage: make-release-worktree.sh <commit> [worktree-dir]}
W=${2:-/tmp/channel3-wt}

rm -rf "$W"
git -C "$R" worktree prune
git -C "$R" worktree add --detach "$W" "$SHA"

# Point every submodule at the local working copy: the pinned SHAs may never
# have been pushed to the upstream remotes, and local clones need the file
# transport re-enabled (CVE-2022-39253).
configure_and_update() { # $1 = repo dir in the worktree, $2 = matching dir here
  ( cd "$1"
    git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | while read -r key path; do
      name=${key#submodule.}; name=${name%.path}
      git config "submodule.$name.url" "$2/$path"
    done
    git -c protocol.file.allow=always submodule update --init )
}
configure_and_update "$W" "$R"
for gm in "$W"/Vendor/*/.gitmodules; do
  [ -f "$gm" ] || continue
  d=$(basename "$(dirname "$gm")")
  configure_and_update "$W/Vendor/$d" "$R/Vendor/$d"
done

# Equivalence: git's own --recursive status aborts on Mupen64Plus-Next's
# unmapped gitlink, so use the repository's tolerant lister.
( cd "$W" && bash -c 'source Scripts/libretro-core-symbols.sh; core_submodule_status_recursive "$PWD"' ) > "$W.subs-worktree"
( cd "$R" && bash -c 'source Scripts/libretro-core-symbols.sh; core_submodule_status_recursive "$PWD"' ) > "$W.subs-main"
if diff "$W.subs-worktree" "$W.subs-main" >/dev/null; then
  echo "SUBMODULES-IDENTICAL ($(wc -l < "$W.subs-worktree" | tr -d ' ') entries)"
else
  echo "SUBMODULES-DIFFER:"; diff "$W.subs-worktree" "$W.subs-main" || true
  exit 1
fi

mkdir -p "$W/.build"
cp -R "$R/.build/cores" "$W/.build/cores"
cp "$R/.build/ExportOptions.plist" "$W/.build/ExportOptions.plist"
echo "cores staged: $(ls "$W/.build/cores" | wc -l | tr -d ' ') entries"
[ -z "$(git -C "$W" status --short)" ] && echo "worktree clean" || { echo "worktree dirty:"; git -C "$W" status --short; }
echo "WORKTREE-READY $W"
