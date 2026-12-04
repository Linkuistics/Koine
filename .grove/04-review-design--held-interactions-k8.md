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
