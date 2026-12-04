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

## Decisions (running log)

- **The route goes to Antony.** On 2026-12-04, the probe found that Dia reads
  the session keyboard state for its recent-tab list, so route A cannot hold
  Control in Dia. The brief gives this choice to Antony. The session asked him
  to choose from three routes. Option 1, recommended, is two routes that the
  client names at Start. The process route is route A for every event. The
  session route posts only the press and the release of each held modifier at
  the HID event tap. Every chord still goes by route A. Option 2 is the
  session route for every hold. Option 3 is route A alone, without Dia. The
  session also asked whether a short walk in Dia should prove the steps of
  option 1 by route A before the spec. The answer is pending, and the drafts
  below assume option 1.
- **The framework carries only the grant binding.** The input provider sees
  three of the four ends itself. It watches the front app, it runs the
  inactivity timer, and `Provider.stop()` reaches it on an orderly quit. It
  cannot see a revocation. So framework minor 2 adds two things, with the
  required feature `grant-bound-lifetimes-v1`. Each `ResolutionRequest` carries
  an opaque scope for the grant that admitted it. A new `Provider` requirement,
  `grantEnded(_:)`, has a default that does nothing, so old providers keep
  working. The host calls it once for each started provider after the store
  commits a revocation.
- **The lifecycle logic lives in the input provider.** It is a source module
  that the menus provider can later compile under its own module name for
  context menus. The framework keeps no lifecycle logic, because its interface
  is a permanent promise. The cleanup of each provider is also its own: a
  cancel chord for input, and a native dismissal for menus.
- **The inactivity bound is 10 seconds from the last call on the hold.** Start,
  Step and a new operation, Renew, each renew it. Renew sends nothing. A client
  whose user reads the list without a step calls Renew. So the bound measures
  whether the client is alive, which is what the requirement asks of it. With
  the session route, a short bound limits how long a lost client leaves Control
  down for the whole session.
- **Koine keeps at most one open hold.** A second Start gives `HOLD_OPEN` and
  sends nothing. Two holds of one modifier would release each other, and the
  session keyboard state has one Control. Several holds can be an issue later.
- **A hold has six ends.** Confirm and Cancel come from the client. Koine ends
  a hold as a cancel on `FRONT_APP_CHANGED`, `INACTIVE`, `GRANT_REVOKED` and
  `KOINE_STOPPED`. The design adds `TARGET_ENDED`: when the target process
  ends, Koine sends no chord, and it releases a modifier that it holds in the
  session.
- **Each end records its cleanup as `SENT` or `UNCONFIRMED`.** `SENT` says that
  Koine posted every event of the end. `UNCONFIRMED` says that it could not, or
  that it cannot know. A hold reference names the run of Koine that issued it.
  After a restart, a call with an older reference reports `KOINE_STOPPED` with
  `UNCONFIRMED`, because Koine cannot tell an orderly stop from a crash.
- **A hold reference is a bearer reference under `input:control`.** Any client
  with `input:control` that holds it can act on the hold, as with a target
  reference. The hold records the scope of its grant only to end it on a
  revocation. So a client with a new grant can learn that a hold ended with
  `GRANT_REVOKED`.
- **Each operation and each end of a hold runs in one turn of the main
  thread.** So an end never interleaves with the events of an operation. If
  the notice of a grant arrives before Start opens its hold, Start sends
  nothing and reports `ENDED` with `GRANT_REVOKED`.
- **Two routes, and a walk in Dia first.** On 2026-12-05, Antony accepted both
  recommendations in one reply:

  <!-- tc: off because these are the human's words, quoted verbatim -->

  > I agree with your recommendations

  <!-- tc: on -->

  So a client names the route of each hold at Start. The process route sends
  every event of the hold into the target alone. The session route posts the
  press and the release of each held modifier at the HID event tap. Every
  chord still goes into the target alone. A session hold needs the target in
  front, and it ends when the target loses the front.

  A short walk in Dia proves the steps of the session route by route A before
  the spec is final. Antony sets its time. This route is an agreement point,
  so the session asked Antony to describe it in his own words. His reply gave
  no description.
- **The versions.** The application is 0.9.0. The input provider is release
  1.1.0 with schema 1.1.0. Its manifest names framework major 1 with minimum
  minor 2. It requires `additional-capabilities-v1`,
  `grant-bound-lifetimes-v1` and `input-disclosures-v1`. The provider
  framework is minor 2. Desktop and workspace stay at 1.0.2, and menus stays
  at 1.0.0.
- **The disclosure feature is `input-disclosures-v1`.** Koine 0.7.0 needed no
  input feature, because every earlier host kept the input slot reserved. The
  host advertises the new feature only with the `input:control` text of Koine
  0.9.0. The final text is in `docs/specs/machine.md`.
- **The requirements rows agree with the design.** The session compared the Dia
  row of the inventory, "Scenario: Dia recent-tab interaction", "Requirement:
  bound abandoned interactions and clean up owned effects" and the Dia and
  cleanup cases of "Test seams and acceptance". Each row already allows the
  release of a modifier that Koine holds to reach a newly active app, and
  nothing more. Each row leaves the bound and its renewal to the design. So no
  row changes.
- **The decision records.** `desktop-automation-uses-public-accessibility` now
  covers the two routes of a hold and Antony's choice. A new record,
  `providers-own-interaction-lifecycles`, records the grant binding and the
  rejected host registry. The placement meets the bar for a record, because
  the interface of the framework is a permanent promise.
- **The leaves change.** `input-holds-k4` now serves every end that the input
  provider sees itself. Those ends are a change of the front app, the
  inactivity bound, an ended target and an orderly stop. `hold-lifecycle-k5` now holds framework
  minor 2 and the revocation end alone. The framework part stays second,
  because the provider sees the other ends without it. Each leaf names the
  documents that it brings to the served state. Those are the spec, the
  schemas, the machine contract, the workflow rows, `README.md`,
  `docs/client-guide.md` and `docs/verification/binary-compatibility.md`.
- **The design gets an adversarial review.** The design adds a permanent
  member to the framework interface and a hold that reaches the whole session.
  Context menus will build on its lifecycle. So it is a load-bearing artifact,
  and a `review-design` leaf goes before `input-holds-k4`.
- **The walk in Dia proves the session route.** On 2026-12-05, Antony set the
  time with "now", and the walks ran from 00:50. On the session route, Dia
  showed its list, moved the highlight and committed on the release. Escape
  before the release kept the tab. Antony answered "yes" after each of these
  two walks. During the third walk, the key witness came to the front, and it
  received only the release of Control. Dia still switched tabs. Antony:

  <!-- tc: off because these are the human's words, quoted verbatim -->

  > the tab switched when the key witness came to the front

  <!-- tc: on -->

  So Dia commits the highlighted tab itself when it loses the front. That
  commit is a reaction of the app, before Koine learns of the change. The
  design keeps the cancel chord on a change of the front app, because Zed
  keeps its switcher open in the background. The spec states Dia's commit as a
  limit. `docs/verification/hold-probe.md` holds the record.
