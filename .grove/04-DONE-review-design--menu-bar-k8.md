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

## Decisions (running log)

**Review scope.** This review inspects producer commit
`d252c470714028ee2322b9b730d1c41e4c5c052e`, against its parent and the current source.
The working copy initially contained no changes. The review changes no design,
production code or test code. It runs no tests, builds, linters or formatters.

**Evidence limit.** Both graph discovery and indexing failed before startup.
The CLI reported an active pre-coordination or unverified CBM generation.
This review therefore uses direct source inspection. It makes no graph coverage
claim and no claim that the proposed runtime passes acceptance.

**Integration.** The findings below need triage before implementation.
The session inserts `menu-bar-k9` immediately after this review, before `menus-read-k4`.
It shares the root brief, so a new node would add no context.

**G safety route.** The root brief does not require G tests to run on the host.
A real-bundle G test can read a fixture app and exercise `HAS_SUBMENU` inside
the VM. That preserves the agreed seam and the host restriction. The design's
open fixture question therefore needs no separate finding or scope change.

## Findings

### F1 — High: client-generated check digits can approve an unlisted replacement

**Location.** `docs/specs/app-menus.md:288–319` and `:362–374`.

The check digits contain an unkeyed SHA-256 digest of item values.
The token names the held element, independently of those digits.
The press compares the fresh values with the supplied reference.
The design specifies no check that Koine issued that complete reference.

A client first reads TextEdit's `beta.txt` entry and receives its token.
TextEdit then replaces that entry with `gamma.txt`, without another Koine read.
The client retains the token and computes check digits for `gamma.txt`.
The same element remains listed and enabled, with no submenu.
Every specified press check now passes, although no Koine read listed this replacement.

The probe supplies the native premise, rather than an assumed identity change.
In `docs/verification/app-menus-vm/run-20261129T011829/serve-recent-hold.json`,
index 0 names `beta.txt` and has no shortcut key.
In `serve-recent-check-1.json`, that held element names `gamma.txt` and equals fresh index 0.
The design's published digest permits a client to bypass the intended `CHANGED` outcome.
Opacity tells clients how to use references. It does not validate hostile input.

**Consequence.** The read-before-press guarantee fails even when the replacement
has a different title. This is separate from the disclosed same-title limit.

**Smallest correction.** Require proof that Koine issued the reference's expected
values for that token and menu scope. A provider-secret authenticator or retained
issued values could provide that proof. The contract must reject altered checks
without treating them as a fresh selection.

### F2 — High: the same-title exception conflicts with the selected-item requirement

**Location.** `docs/specs/app-menus.md:431–435` and
`docs/adr/desktop-automation-uses-public-accessibility.md:128–132`.

The design explicitly permits pressing a replacement with the same title and shortcut.
The agreed requirement forbids invoking a different item that matches the old title,
ordinal or path (`docs/requirements/modaliser-workflows.md:361–380`).
It specifically requires refusal of a replaced Open Recent entry.
The root brief retains that refusal as VM acceptance.

The probe establishes position reuse, not document identity.
Two different recent documents can therefore remain indistinguishable under the
proposed check when they expose the same title and no shortcut.
A replacement can precede validation entirely, so this failure needs no race.
The design itself confirms that it presses the new item in that case.

**Consequence.** An implementation can satisfy the new spec while violating the
binding selection requirement. Recording the exception in an ADR does not resolve
that conflict. The requirements and probe logs record no human acceptance of this
specific weakening.

**Smallest correction.** Establish a conservative refusal rule for selections
whose identity cannot be validated, or obtain an explicit change to the agreed
guarantee. Reconcile the requirement, acceptance case, spec, descriptions and ADR.
The separate check-to-press race also needs a consistent statement of the accepted boundary.

### F3 — High: excluding position zero does not prove the Apple menu authority boundary

**Location.** `docs/specs/app-menus.md:131–141`, `:250–251` and `:365–369`.

The app read excludes position zero and admits every other top-level menu.
Only the separate Apple read checks the About This Mac identifier.
The app press trusts the read's saved classification and checks immediate menu membership.
It does not establish the item's current ancestry in the app menu bar.

Consider a tree ordered as `[custom menu, Apple menu, File, ...]`.
The app read discards the custom menu and lists the Apple menu as an app menu.
Its items then pass the app press's origin check under `menus:control` alone.
The defined Apple identifier would identify this tree, but that branch never checks it.
Likewise, moving a held submenu beneath the Apple menu need not change its children,
titles or shortcuts. Immediate membership and historical origin do not detect that move.

These are counterexamples to the stated algorithm, not observed VM bypasses.
The cited probe establishes position zero for six sampled apps on one macOS release.
All 19 retained JSON trees put the About This Mac marker beneath position zero.
It establishes no invariant for another AX tree or for later ancestry changes.
The design already admits that an app's first menu might differ from the sample.

