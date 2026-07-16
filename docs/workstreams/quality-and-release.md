# Quality and release workstream

## Mission

Build the automated and physical-device evidence required to ship a secure, accessible, performant emulator client.

## Owns

- CI build/test matrix for iOS and tvOS.
- Unit, contract, integration, UI, emulator soak, and fault-test organization.
- Performance budgets and repeatable physical-device checklists.
- Accessibility, privacy, telemetry, attribution, legal, and App Review gates.
- Release candidate and regression procedures against RomM 5.0.0 and supported 5.x patches.

## Start-now tasks

1. Stand up CI lanes for package tests and both platform targets as scaffolding lands.
2. Create test-data policy and public-domain/homebrew ROM inventory rules.
3. Turn every workstream completion gate into a tracked test or manual checklist item.
4. Define baseline Apple devices and controller hardware for the physical matrix.
5. Start the emulator distribution, privacy, age-rating, and license review checklist early.
6. Treat [`../license.md`](../license.md) as the human-reviewed third-party ledger; require exact revisions, hashes, obligations, notices, source offers, and signed-archive evidence before changing any row to Approved.

## Cross-workstream acceptance

- Contract drift and secret leakage fail CI.
- A 10,000-ROM fixture meets library memory and responsiveness budgets.
- Transfer/extraction fault suites prove bounded memory and safe cleanup.
- tvOS tests verify that Play is the only acquisition entry point and temporary ROM artifacts are removed.
- Emulator soak tests cover audio, input, thermal behavior, interruptions, and repeated teardown.
- Save fault tests demonstrate atomicity, conflict preservation, and truthful durability state.

## Completion gate

- CI and the physical-device matrix pass for both platforms.
- Security, accessibility, performance, attribution, privacy, and App Review checklists have named evidence; every shipping dependency in [`../license.md`](../license.md) is Approved for the exact release closure.
- No known release-blocking crash, save-loss, credential leak, or license obligation remains.
