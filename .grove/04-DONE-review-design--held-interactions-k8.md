# held-interactions-k8

**Reviews:** held-interactions-k3

## Goal

Read the design of held interactions adversarially, in a fresh context, and
report findings. Make no fixes.

## Context

- The artifact is the commit of `held-interactions-k3`. It changes these
  documents:
  - The section "Holds" of `docs/specs/app-input.md`.
  - `docs/design/input-schema.graphql` and
    `docs/design/input-operations.graphql`. The task
    `task design:app-input-check` checks both.
  - The sections "Grant-bound lifetimes" and "Capability disclosures" of
    `docs/specs/machine.md`.
  - The authority and trace rows of `docs/specs/workflow-providers.md`.
  - The hold terms of `CONTEXT.md`.
  - `docs/adr/desktop-automation-uses-public-accessibility.md` and
    `docs/adr/providers-own-interaction-lifecycles.md`.
- The contract is the root brief, `.grove/_BRIEF.md`, with its "Done when"
  items and its agreed test seams. The requirements are the Dia rows and the
  cleanup requirement of `docs/requirements/modaliser-workflows.md`, which the
  brief names.
- The evidence is `docs/verification/hold-probe.md`, with the VM walks in Zed
  and the host walks in Dia.
- The provider framework is `ProviderAPI/Sources/KoineProviderAPI`. The host
  builds each request in `Sources/KoineCore/ProviderContribution.swift`, and
  it commits a revocation in `Sources/KoineCore/Authority.swift`.

## Done when

- The review reports findings against the contract and the requirements, each
  with its evidence and its consequence. It makes no fix.
- It reads at least these questions:
  - Does the session route state and limit its reach well enough? The cases
    include the race of the press, the keys and clicks of the user, and a
    crash. They also include an app that reacts to its own loss of the front.
  - Is the addition to the framework the smallest one that is safe? The cases
    include binary compatibility under library evolution and a request in
    flight during a revocation. They also include a principal without a grant.
  - Does the lifecycle cover every end, in the right order of checks? The
    cases include the bound and its renewal, one open hold and the bearer hold
    reference. They also include a restart and the limit of 256 ends.
  - Does the final `input:control` disclosure tell the user what a hold can
    do? Can a user act on its recovery?
  - Are the decision records a minimum coherent set?
  - Are the test seams at the right height and count?
- If a finding is worth acting on, the review cuts an
  `integrate-review-design` leaf, as the spine directs.

## Notes

- The review is inspection-only. It runs no test, build or host walk.
- A host walk in Dia needs Antony's schedule and his approval of each action.

## Findings

The reviewed artifact is `43abe12a73c8aac0de924d6419bf2bbd1e354b11`, the
commit of `held-interactions-k3`. These findings concern the proposed contract,
not a claim that holds are implemented. High means a lifecycle or effect-ownership
guarantee can fail. Medium means a required result or its verification is missing
or contradictory. The integration must verify and classify each finding.

### R1 — A revocation notice does not order an in-flight Start (high)

**Evidence.** `docs/specs/machine.md:547` puts `grantEnded(_:)` after the
revocation commit, and relies on the provider's ended scopes to prevent an
in-flight action from opening an interaction. `docs/specs/app-input.md:398`
checks that set at Start. But the existing admission boundary releases its
lock before provider resolution: `Sources/KoineCore/Authority.swift:279`,
`Sources/KoineCore/Engine.swift:514`, and
`Sources/KoineCore/ProviderContribution.swift:154`. The provider lifecycle
starts an asynchronous resolution task (`Sources/KoineCore/ProviderLifecycle.swift:76`).
The proposed callback has no ordering contract against that task or the main
thread on which Start posts.

**Counterexample and consequence.** Admit Start, suspend it before provider
resolution, commit revocation, then resume Start before the asynchronous notice
reaches input. Its scope is absent from the ended set, so it opens and posts a
hold after revocation. The later notice cancels it, but cannot undo the opening
chord. Main-thread serialization prevents interleaved posts; it does not make
the notice arrive first. The extension's promise that such an action opens no
new interaction is therefore unsupported. This also matters when the scope is
first allocated: its allocation and withdrawal must not race.

**Smallest useful correction.** Specify the ordering or shared revocation state
that makes interaction admission and revocation agree, including scope allocation
and already-admitted requests. Retain the baseline allowance for an action already
underway deliberately, rather than treating callback delivery as synchronous.
Add a controlled fixture-provider ordering case on each side of that boundary;
merely observing one callback does not establish the property.

### R2 — Ordinary input operations can release an open hold (high)

