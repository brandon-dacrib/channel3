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
7. Export with `.build/ExportOptions.plist`, whose expected settings are
   `method=app-store-connect`, `destination=upload`, automatic signing, and
   `manageAppVersionAndBuildNumber=false`.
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
