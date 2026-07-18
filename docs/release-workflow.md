# Fix completion and internal TestFlight workflow

Every fix is complete only after its code, regression coverage, documentation,
Git history, and internal TestFlight build agree. A user may explicitly opt out
of a release for a particular change; otherwise use this checklist.

1. Update `docs/current-status.md` with the behavior, scope, verification, and
   any remaining hardware or core-specific qualification work.
2. Run the proportional automated tests and a tvOS build. Resolve warnings that
   indicate a new defect; retain known core-framework dSYM warnings in the
   release record until the dSYM pipeline is fixed.
3. Increment `CURRENT_PROJECT_VERSION` in both Debug and Release settings. Never
   reuse an App Store Connect build number.
4. Review `git diff --check` and the complete diff, commit intentionally, and
   push the current upstream branch.
5. Archive the committed revision for `generic/platform=tvOS` using automatic
   signing and archive/derived-data paths outside synced folders.
6. Export with `.build/ExportOptions.plist`, whose expected settings are
   `method=app-store-connect`, `destination=upload`, automatic signing, and
   `manageAppVersionAndBuildNumber=false`.
7. Confirm Xcode reports a successful upload. Update `docs/current-status.md`
   with the build number, upload result, and any warnings, then commit and push
   that release record.

Uploads under this workflow are for internal TestFlight qualification only.
External TestFlight and App Store distribution remain blocked by
`docs/app-store-release-gates.md` and `docs/app-store-license-review.md`.
