# hold-lifecycle-k5

## Goal

End an open hold as a cancel in three more cases. The inactivity bound passes,
the user revokes the grant, or Koine quits in an orderly way. Use the place
that `held-interactions-k3` chose for the lifecycle. Add L, G and N tests.

## Context

- The design leaf `held-interactions-k3` fixes the bound, the renewal and the
  place of the lifecycle.
- The framework feature `additional-capabilities-v1` is the precedent for a new
  minor version. See `docs/verification/binary-compatibility.md`,
  `Tests/KoineServerTests/AdditionalCapabilityTests.swift` and
  `Fixtures/FixtureProvider`.
- `Sources/KoineCore/Grants.swift` holds the grants and their live revocation.
  `Sources/KoineCore/ProviderLifecycle.swift` stops the providers.

## Done when

- Each of the three cases ends an open hold as a cancel. A later call reports
  the end and its reason.
- A client renews a hold as the design states. Without a client call, the
  bound ends the hold.
- If the lifecycle lives in the framework, the new minor version and its
  feature exist. The host binds each interaction to its grant, and old
  providers keep their behaviour.
- L tests cover the three cases with a test clock. G tests cover the
  revocation and the orderly stop, with a fixture provider if the framework
  owns the lifecycle. N tests cover any framework change on independently built
  binaries.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- The inactivity bound covers a client crash or disconnect that Koine cannot
  observe. So no hold stays open past the bound after its client stops calling.
- Cleanup after a revocation ends only the effects of the hold that Koine
  admitted. It admits no new client action under the revoked grant.
