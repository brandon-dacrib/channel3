# Fix completion and internal TestFlight workflow

> ## New App Store Connect record, September 16, 2026
>
> The September 14, 2026 renames changed the bundle identifier from
> `games.romm.romm5` to **`games.channel3.atv`**. Apple never allows a bundle
> identifier to change on an existing app record, so a new record was required.
> Build 37 and the entire internal/external TestFlight history stay with the old
> `romm5` record; build 38 is the first build on the new one.
>
> **Done September 16, 2026:**
>
> - The Account Holder accepted the updated Apple Developer Program License
>   Agreement. That banner was what disabled the New App dialog on September 15.
> - Registered the explicit App ID `games.channel3.atv` (description `Channel 3`,
>   no capabilities — the app has no entitlements file). **The September 15 note
>   that it was already registered was wrong:** it did not appear in the
>   Identifiers list or the New App bundle-ID menu until registered by hand.
> - Created the record: tvOS, English (U.S.), SKU `CHANNEL3-TVOS-001`, Full Access,
>   App Store Connect app ID **`6812823444`**. **Name `Channel 3 for RomM`:** the
>   bare `Channel 3` was rejected as *"already being used"*. See
>   [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §1
>   for why a RomM-bearing name needs counsel review before external distribution.
> - Created in the maintainer's knowledge that counsel has not signed off on G20
>   ([`legal/trademark.md`](legal/trademark.md) §3.1). The bundle identifier is now
>   permanent; the store name can still change on a later version.
>
> - **Uploaded build 38** (`1.0 (38)`, commit `f56937a`) at 14:18 EDT with
>   `-exportArchive -allowProvisioningUpdates`: "Upload succeeded", export
>   succeeded. The archive carried 24 core frameworks and 25 dSYMs. It still has
>   to finish App Store Connect processing and be assigned to the internal group.
>
> - **TestFlight groups on the new record.** `Channel 3 Internal` (internal,
>   automatic distribution, the Account Holder as tester) got build 38
>   automatically. `External Testers` (external) has build 38 **submitted to Beta
>   App Review** — a new record gets a fresh review, typically 24–48 h — with
>   the "What to Test" notes and no sign-in required. **Public link:
>   `https://testflight.apple.com/join/BJQVZdAJ`.** Anyone can join, with no limit,
>   but only once a build is approved.
> - **Test Information** was saved, copying the old record's review contact:
>   beta description, feedback email `brandon@price.consulting`, marketing URL
>   `https://channel3.games`, privacy policy URL `https://channel3.games/privacy`,
>   and review notes.
> - **App Store listing** (not submitted): four 3840×2160 screenshots, description,
>   promotional text, keywords, support/marketing URLs, copyright, subtitle, and
>   categories. See
>   [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §2.
> - **EU Digital Services Act trader status.** The account was briefly recorded as
>   a **non-trader** by mistake. The trader form was then completed with the
>   account address, the maintainer's phone number, and `support@channel3.games` (forwarded by
>   Cloudflare Email Routing), and the email code verified. The Account Holder
>   uploaded the requested name identification documents the same day; Apple's
>   verification of them is pending.
>
> **September 16, 2026, evening:** build 38 was **removed from Beta App Review**
> (only one build per version can be in review, and it had not been picked up)
> and **build 44** was added to `External Testers` and submitted in its place.
> Version 1.0 (build 44) was then **submitted to App Review** the same evening
> with the `APPLE-TESTING.md` reviewer access — see `current-status.md` and the
> submission pack.
>
> **Still open:**
>
> 1. **Confirm DSA trader verification.** The documents are uploaded. Once Apple
>    accepts them, App Information → Digital Services Act should no longer say
>    non-trader.
> 2. **Beta App Review for build 44** (38 was withdrawn). Reviewers have no demo RomM server (see
>    [`legal/app-store-submission-pack.md`](legal/app-store-submission-pack.md) §9);
>    if Apple asks for access, that is the gap.
> 3. **Re-pair the test devices.** The new bundle identifier gets its own
>    container, so the Keychain device token and saved controller mappings from the
>    old app are unreachable. Every tester starts from pairing again.
> 4. ~~Not yet set for App Store submission: pricing, age rating, App Privacy
>    labels, content rights~~ — all entered on the evening of September 16.
>    Only the reviewer's demo access is still missing; the draft submission
>    waits on it.
>
> This Mac has no local Apple Distribution certificate. `-exportArchive` with
> `-allowProvisioningUpdates` signs through the logged-in Xcode account instead.
> `.build/ExportOptions.plist` needs no change — it signs automatically against
> team `CSDN779BKK` and names no bundle identifier.

Every fix is complete only after its code, regression coverage, documentation,
Git history, and internal TestFlight build agree. A user may explicitly opt out
of a release for a particular change; otherwise use this checklist.

1. Update `docs/current-status.md` with the behavior, scope, verification, and
   any remaining hardware or core-specific qualification work.
2. Run the proportional automated tests and a tvOS build. Resolve warnings that
   indicate a new defect. The simulator runtime must match the SDK's major OS
   (`xcrun simctl runtime list`; `xcodebuild -downloadPlatform tvOS` if it is
   missing): Xcode 27 shipped with the tvOS 26.5 runtime, and build 53 passed
   every simulator gate while the tvOS 27 device refused to launch it
   (`docs/tvos-ui-learnings.md` §17). Before archiving, run
   `Scripts/test-core-dsym-pipeline.sh` and
   `Scripts/verify-core-dsyms.sh --artifacts .build/cores`.
3. Run `bash Scripts/bump-build-number.sh`. It increments
   `CURRENT_PROJECT_VERSION` in both Debug and Release settings. Never edit the
   build number by hand and never reuse an App Store Connect build number.
   `--dry-run` previews; `--set BUILD` jumps to an explicit build after a
   rejected upload; `--check` verifies every configuration agrees.

   **`MARKETING_VERSION` changes only at a release, by the maintainer's
   decision** — the script never touches it. A changed marketing version makes
   App Store Connect treat the build as a new version and hold it for a fresh
   Beta App Review (~24–48 h) before external testers can install it; builds
   that share an already-approved version skip review and go live in seconds.
   Build 30 shipped as 1.30 and paid that cost, which is why the scheme was
   reverted. Bump the marketing version deliberately, at a real release, not per
   build.

   **It is 1.0.1 from build 58.** Once App Review approves a version its train
   closes: the build 58 upload as 1.0 was refused on December 21, 2026 with
   "The train version '1.0' is closed for new build submissions", for an
   internal-only export. The archive, its dSYM gate and its inventory all pass
   before Apple says so, so when a version has been in review, check its state
   in App Store Connect before archiving. The same will happen to 1.0.1 when it
   is approved.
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
   **A build meant for an App Store submission must be exported without that
   key** — export with a copy of the plist that omits it, as build 52 was on
   September 25, 2026; a build uploaded with it is greyed out in the version's
   Add Build picker. After a rejection, swap the build on the version page,
   Save, press **Update Review** there, and only then "Resubmit to App Review"
   (`app-review-learnings.md` §5).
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
worktree outside `~/Documents`. **`bash Scripts/make-release-worktree.sh <commit>`
does steps 1–6 below** and prints `SUBMODULES-IDENTICAL` and `WORKTREE-READY`
(added September 25, 2026, when build 52 had to ship this way: `xcodebuild
-list` printed its banner and hung for two minutes in place, and answered in
two seconds for the same project copied to `/tmp`). Then run the simulator
tests, the archive, and the export from the worktree with
`-derivedDataPath /tmp/channel3-dd`; check out later commits in it with
`git -C /tmp/channel3-wt checkout --detach <sha>`. Do **not** try to copy the repository — reading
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
   submodule listing against the main checkout's — they must be
   SHA-identical — and confirm `git status` is clean. Since September 17, 2026
   use `bash -c 'source Scripts/libretro-core-symbols.sh;
   core_submodule_status_recursive "$PWD"'` rather than
   `git submodule status --recursive`: Mupen64Plus-Next's pinned tree carries a
   gitlink with no `.gitmodules` mapping
   (`mupen64plus-rsp-paraLLEl/lightning/gnulib`), on which git's own
   recursion aborts.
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
