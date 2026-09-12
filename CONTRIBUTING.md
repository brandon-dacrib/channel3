# Contributing to romm5

romm5 is an independent RomM client and an experimental tvOS emulator frontend.
The iOS/iPadOS target is currently a shell. Start with README.md and
docs/current-status.md for supported behavior and qualification limits.

## Development

Clone with `git clone --recurse-submodules`. Install Xcode and its tvOS SDK,
the Apple TV Simulator runtime, and XcodeGen for the generated iOS project.
Run `swift test --package-path Packages/Romm5Shared` for shared logic and
`bash Scripts/ci-build.sh` for the full Apple build/test workflow.
Core builds clean their vendor source trees: use a disposable checkout and
preserve any local core work in a patch before invoking them.

Keep changes focused and include regression coverage for behavior changes.
Update relevant documentation and the status record. Add Swift app files to the
tvOS Xcode project; edit `project-ios.yml` and regenerate for iOS. See
docs/release-workflow.md for the maintainer's signing, build-number, and internal
TestFlight process. Contributors do not need distribution credentials.

## Content and licenses

Contribute only work you have the right to share under the existing applicable
license. Application code is AGPL-3.0-only; vendor code retains its own terms.
Identify copied code, its source and license, and preserve notices. Do not submit
ROMs, BIOS/firmware, keys, private server data, or copyrighted game screenshots.
Use synthetic test fixtures or clearly licensed homebrew with provenance.

Do not edit submodule pins without updating their manifests, build assertions,
notice inventory, and qualification evidence. Do not add runtime core downloads.
External TestFlight and App Store distribution require the recorded release gates.

## Reports

Include the app build, Apple device/OS, RomM version, and reproducible steps.
Redact server addresses, tokens, usernames, game content, and personal information.
For vulnerabilities follow SECURITY.md instead of posting exploitable details in
a public issue. Keep discussion constructive and respectful.
