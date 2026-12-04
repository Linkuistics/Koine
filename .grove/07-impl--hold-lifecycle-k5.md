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