**Consequence.** The unconditional claim that this rule fails safe exceeds its evidence.
The missing premise protects the extra desktop grant, including for alternates and
Recent Items descendants.

**Smallest correction.** Define the admitted menu structure and reject ambiguous
structures before issuing app references. Validate the current authority-bearing
ancestry before a press. Cover a displaced Apple menu and a moved submenu with
plain-value cases. Do not grant app authority merely because a menu follows position zero.

### F4 — Medium: the timeout recipe can exceed both stated time limits

**Location.** `docs/specs/app-menus.md:253–264`.

The recipe gives each synchronous AX call 2 seconds and stops the walk at 4 seconds.
A call that starts at 3.9 seconds can remain blocked until 5.9 seconds.
Checking elapsed time between calls cannot stop that call at 4 seconds.
The design supplies no rule that reduces a call's timeout to the remaining budget.

The engine answers after 5 seconds and cancels cooperatively
(`Sources/KoineCore/RequestPolicy.swift:25–29`, `:53`).
An existing native resolver can continue after that answer
(`Sources/KoineCore/Engine.swift:285–320`).
The engine therefore cannot enforce the proposed provider bound.
The retained Safari sample already took 3,948.4 ms before provider bookkeeping
(`docs/verification/app-menus-vm/run-20261129T011829/Safari-background-2.json`).

**Consequence.** The documented 4-second failure guarantee lacks a sufficient mechanism.
A caller can receive the engine's timeout while the provider continues the walk.
Retries can add more work while that walk remains active.

**Smallest correction.** Define one elapsed-time budget that includes admission,
native calls and publication. Bound each call by the remaining budget and check
cancellation before further work. State any residual native-call limit accurately.
Returning no partial tree remains a coherent choice once that bound is defined.

## Disposition of the named doubts

- **Apple menu boundary:** F3 covers the structural gap. In the sampled layout,
  descendants and alternates remain within the excluded first menu. F1 does not
  itself change the saved Apple/app classification.
- **Check before a press:** F1 and F2 cover distinct failures. With an unchanged,
  genuinely issued reference, a changed title still fails after another client's
  read because the reference retains the old check digits. A later read can
  conservatively withdraw an omitted element, which the requirement permits.
  F3 covers movement of the authority-bearing ancestry.
- **Item references:** F1 permits an unlisted replacement. A reference from the
  other ordinary read is refused by the saved origin, subject to F3.
- **Reads:** F4 covers the time bound. A complete tree or a failure is an explicit
  availability trade-off. The preorder list and depth identify each parent without
  imposing a GraphQL nesting limit. No extra finding is supported for that shape.
- **Disclosures:** The proposed machine-contract texts state destructive app
  actions, app reactions, Recent Items and the named system actions. The two control
  disclosures also state the immediate Restart and Shut Down alternates.
  No disclosure-content finding is supported.
- **Host feature:** The current catalogue reserves menus without a baseline
  (`App/ProviderCatalogue.json:27`). The loader rejects that per-user claimant
  before loading (`Sources/KoineProviderLoader/ProviderLoader.swift:449–460`).
  Grant creation and requests reject unknown capabilities
  (`Sources/KoineCore/CoreFields.swift:120–126`, `:150–159`).
  Thus the proposed host-feature decision is coherent for this first menus release.
  The implementation still owes the planned compatibility and disclosure acceptance.
- **Seams:** A host test cannot obtain a real held submenu item without AX work.
  A real-bundle G test can instead run against a fixture app inside the VM.
  That route preserves both the safety case and the host restriction.
  The fixture app and its lifecycle supply the controlled observations.
  The implementation must name its invocation, without weakening the case to L alone.
  No separate finding is supported. The L/G/N/V allocation follows the agreed
  ownership of pure logic, transport, loading and native effects.
- **Refusals:** `unavailable` requires a new read. `CHANGED` also requires a new
  read, while `DISABLED` permits a later retry of the same reference after focus.
  `failed` at `AXPress` reports an uncertain effect, so clients must not replay it
  automatically. The split is actionable. No further outcome type is required.

## Design criteria and verification limits

The two changed ADRs place authority and native limitations with their existing
owners. They introduce no separate chronology record. F2 concerns their consistency
with acceptance, rather than their count.

The provider hides AX representation behind two reads and two presses. The
documented flat list supports deep hierarchies. F1 and F3 identify obligations
that the private reference state does not yet establish. The G submenu case has
a concrete fixture route inside the VM.

The review inspected the design schema, example operations, diagram sources,
the producer's task and changed contract sections. It also inspected the cited
probe record, retained recent-item answers and Safari timing, plus the relevant
engine, loader and grant source. The review also traversed the JSON trees in
the cited run's `trees.tar.gz`, excluding binary archive metadata.
The design-check task was read but not run.
No live app, GUI, native press or rendered diagram was exercised.
The review makes no exhaustive claim about other menu frameworks or macOS releases.
