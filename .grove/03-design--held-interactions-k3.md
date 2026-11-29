# held-interactions-k3

## Goal

Design held interactions for Koine 0.9.0 from the evidence of `hold-probe-k2`.
Cover the four hold operations, the lifecycle and its place, the disclosure
and the versions. Write the design into the durable documents that the root
brief's "Docs" item names.

## Context

- The verification record of `hold-probe-k2` holds the evidence of the probe.
- `docs/specs/app-input.md` is the input surface of Koine 0.7.0. Its design
  schema is `docs/design/input-schema.graphql`, with
  `docs/design/input-operations.graphql`, and `task design:app-input-check`
  checks both.
- `docs/specs/app-menus.md` designs menus 1.0.0 and its held item references.
  Context menus will reuse the lifecycle that this leaf places.
- `ProviderAPI/Sources/KoineProviderAPI` is the provider framework. A
  resolution request carries no grant, and the host tells a provider nothing
  about a revocation. An orderly quit reaches each provider through
  `Provider.stop()`.
- The framework feature `additional-capabilities-v1` is the precedent for a
  new minor version. See `docs/verification/binary-compatibility.md`,
  `Tests/KoineServerTests/AdditionalCapabilityTests.swift` and
  `Fixtures/FixtureProvider`.
- `Sources/KoineCore/CapabilityDisclosures.swift` holds the served disclosure
  texts, and `Sources/KoineCore/Composition.swift` names the features of the
  host. `Sources/KoineCore/Grants.swift` holds the grants and their
  revocation.

## Done when

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test run of a task -->
- The design schema and its example operations cover Start, Step, Confirm and
  Cancel, the hold reference, the receipts and the end reasons. A Taskfile
  task checks them.
- Each operation states its authority, its receipt and its failures. A later
  call on an ended hold reports the end and its reason. An unconfirmed cleanup
  has its own outcome.
- The design chooses the inactivity bound and how a client renews a hold. The
  descriptions state the bound.
- The design states how Koine learns of each of the four ends, and how each
  ends a hold as a cancel. The front case applies only after the target is the
  front app.
- The design chooses where the lifecycle lives, so that context menus can reuse
  it. If it lives in the provider framework, the design states the new minor
  version and its required feature. It also states how the host binds each
  interaction to its grant.
- The disclosure text for holds is final. So is the host feature that makes
  released hosts refuse the new input bundle.
- The design states the recovery after a crash of Koine. A restart replays
  nothing.
- The input contract, the authority rows and the trace rows "Dia" and
  "Interruption and cleanup" describe the design. The leaf compares the
  requirements rows with it, and it changes any row that disagrees.
- The glossary names the new concepts.
  `desktop-automation-uses-public-accessibility` covers holds on the posting
  route. The leaf reworks any other decision record that the design changes.
- This task file records the version numbers of the application, the input
  provider and any framework change.
- The leaf names the documents that each implementation leaf brings to the
  served state, the README and the client guide among them.
- If the design changes the order or the content of the leaves after this one,
  the leaf updates them. For example, it can put the framework part first.
- The leaf decides whether its design needs an adversarial review, and it cuts
  the review leaf if so.

## Notes

- If the probe found that Dia does not follow its events, the probe leaf asked
  Antony to choose the route. Follow his choice in its running log.
- Antony's rules: everything available, covered by capabilities, and Koine
  refuses only its own process. Koine does not refuse a hold on a target in the
  background.
- Out of scope: declared client presentation, held keys other than modifiers,
  pointer buttons, the typing of text and context menus.
