# Foundation and API workstream

Implemented server-origin discovery behavior and its DNS/TLS rationale are recorded in
[`../server-discovery.md`](../server-discovery.md).

## Mission

Create the two-target Swift foundation and the stable contracts every other workstream can build against.

## Owns

- Xcode workspace/project structure and iOS/tvOS targets.
- `Channel3Domain` entities, repository protocols, common errors, and capability types.
- The pinned RomM 5 OpenAPI fixture, generated client, transport, and DTO mapping boundary.
- Shared dependency injection, logging, clocks, identifiers, and file-system abstractions.
- Package-level build and contract-test infrastructure.

## Does not own

- Feature UI, emulator implementation, controller mapping, save policy, or product pricing.
- Handwritten copies of API DTOs where generated types are appropriate.

## Start-now tasks

1. Export and pin `/openapi.json` from a clean RomM 5.0.0 server.
2. Record ADRs for the platform baseline, package boundaries, API generation, and dependency injection.
3. Scaffold both app targets and empty shared packages after the feasibility gate permits production setup.
4. Define a redacted transport error model and fixture-backed DTO mapping tests.
5. Publish minimal repository protocols required by auth and library work; avoid speculative all-purpose abstractions.

## Interfaces to publish

- `ServerOrigin`, `AuthenticatedSession`, `CapabilitySet`, and stable entity identifiers.
- API transport with bearer injection, cancellation, typed errors, and streaming response support.
- Repository protocols for heartbeat, platforms, ROMs, collections, and user properties.
- Test factories for deterministic clocks, UUIDs, networking, and file systems.

## Completion gate

- iOS and tvOS targets build in CI.
- Generated client output is reproducible and checked for contract drift.
- Heartbeat, platform, ROM, collection, and error fixtures decode into stable domain values.
- No secret-bearing headers or payloads appear in logs or test snapshots.
