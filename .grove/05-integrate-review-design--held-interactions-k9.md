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
