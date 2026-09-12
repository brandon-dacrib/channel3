# Fix completion and internal TestFlight workflow

Every fix is complete only after its code, regression coverage, documentation,
Git history, and internal TestFlight build agree. A user may explicitly opt out
of a release for a particular change; otherwise use this checklist.

1. Update `docs/current-status.md` with the behavior, scope, verification, and
   any remaining hardware or core-specific qualification work.
2. Run the proportional automated tests and a tvOS build. Resolve warnings that
   indicate a new defect. Before archiving, run
   `Scripts/test-core-dsym-pipeline.sh` and
   `Scripts/verify-core-dsyms.sh --artifacts .build/cores`.
3. Run `bash Scripts/bump-build-number.sh`. It increments
   `CURRENT_PROJECT_VERSION` in both Debug and Release settings, updates
   `project-ios.yml`, and regenerates `Romm5iOS.xcodeproj`. Never edit the build
   number by hand and never reuse an App Store Connect build number. `--dry-run`
   previews; `--set BUILD` jumps to an explicit build after a rejected upload;
   `--check` verifies the tvOS project and the iOS spec agree.

   **`MARKETING_VERSION` stays 1.0 until a full release** — the script never
   touches it. A changed marketing version makes App Store Connect treat the
   build as a new version and hold it for a fresh Beta App Review (~24–48 h)
   before external testers can install it; builds that share an already-approved
   version skip review and go live in seconds. Build 30 shipped as 1.30 and paid
   that cost, which is why the scheme was reverted. Bump the marketing version
   deliberately, at a real release, not per build.
4. Review `git diff --check` and the complete diff, commit intentionally, and
   push the current upstream branch.
5. Archive the committed revision for `generic/platform=tvOS` using automatic
   signing and archive/derived-data paths outside synced folders. Run
   `Scripts/bump-build-number.sh --check` first, so the tvOS project and the
   iOS spec cannot drift apart unnoticed.
6. Before export, run
   `Scripts/verify-core-dsyms.sh --archive <path-to-Romm5TV.xcarchive>`. The
   archive must contain 25 matching, valid dSYM bundles: the app plus all 24
   bundled core frameworks. Do not upload if this gate fails.
   Preserve a signed-bundle inventory with
   `python3 Scripts/archive-inventory.py <archive> > <release>/archive-inventory.json`.
   It checks signatures, the exact core allowlist, and legal hashes; it does not
   replace the final compiler/linker license closure.
7. Export with `.build/ExportOptions.plist`, whose expected settings are
   `method=app-store-connect`, `destination=upload`, automatic signing, and
   `manageAppVersionAndBuildNumber=false`.
   Also set `testFlightInternalTestingOnly=true` while external release gates are
   open. Xcode then makes the uploaded build ineligible for external TestFlight
   or App Store distribution, including automatic tester-group assignment.
8. Confirm Xcode reports a successful upload with no missing-dSYM or
   `Upload Symbols Failed` warning. Update `docs/current-status.md` with the
   build number, upload result, and warnings (or explicitly record none), then
   commit and push that release record.
9. Merge the release branch into `main` and push it. A build that reached
   testers must not live only on a feature branch: `main` is what a fresh clone,
   CI, and the next branch point start from, so anything shipped and left
   unmerged silently becomes work the next change can lose or redo. Build 33
   shipped to internal *and* external testers while `main` still pointed at
   build 32, which is why this step exists. Prefer a fast-forward
   (`git merge --ff-only <branch>`); if `main` has moved, rebase or merge
   deliberately rather than forcing. Confirm with
   `git rev-list --count main..<branch>` reporting `0`, then delete the branch
   or carry it forward — do not leave a merged branch as the working default.

Uploads under this workflow are for internal TestFlight qualification only.
External TestFlight and App Store distribution remain blocked by
`docs/app-store-release-gates.md` and `docs/app-store-license-review.md`.

## When `xcodebuild` will not open the project

On this machine `xcodebuild` has twice failed in ways that look like a broken
project and are not. Both are storage-location problems, and both have a fix
that does not involve touching the build.

**Codesigning rejects "detritus".** Archiving inside `~/Documents` picks up
`com.apple.FinderInfo` extended attributes from iCloud sync, which Apple code
signing refuses. It is not the SIP-protected `com.apple.provenance` attribute,
and `xattr -cr` cannot clear it. Archive with `-archivePath` and
`-derivedDataPath` under `/tmp`.

**`xcodebuild` hangs outright.** On August 17, 2026 every invocation against the
project under `~/Documents` — including a bare `-list` — printed the invocation
banner and then hung forever, killable only with `SIGTERM`. It was not package
resolution, the destination, a cold derived-data path, or Xcode.app being
closed: `xcodebuild -version` worked, a nonexistent project errored correctly,
and the same project copied to `/tmp` reached "Resolve Package Graph"
immediately. A symlink from `/tmp` hung too, so it is the storage location
rather than the path string. The real fix is granting the terminal app Full Disk
Access in System Settings → Privacy & Security and relaunching it.

If that is not available, a release can still be built from a detached git
worktree outside `~/Documents`. Do **not** try to copy the repository — reading
file contents out of `~/Documents` in this state is extremely slow, and
`Vendor/` alone is 660 MB. The worktree costs nothing because git reads
packfiles:

1. `git worktree add --detach /tmp/romm5-wt <sha>`.
2. For every `submodule.<n>.path` in `.gitmodules`, set
   `git config submodule.<n>.url <repo>/<path>`. Without this the worktree
   fetches from the remotes and fails on pinned SHAs that were never pushed
   (`upload-pack: not our ref`). Point at the working copy, not at
   `.git/modules/<path>` — module directories can be renamed, as BlastEm's
   `.git/modules/BlastEmHighscore` is.
3. `git -c protocol.file.allow=always submodule update --recursive`. Without the
   flag git refuses local clones (CVE-2022-39253) with
   `transport 'file' not allowed`.
4. Repeat steps 2–3 inside `Vendor/PCSXReARMed` for its nested
   `frontend/libpicofe`.
5. Prove equivalence before trusting the tree: `diff` the worktree's
   `git submodule status --recursive` against the main checkout's — they must be
   SHA-identical — and confirm `git status` is clean.
6. Stage `.build/cores` and `.build/ExportOptions.plist` into the worktree, and
   archive with `-clonedSourcePackagesDirPath` pointing at an existing
   `SourcePackages` directory, since network package resolution hangs here too.

The normal gates then apply unchanged and are what actually licenses the upload:
`verify-core-dsyms.sh --archive` must report 24 core dSYMs plus the app dSYM, and
the archive's `SOURCE_PROVENANCE.txt` must carry the real commit and all 25
submodule SHAs. Build 34 shipped this way. One thing not to mistake for a defect
when auditing `Legal/ThirdPartyLicenses`: `libpicofe` contributes no files
because it ships no license-named files at all, which is also true of a normal
build.