**Evidence.** `docs/specs/app-input.md:159` makes a normal chord release each
of its modifiers. The five hold operations leave those held modifiers down
(`docs/specs/app-input.md:341`), and Start rejects only a second hold
(`docs/specs/app-input.md:397`). No conflict rule connects the hold with
`inputSendKeystroke` or `inputSwitchSpace`. Their existing schema definitions
remain unchanged (`docs/specs/app-input.md:755`).

**Counterexample and consequence.** Start a process hold of Control in Zed,
then send an ordinary Control chord to the same target. That chord sends a
Control-up while the server still records the hold as open. The probe establishes
that Zed commits on that release (`docs/verification/hold-probe.md`, "Zed's
source"). On the session route, a Space switch posts its own Control-up at the
HID event tap, so it can clear the session hold. One open hold prevents two
holds from releasing each other, but does not cover these other writers. The
client can receive neither an end nor an unconfirmed cleanup for the interruption.

**Smallest useful correction.** Define how these operations interact with an
open hold, for each route and affected target/modifier set. The policy must
preserve the promised hold or end it visibly before the conflicting posts.
Cover that policy through the existing pure-logic seam. This finding concerns
Koine's own posts; the documented interference from a user's real keys remains
a separate accepted limit.

### R3 — Native consent gates the record of an ended hold (medium)

**Evidence.** The first step of every later hold call checks Accessibility
consent and posting access, before resolving the hold reference
(`docs/specs/app-input.md:414`). An automatic end can record `UNCONFIRMED`
because posting access is absent (`docs/specs/app-input.md:463`). The root
brief and `docs/specs/app-input.md:473` require a later call to report the end,
its reason and its cleanup.

**Counterexample and consequence.** A hold ends while native consent is
unavailable, so its retained record contains an unconfirmed cleanup. A client
with valid input control then calls Renew or Cancel to learn the end. It gets
`os-permission` at step 1 and cannot obtain that record or its recovery result.
The same problem affects an older-run reference after a restart without consent.
Reporting stored state requires no post or native target access.

**Smallest useful correction.** Resolve and report an already-ended hold before
the native checks needed for an open hold's effects. Keep capability admission
intact. Cover retained ends and older-run references with native consent absent,
through plain-value tests and a safe GraphQL refusal/result case.

### R4 — A late call can renew or confirm a hold past its bound (medium)

**Evidence.** `docs/specs/app-input.md:447` assigns expiry to a main-thread
timer. The ordered algorithm for an open-hold call
(`docs/specs/app-input.md:414`) checks the target and front app, then posts;
it never compares the current time with the hold's deadline. Step and Renew
then renew it (`docs/specs/app-input.md:431`). The promised bound is 10 seconds
after the last successful Start, Step or Renew (`docs/specs/app-input.md:477`).

**Counterexample and consequence.** Start at time 0. The main thread is delayed,
and a queued Renew runs at time 11 before the timer callback. The specified
algorithm renews the hold instead of ending it as `INACTIVE`. Confirm in the
same position commits a choice after the hold should have cancelled. A queued
timer is an expiry signal, not evidence that every earlier-expired call was
rejected.

**Smallest useful correction.** Define expiry precedence at each call using a
monotonic clock, before posting or renewal. Include the boundary case and a
late call delivered before the timer notification in the existing L tests.
This does not require a promise that macOS schedules a timer at an exact instant.

### R5 — ENDED incorrectly promises that the call sent nothing (medium)

**Evidence.** The `InputHoldOutcome` description in
`docs/design/input-schema.graphql:196` says that `ENDED` means Koine sent
nothing. The failure table says the same (`docs/specs/app-input.md:733`).
However, when an open-hold call detects front-app loss, it ends the hold and
returns `ENDED` (`docs/specs/app-input.md:423`). That end sends the cancel
chord and release (`docs/specs/app-input.md:446`). An ended target on the
session route also requires a release before returning `ENDED`.

**Consequence.** An idempotent lookup of an earlier end and a call that triggers
cleanup have the same outcome, but only the former sends nothing. In particular,
the probe shows that Escape after Dia loses the front can act on its page after
the chooser closes (`docs/specs/app-input.md:560`). The published receipt must
not deny that possible effect.

**Smallest useful correction.** Distinguish these cases in the receipt contract,
or describe `ENDED` without asserting that the current call posts nothing.
Reconcile the schema, failure table and example-operation comments, and cover
a call-triggered end through the L seam.

### R6 — Automatic session-route cleanup has no native acceptance case (medium)

**Evidence.** `docs/specs/app-input.md:850` limits V to Zed on the process
route. H runs only Confirm and Cancel in Dia on the session route
(`docs/specs/app-input.md:857`). The acceptance leaf
`held-interactions-acceptance-k6` repeats that split. G never posts to a real
app, and L never posts at all. The session-route probe manually sends the
release; it runs no Koine lifecycle code
(`docs/verification/hold-probe.md`, "The session-route walks" and "What the
probe does not claim").

**Consequence.** The candidate can pass all declared checks even if its automatic
ends send session-held modifiers' releases to the PID instead of the HID event
tap, leaving the session modifier down. On the process route, a clear session
state cannot distinguish successful cleanup from that defect. The first consumer
uses the session route, and the cleanup requirement explicitly needs native
behavior, not only generated event plans.

**Smallest useful correction.** Give the existing VM run a bounded session-route
cleanup case with an independent session-state witness, including the automatic
end paths and the permitted release at front-app loss. A witness app can hold
the modifier without Dia or an account. Keep the existing seams and Antony's
scheduled host procedure. This adds route-specific evidence to the existing
run, not another public test interface or an unscheduled host walk.

## Review assessment

The provider-owned lifecycle and the narrow grant notification have distinct
responsibilities. The two affected ADRs describe separate decisions: native
delivery and lifecycle placement. The framework ADR still owns the permanent
binary contract. No merge or additional ADR is justified by this review. The
callback ordering in R1 needs resolution before the new framework contract is
treated as settled. Retaining old request initializers and demonstrating the
old/new binary pairs remain implementation duties, not evidence supplied by this
inspection.

The pure-logic, real-bundle GraphQL, independent-binary and native-witness seams
have concrete substitution needs and useful boundaries. R1 and R6 identify
missing cases within them, rather than a need for more layers. State and posting
stay provider-owned; the public caller need not assemble timers or native adapters.
The choice to permit any input-control bearer of a hold reference, and the limit
of 256 retained ends, are explicit design trade-offs. A reclaimed current-run end
raises `unavailable`; a different-run reference reports an unconfirmed stop.
Neither rule establishes that an application reverted its own actions.

The session route discloses session-wide modifiers, real-key and pointer effects,
the press race, and manual recovery. The recorded Dia focus-loss commit is an
application reaction, not evidence that Koine cleanup committed the tab. It is
stated as a limit, and this review does not require Koine to prevent it. The
grant disclosure states the wider reach for existing grants, and feature gating
keeps old hosts from loading the wider bundle. The local-console principal has
management authority alone (`Sources/KoineCore/Authority.swift:288`), so its empty
scope does not by itself provide a hold-admission path.

| Design criterion | Assessment |
| --- | --- |
| Required behavior and failure cases | Unresolved: R1 through R5 identify concrete counterexamples or contradictory results. |
| Module ownership and shared knowledge | Supported by the provider-owned lifecycle and host-owned authority; modifier ownership across operations is unresolved in R2. |
| Normal and failing callers | The five operations form a complete walk; failing receipt contracts are unresolved in R3 and R5. |
| State, I/O, ordering and time | Explicit native adapter and pure state owner; revocation and expiry ordering are unresolved in R1 and R4. |
| Simplification and its costs | Accepted trade-off: a narrow permanent framework interface costs repeated provider lifecycle code; no measured complexity reduction is claimed. |
| Concrete test seams | Supported boundaries; missing revocation ordering and native session cleanup cases are unresolved in R1 and R6. |
| Change impact and migration | Feature and minimum-minor gating name the affected host/provider boundary; the promised independent binary verification remains pending. |
| Alternatives and reversal condition | Supported by the lifecycle ADR's comparison with a host registry and its third-provider revisit condition. |
| Preserved coverage and verification limits | Existing chord coverage is retained by the plan; new runtime and binary claims remain unverified by this inspection. |

## Inspection evidence and limits

This review read the producer's committed design changes, the root contract,
the relevant Dia and cleanup requirements, the schema and examples, the probe
record and its 5 December host transcript, and the request, admission and provider
lifecycle source. It ran no test, build, lint, format command or native walk,
and changed no production or test code. No runtime or binary-compatibility pass
is claimed.

Graph discovery used Tier 2 verification in project
`Users-antony-Development-AbstractingComputers-Koine.gh-issue-11`, generation
`2026-12-04T13:59:22Z`. Exact symbol reads and both-direction revocation traces
were checked against source; heuristic edges were not treated as proof of calls.
Coverage was checked for the relied-on paths. At that discovery generation,
`docs/` was excluded, so the cited documents were read directly. The reported
gap in the relevant Swift source, `Sources/KoineCore/Engine.swift:302`, was
also read directly. A later task-path check used generation
`2026-12-04T14:04:24Z`; it reported changed or untracked task paths after the
edits and renumbering. Those task bodies were read directly. No claim of
repository-wide graph completeness is made.

## Decisions (running log)

- The review produces findings only. The concrete traces in R1 through R5 and
  the missing native evidence in R6 meet the material-risk or acceptance bar.
  The adjacent integration leaf `held-interactions-k9` will triage them before
  implementation. It shares the root brief, so it needs no new context node
  and no duplicate finding list in its charter.
