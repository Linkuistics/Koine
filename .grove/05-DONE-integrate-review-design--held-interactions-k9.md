# held-interactions-k9

**Integrates:** held-interactions-k8

## Goal

Triage the committed findings of `held-interactions-k8` against the design of
`held-interactions-k3`. Apply the findings that meet the agreed acceptance or
material-risk bar, so implementation can consume a coherent design.

## Context

- Read the findings in the review's own commit, found by its stable handle.
  The root brief and the Dia and cleanup requirements are the contract.
- The review names the design artifacts, probe evidence and existing host and
  provider source needed to derive or reject each finding. Read those sources
  rather than treating the review's conclusions as requirements.
- `input-holds-k4` and `hold-lifecycle-k5` consume this design next.

## Done when

- Each finding is verified and classified as an unclear contract, a real
  issue, a visible trade-off or noise raised for want of context. The task's
  running log records the evidence and disposition.
- Repairs reconcile the affected spec, schema descriptions and examples,
  authority and trace rows, glossary and ADR set where needed. Any changed
  verification duties retain an owner in the existing implementation and
  acceptance leaves.
- The affected existing design checks pass. No implementation or native
  acceptance pass is claimed from a design-only check.
- Substantial redesign is routed through a producer step only if it meets
  Grove's acceptance and material-risk threshold. Optional polish adds no
  obligation.

## Notes

- This is a sibling under the root because it repairs the same artifact and
  shares that brief. Its immediate position keeps implementation from moving
  the evidence before triage.
- A native walk on Antony's Mac still requires his schedule and approval of
  the exact actions. The design can be triaged without running one.

## Decisions (running log)

- **R1 is a real issue in two parts, and the design repairs both.** The
  source shows the order of the review. `Authority.check` releases the
  boundary lock before `ProviderContribution` builds the request. Then
  `ProviderLifecycle.resolve` starts the task of the provider. So an admitted
  Start can reach the input provider before the notice. The baseline in
  "Mutation preflight and revocation" lets such an action finish. So the defect
  is the promise that the action opens no interaction, not the order itself.
  Both orders still end the hold. The ended scopes stop a later Start, and the
  notice ends an earlier hold as a cancel.
- **The second part of R1 is a race.** The spec draws the scope at the first
  request of a grant, and it does not say where. A draw outside the boundary
  can follow a revocation that already looked for the scope. Then no notice
  comes, and the hold lasts until the inactivity bound. The repair draws the
  scope in the critical section of the admission check. The revocation reads
  it in the critical section of its commit. `machine.md` and `app-input.md`
  now state both orders. `hold-lifecycle-k5` gains an L case for each order.
  It also gains a G case that revokes at the `.admitted` point, with the bench
  of `RevocationOrderingTests`.
- **R2 is a real issue that does not break the happy path, so the design
  accepts it visibly.** The source shows it. A chord ends with the release
  of each of its modifiers, and its key events carry only its own flags. The
  probe shows that Zed commits on an event without the Control flag (walk 4).
  A Space switch posts Control up at the HID event tap, so it can clear a
  session hold of Control. No step of the walk sends a chord or a Space switch.
  The receipts still state only what Koine sent.
- **R2 becomes an issue.** The root brief files each review finding that does
  not break the happy path as an issue. The alternative ends the hold before a
  conflicting post. It adds a test to two released operations and a new end
  reason, so it waits for that issue. The spec states the limit, and
  `input-holds-k4` puts it in the client guide. `release-0-9-0-k7` files the
  issue.
- **R3 is a contract that contradicts itself, and the design repairs it.**
  Step 1 of a call on an open hold reads the consent before step 2 resolves
  the hold reference. So a call without consent cannot learn a stored end. But
  "How Koine ends a hold" promises that a later call reports it. A stored end
  needs no native access. The repair resolves the hold reference first, and the
  consent then gates only the effects on an open hold. The host still refuses
  a request without `input:control` before dispatch.
- **R3 adds tests to `input-holds-k4`.** L cases cover a stored end and an
  earlier-run reference without consent. A G safety case calls an earlier-run
  reference, which posts nothing on any host. On a host without consent, it
  proves the new order on the real bundle.
- **R4 is an unclear contract, and the design repairs it.** The algorithm of a
  call never compares the time with the deadline. So a call that runs after the
  deadline, before the timer, renews or commits the hold. The pure logic takes
  a time with each event, so the rule costs one comparison. A new step after
  the target step ends the hold with `INACTIVE` at or after the deadline. The
  clock counts sleep and never runs backwards. `input-holds-k4` gains the
  boundary case and a late call before the timer event.
- **R5 is a contract stated wrongly, and the design repairs it.** A call can
  find an ended target, the deadline or a change of the front app. Then Koine
  ends the hold and posts its cleanup. But the schema and the failure table
  say that Koine sent nothing for `ENDED`. The repair says that `ENDED` sends no
  event of the call, and that an end the call finds sends its cleanup. It adds
  no outcome, because `end.cleanup` already states the cleanup. The schema, the
  failure table, the field descriptions and the examples now agree.
  `input-holds-k4` gains an L case for an end that a call finds.
- **R6 is a real gap in agreed acceptance, and the design repairs it.** The
  requirements ask for native cleanup on each of the four ends for Dia. The
  agreed V seam reads the session keyboard state after each end. The design
  ran V on the process route alone, where that state never changes. So that
  reading proves nothing about the release at the HID event tap. H runs only
  the client's two ends in Dia.
- **The repair of R6 adds four cases to the existing VM run.** With Zed in
  front, the four ends run again on the session route. The hold witness of the
  probe reads the session keyboard state after each end. At the change of the
  front app, the key witness may record only the release of Control. The root
  brief's V seam states that witness. `held-interactions-acceptance-k6` owns
  the cases. The repair adds no seam and no host walk.
- **The decision records stay as they are.** No repair changes a decision that
  a record holds. The draw of the scope inside the boundary has no safe
  alternative, so it is a rule of the spec, not a record. The review reached
  the same view of the set.
- **The design checks pass on the repaired design.**
  `task design:app-input-check` passes on the input 1.1.0 schema and examples,
  and it rejects 17 mutated subjects. `task design:app-menus-check` composes
  that schema with menus, and it passes too. These checks test the design
  alone. They claim no implementation pass and no native pass.
- **One link failure comes from earlier work.** `task check:docs` reports one
  broken link, in
  `docs/verification/settings-activation/ORDERING-PROVENANCE-RESULTS.md`. The
  link already failed at the parent commit, because `finish-k10` removed its
  `.grove` target. A control file with a bad anchor failed the check, and a new
  anchor of this leaf passed it.
