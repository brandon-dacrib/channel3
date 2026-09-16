# Fix completion and internal TestFlight workflow

> ## BLOCKED: the checklist below assumes an App Store Connect record that no longer exists
>
> The September 14, 2026 renames changed the bundle identifier from
> `games.romm.romm5` to **`games.channel3.atv`**. Apple never allows a bundle
> identifier to change on an existing app record, so **builds cannot be uploaded
> until a new record is created.** Build 37 and the entire internal/external
> TestFlight history stay with the old record. Local `main` is at build 38, which
> has never been uploaded, so 38 is still available — do not bump past it.
>
> One-time setup, in this order. Every step needs the maintainer's Apple ID; none
> of it can be automated from a session.
>
> **Verified blocker, September 15, 2026: App Store Connect will not open the New
> App dialog.** The ⊕ control was pressed three ways — synthetic pointer events,
> a real OS-level click, and `AXPress` through the accessibility API, which
> resolved `button New App of … window App Store Connect` — and none produced a
> dialog, sheet, or form field. The only stated cause on the page is the banner:
> *"The Apple Developer Program License Agreement has been updated… In order to
> update your existing apps and submit new apps, the Account Holder must review
> and accept the updated agreement."* A second banner requires Digital Services
> Act **trader status** before new apps or updates can be distributed in the EU.
> Both need the Account Holder; neither can be done from a session, and accepting
> a legal agreement on the maintainer's behalf would not be appropriate even if it
> could.
>
> 1. **Settle the name (G20).** Creating the record freezes the name *and*
>    `games.channel3.atv` together, permanently. Two names were already burned by
>    adopting before searching. See [`legal/trademark.md`](legal/trademark.md) §3.1
>    — the USPTO record is verified and favourable, but counsel has not signed off
>    on Channel 3 Entertainment Inc.'s common-law use.
> 2. **Mint an Apple Distribution certificate.** As of September 15, 2026 this Mac
>    has only an *Apple Development* identity
>    (`Apple Development: brandon@dacrib.net (85HP3CQMRW)`) and **zero provisioning
>    profiles**, so `-exportArchive` cannot sign for the App Store. Sign in to
>    Xcode → Settings → Accounts with the team `CSDN779BKK` Apple ID and let it
>    create the distribution certificate; 2FA makes this interactive by definition.
> 3. **Register the App ID** `games.channel3.atv`. Xcode's automatic signing will
>    create it on the first signed archive once the account is present, or do it at
>    developer.apple.com → Identifiers.
> 4. **Create the App Store Connect record.** Name `Channel 3`, primary language
>    English (U.S.), SKU `CHANNEL3-TVOS-001`, bundle ID `games.channel3.atv`. All
>    the field values are drafted in
>    [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §1–2
>    with character counts already verified. **The bare app name `Channel 3` is
>    untested for availability** — `Channel 3 Gaming` and `Channel3` already exist
>    as App Store app names, so have a qualified fallback ready.
> 5. **Capture the public TestFlight link** once external testing is enabled. App
>    Store Connect generates it at TestFlight → the external group → Public Link.
>    It is needed for the channel3.games site, so record it in
>    [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §2.4
>    next to the other published URLs rather than leaving it only in the console.
> 6. **Re-pair the test devices.** The new bundle identifier gets its own
>    container, so the Keychain device token and saved controller mappings from the
>    old app are unreachable. Every tester starts from pairing again.
>
> External TestFlight and App Store additionally need `channel3.games` registered
> (G21) — the Support URL and Privacy Policy URL are required fields and are
> currently dead links. Internal TestFlight does not need them.
>
> **Already verified on build 38, so steps 2–4 are the only gap to an upload:** the
> unsigned Release archive succeeds and reports `games.channel3.atv`, `1.0 (38)`,
> with 24 core frameworks, the `Legal/` payload, and 25 dSYMs; both pre-archive
> dSYM gates pass; and the full test suite is green. `.build/ExportOptions.plist`
> needs no change — it signs automatically against team `CSDN779BKK` and names no
> bundle identifier.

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
   `CURRENT_PROJECT_VERSION` in both Debug and Release settings. Never edit the
   build number by hand and never reuse an App Store Connect build number.
   `--dry-run` previews; `--set BUILD` jumps to an explicit build after a
   rejected upload; `--check` verifies every configuration agrees.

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
   `Scripts/verify-core-dsyms.sh --archive <path-to-Channel3.xcarchive>`. The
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

1. `git worktree add --detach /tmp/channel3-wt <sha>`.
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
