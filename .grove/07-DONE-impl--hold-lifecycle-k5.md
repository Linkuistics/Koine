# hold-lifecycle-k5

## Goal

End an open hold as a cancel when the user revokes the grant that started it.
Add provider framework minor 2 with the host feature
`grant-bound-lifetimes-v1`, as `held-interactions-k3` designs it. Add L, G and
N tests.

## Context

- The section "Grant-bound lifetimes" of `docs/specs/machine.md` and the
  section "The grant binding" of `docs/specs/app-input.md` are the contract.
  `docs/adr/providers-own-interaction-lifecycles.md` records the placement.
- The framework feature `additional-capabilities-v1` is the precedent for a new
  minor version. See `docs/verification/binary-compatibility.md`,
  `Tests/KoineServerTests/AdditionalCapabilityTests.swift` and
  `Fixtures/FixtureProvider`.
- `Sources/KoineCore/Authority.swift` commits a revocation, and
  `Sources/KoineCore/ProviderContribution.swift` builds each
  `ResolutionRequest`. `Sources/KoineProviderLoader/ProviderLoader.swift`
  holds the framework minor and the minimum minor of each feature.

## Done when

- `ResolutionRequest.grantScope` carries a random scope for each grant in each
  run, and an empty scope for a principal without a grant. The authority
  boundary draws the scope in the critical section of the admission check. A
  revocation reads it in the critical section of its commit.
- After a revocation commits, the host calls `Provider.grantEnded(_:)` once on
  each started provider with the scope. Its default does nothing.
- The host advertises framework minor 2 and `grant-bound-lifetimes-v1`. The
  loader maps that feature to minimum minor 2. The input manifest names
  minimum minor 2 and requires the feature.
- The input provider records the scope of each hold. On the notice, it ends
  the open hold of that scope with `GRANT_REVOKED`. A Start of an ended scope
  sends nothing and reports `ENDED`.
- L tests cover the revocation end and the ended scopes. They cover both
  orders of a notice and a Start. A notice first makes the Start report
  `ENDED` and send nothing. A Start first opens the hold, and the notice then
  ends it as a cancel. G tests with the fixture provider show that a
  revocation and an orderly stop reach a provider. They also show that a grant
  scope is no grant identifier. One G test revokes the grant at the
  `.admitted` point of a request, with the bench of `RevocationOrderingTests`.
  The provider then receives the notice with the scope of that request. N tests
  run on independently built binaries. An old host refuses a provider that
  needs minor 2, and a new host runs a provider of minor 1 unchanged.
- `swift test` passes.
- These documents describe the served state: the section "Grant-bound
  lifetimes" and the framework interface table of `docs/specs/machine.md`,
  the section "The grant binding" of `docs/specs/app-input.md`, and
  `docs/verification/binary-compatibility.md`. So do the row "Interruption and
  cleanup" and the section "Compatibility and delivery" of
  `docs/specs/workflow-providers.md`, and the section "Provider framework" of
  `README.md`.

## Notes

- Cleanup after a revocation ends only the effects of the hold that Koine
  admitted. It admits no new client action under the revoked grant.
- The desktop, workspace and menus bundles stay unchanged. They must keep
  loading on the new host.
- `held-interactions-k9` placed the draw of the scope inside the boundary,
  after the design review. A Start in flight at a revocation can still open
  its hold before the notice, as the baseline allows. Its running log gives the
  reasons.

## Decisions (running log)

- **Every successful admission check of a grant draws its scope.** The draw
  is in `Authority.admit`, in one critical section with the whole check.
  Preflight, dispatch and read checks all use it, so preflight already gives
  a grant its scope. A refused check draws nothing. A principal without a
  grant gets an empty scope.
- **A revocation returns the scope once.** `Authority.revoke` removes the
  scope in the critical section of its commit. So a repeated revocation of
  the same grant sends no second notice.
- **The revoke action awaits the notices.** After the commit, it calls
  `grantEnded(_:)` on each started provider in turn, as outstanding
  lifecycle work that a stop waits for. So the revocation response arrives
  after each provider has ended its interactions.
- **A Start of an ended scope takes a serial.** It records the new hold as
  ended with `GRANT_REVOKED` and the cleanup `SENT`, because the end has no
  event to post. A later call on that reference reports the end.
- **The fixture shows the notice through fields and a file.** The build
  `FIXTURE_GRANT_BOUND` serves the request scope and the ended scopes. It
  appends each lifecycle call to a file that a test names, so a test sees
  the orderly stop after the host is gone.
- **Minor 2 makes every provider built against it need 1.2.** `grantEnded`
  is a protocol requirement with a default, so each conformance compiled
  against 1.2 binds its descriptor. The pair "built against the newer
  framework and declaring 1.0, old host" is now refused by the dynamic
  loader, and the pairs expect that. The desktop, workspace and menus
  manifests stay unchanged, as this task file says. An older host refuses
  their bundles of this tree at `dlopen`, before any code runs. The
  binary-compatibility record states this limit.
- **The N seam pairs a provider of minor 1 with the new host.** It is the
  fixture with additional capabilities, compiled against the framework 1.1
  of the released Koine 0.7.0. The old host of minor 1 is the 0.7.0 host.
- **No adversarial review leaf follows this one.** The framework change is
  hard to reverse, but `held-interactions-k8` reviewed its design, and
  `held-interactions-k9` integrated the findings. The implementation follows
  that design. Independently built pairs check both directions, and a source
  citation in `ProviderFactory.swift` states the rule of library evolution.
  Acceptance comes next.
- **The input pairs of the compatibility driver stay with acceptance.** They
  still pin input 1.0.0, so five of their checks fail. The binary-compatibility
  record names this, and `held-interactions-acceptance-k6` owns the pairs.
