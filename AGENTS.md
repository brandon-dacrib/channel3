# Repository completion rule

After every fix, do not stop at a local code change. Unless the user explicitly
opts out, complete this release loop:

1. Update the relevant documentation, including `docs/current-status.md` for a
   material prototype change.
2. Add or update regression coverage and run the proportional test/build suite.
3. Run `bash Scripts/bump-build-number.sh` to increment the build number
   everywhere. Leave `MARKETING_VERSION` alone (1.0.1 since build 58, after 1.0
   was approved and closed to new builds): changing it is the maintainer's
   decision at a release, and costs a fresh Beta App Review before external
   testers get the build.
4. Commit the complete, reviewed change and push it to the current upstream branch.
5. Archive and upload the new tvOS build to **internal TestFlight**, then record
   the result in `docs/current-status.md` and push that release-record commit.

Follow `docs/release-workflow.md`. External TestFlight and App Store distribution
remain prohibited until the release gates explicitly clear them.
