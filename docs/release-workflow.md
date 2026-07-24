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
3. Run `bash Scripts/bump-build-version.sh`. It increments
   `CURRENT_PROJECT_VERSION` in both Debug and Release settings, sets
   `MARKETING_VERSION` to `<major>.<build>` so build 30 ships as version 1.30,
   updates `project-ios.yml`, and regenerates `Romm5iOS.xcodeproj`. Never edit
   either number by hand and never reuse an App Store Connect build number.
   `--dry-run` previews the numbers; `--set BUILD` jumps to an explicit build
   after a rejected upload; `--check` verifies the two are already in step.
   Because each build now carries a new marketing version, Apple requires a
   fresh Beta App Review (typically 24–48 h) before it reaches *external*
   testers; internal testing is unaffected.
4. Review `git diff --check` and the complete diff, commit intentionally, and
   push the current upstream branch.
5. Archive the committed revision for `generic/platform=tvOS` using automatic
   signing and archive/derived-data paths outside synced folders. Run
   `Scripts/bump-build-version.sh --check` first; the archive must carry a
   marketing version that matches its build number.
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

Uploads under this workflow are for internal TestFlight qualification only.
External TestFlight and App Store distribution remain blocked by
`docs/app-store-release-gates.md` and `docs/app-store-license-review.md`.
