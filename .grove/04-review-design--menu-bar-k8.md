# menu-bar-k8

**Reviews:** menu-bar-k3

## Goal

Try to break the design of the menus provider for Koine 0.8.0 before any
implementation. Report findings, not fixes.

## Context

- The artifact is the commit of `menu-bar-k3`. Read its diff against the
  current source.
- The design files are `docs/specs/app-menus.md`,
  `docs/design/menus-schema.graphql` and `docs/design/menus-operations.graphql`.
  `task design:app-menus-check` checks the two design files.
- The leaf also changed the disclosure texts in `docs/specs/machine.md`, the
  menu rows of `docs/specs/workflow-providers.md`, the application-menu
  requirements, `CONTEXT.md`, and two decision records:
  `provider-authority-follows-effects` and
  `desktop-automation-uses-public-accessibility`.
- The views are in `docs/design/app-menus`. Run `task design:app-menus-serve`
  to see them.
- The contract of the design is the "Done when" of the root brief and the
  "Done when" of `menu-bar-k3`. The running logs of `plan-k1` and
  `menu-probe-k2` hold Antony's decisions in his words.
- The evidence is `docs/verification/app-menus-vm.md` and the trees of its
  cited run.

## Done when

- Each doubt below has a finding or a stated reason that it holds.
- Each finding names its location, its consequence and the evidence for it.
- If findings warrant action, an `integrate-review-design` leaf follows this
  one, with this leaf's handle and not its findings.

## Notes

These doubts are specific to this design. Do not limit the review to them.

- **The Apple menu boundary.** Can any path let `menus:control` alone press
  an item that acts on the whole Mac? Consider the alternates and Recent
  Items. Consider an app whose menu bar differs from the probe, and a
  reference that a client builds.
- **The check before a press.** Does the check refuse the replaced Open Recent
  entry of the root brief in every order of reads and presses? Consider two
  clients, repeated reads, an item that moves, and the race before `AXPress`.
- **Item references.** Can a reference press an item that its read did not
  list, or an item of the other press operation?
- **Reads.** Does the whole read fit the engine's 5 s limit, and is a failed
  read the right answer when one menu does not answer? Is the flat list with a
  depth a shape that clients can use?
- **Disclosures.** Do the texts state each reach that the root brief lists?
  Is the decision against a new host feature sound for the `desktop:control`
  addition?
- **Seams.** Can the agreed G safety case of an item with a submenu run
  without GUI work on the host?
- **Refusals.** Is the split between `unavailable` errors and receipt outcomes
  one that a client can act on?
