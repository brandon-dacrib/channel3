# Distribution and open-source readiness

Reviewed September 12, 2026 for version 1.0, build 35. The repository is private.
This preparation does not clear external TestFlight or App Store distribution.
The controlling gaps are in [the compliance register](legal/compliance-gap-register.md).

September 13 owner decisions: keep the repository private until the owner reviews
the personal metadata in its history. Use **support@channel3.games** for public
support/privacy/security contact. RomM permission was received on Discord according
to the maintainer; the message permalink and exact scope remain to be retained.
The maintainer estimates Aptabase retention at six months, but the provider's
[current privacy policy](https://aptabase.com/legal/privacy) says up to five years
and describes a daily IP-derived identifier. A six-month deletion promise therefore
remains unverified. The bundled disclosure now states the provider's published terms.

## Engineering preparation

- Default-off analytics, fresh consent on upgrade, a visible toggle, and an
  allowlist that prevents server-supplied platform text entering analytics.
- Privacy & Legal available from Settings and before pairing. Offline license,
  provenance, manifest, and privacy text browsing works without a web browser.
- All 24 core manifests, including FCEUmm; full Aptabase MIT notice; Gearsystem
  and Gearcoleco miniz MIT notices. The pinned bsnes top-level license already
  contains the full libco/nall ISC notice, correcting the older gap assessment.
- Relative legal checksums survive copying from a build directory into an archive.
- Contributor and security guidance, expanded local-file ignores, CI payload
  checks, and anonymous pinned-source verification tooling.
- CI installs its missing ripgrep prerequisite; the local build script fails
  early with an explicit missing-tool message instead of after compiling a core.
- Exact-source export now includes Aptabase and a single-commit shallow Git
  snapshot for the app and each submodule, preserving the original commit IDs
  required by the build scripts. No local Git config, credentials, reflogs, or
  parent history are copied. A regression proves unchanged parent files survive
  while private configuration and untracked files do not.
- Gitleaks scanned all 88 existing root-history commits. Its only finding was
  the synthetic `channel3_test_undeclared` option key; a path-and-value-specific
  exclusion produces a clean scan. This is not a guarantee that no sensitive
  information exists. Historical documentation contains personal emails, local
  hostnames, device identifiers, and account/team identifiers for owner review.

## Public repository gates

1. Confirm the owner accepts publication of the existing history and its personal
   metadata; review branches, tags, issues, Actions logs/artifacts, and attachments.
   Changing repository visibility exposes more than today's files. Do not rewrite
   or delete history without a separate, explicit decision.
2. Anonymous GitHub commit checks passed for all 26 pins (24 cores, nested
   libpicofe, and Aptabase) on September 12. Repeat
   `python3 Scripts/check-public-source-pins.py` at publication and retain its
   JSON report. Test a recursive clone on a clean machine.
3. Generate and validate the exact-source release using the procedure below.
   Preserve sources for earlier distributed builds as well as the new build,
   including the PCE Fast patch and build/install recipes. A final clean rebuild
   and compiler-input closure still need qualification.
4. Private vulnerability reports use support@channel3.games, as recorded in SECURITY.md;
   verify mailbox delivery before publication. GitHub returned 404 for its private
   reporting setting on the private repository. The initial authenticated inventory
   found no releases, open issues, or retained Actions artifacts; review the current
   inventory, Actions logs, and historical branches before changing visibility.
5. Publish immutable per-build source archives and hashes; verify every URL while
   logged out. Replace the in-app publication-pending wording only when they exist.

## External binary distribution gates

- Written resolution of Apple terms, GPL/AGPL combination, Installation Information,
  LGPL relinking, and source delivery for historical external builds.
- Preserve the reported Discord RomM permission and verify its scope.
- Confirm Aptabase retention/processor details;
  finish and publish the policy, then reconcile App Store privacy labels and URL.
  The public contact is support@channel3.games. `PRIVACY.md` is the current engineering disclosure, not a declaration that these
  operator obligations are satisfied. The older policy draft contains placeholders.
- Physical Apple TV qualification of input, audio, pacing, lifecycle, saves, and
  library/download focus behavior. Simulator tests do not close this gate.
- Review access with authorized content, applicable content/age controls, store
  screenshots, and verified App Store Connect metadata.
- Final compiler/linker/resource license closure matched to the archive. The
  packaged license inventory is not a compiler-input SBOM or legal opinion.

Apple still requires an accessible in-app privacy policy and review access in its
[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).
GitHub documents the effects of publication in
[repository visibility](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility).

## Verification and release

Shared Swift tests: 58 XCTest plus 21 Swift Testing checks passed. Build-number
regressions and three release-payload/export tests passed. Core symbol regression and
all 24 existing device core dSYM pairs passed. tvOS simulator and archive results
are recorded in `current-status.md`. Marketing version remains 1.0.

Build 35 (`e99828c`) uploaded for internal TestFlight only on September 13 with
no upload or missing-symbol warnings. The signed archive passed all 25 dSYM
checks, signatures, the 24-core allowlist, and legal hashes. The exact-source
archive, hash manifest, and signed-app inventory are staged in a **private draft**
release and retained in `.build/releases/build-35/`. Final extraction/regression
checks passed. Targeted Xcode 16.4 DOSBox CI passed; the full clean CI run remains
pending. See `current-status.md` for the artifact hash, URLs, and archive location.
These results do not authorize publication or external binary distribution.

## Exact source packaging

From a clean checkout with recursive submodules initialized and the pinned SDK
resolved, run:

```bash
SOURCE_PACKAGE_CHECKOUT=/absolute/path/to/SourcePackages/checkouts/aptabase-swift \
  bash Scripts/create-source-release.sh HEAD channel3-source-build-35
```

The output directory defaults to `.build/source-release`. The JSON manifest
records the archive hash, root commit, submodule pins, and SDK pin. Existing
output files are never overwritten. Extract into a new directory, compare Git
and submodule revisions to the manifest, then run the README build recipe. Core
recipes work against the included shallow snapshots. Xcode still resolves its
pinned SDK through SwiftPM; the same SDK source is also included under
`.source-dependencies/aptabase-swift` for inspection and source completeness.
The archive contains no ROMs added by this project, signing keys, or build output.

## September 17, 2026 publication pass

- Tagged **`v1.0`** (version 1.0, build 44 — the build submitted to App Review on
  September 16). The tag marks the source state prepared for the public
  repository; it is not a statement that the binary gates above are cleared.
- Published the GitHub release
  [`v1.0`](https://github.com/brandon-dacrib/channel3/releases/tag/v1.0)
  ("Channel 3 1.0 (build 44)", not a draft, marked latest) with the exact-source
  archive `channel3-source-v1.0-build.44.tar.gz` (235,095,571 bytes, SHA-256
  `1f0aed3cb1bbee2284172289eebf5552260c3482528bb31c42a17735fc68897d`, root
  commit `f40e4f0`, 25 submodule pins, Aptabase 0.3.11) and its JSON manifest.
  The download was re-hashed after upload and matched. The archive was built
  with `SOURCE_PACKAGE_CHECKOUT` pointing at Xcode's own DerivedData checkout,
  because the two checkouts under `.build/` still carry Git alternates to the
  pre-rename `romm5` directory and fail `git status`. Because the repository is
  private, the release URL is not yet reachable logged out; repeat the logged-out
  URL check of gate 5 at publication. The build-35 draft release stays as is.
- Owner decision, September 17: the repository stays private until the reviewer
  password is rotated (after App Review closes) and the personal metadata in
  history is cleaned up.
- Removed the live App Review server password from `README.md`,
  `APPLE-TESTING.md`, and the submission pack. The authoritative copy is the
  `reviewer-password` key of the `romm-review-secrets` Kubernetes Secret. **The
  password is still in Git history** (commits from September 16–17). Rotate it
  before the repository becomes public — but only after App Review closes,
  because the review notes in App Store Connect carry the current value and a
  rotation invalidates them. Rotating makes the historical copy harmless without
  rewriting history.
- Removed the maintainer's phone number from `release-workflow.md` and
  `current-status.md` (also still in history; the personal-metadata review in
  gate 1 covers it).
- Re-ran gitleaks over all 137 commits: the only findings were that password and
  the synthetic `channel3_test_undeclared` key at its pre-rename
  `Packages/Romm5Shared/...` path. The allowlist now covers both paths and both
  names (`romm5_`/`channel3_`) of the synthetic key; the password is deliberately not allowlisted.
- Re-ran `Scripts/check-public-source-pins.py`: all 26 pins are anonymously
  reachable.
- The README now carries complete local build instructions (Xcode and command
  line, cores, tests, real-device runs, and signing for contributors).
