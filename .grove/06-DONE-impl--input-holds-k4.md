# input-holds-k4

## Goal

Serve the five hold operations of input 1.1.0 on both routes, as
`held-interactions-k3` designs them in `docs/specs/app-input.md`. Serve every
end that the input provider sees itself: a change of the front app, the
inactivity bound, an ended target and an orderly stop. Serve the receipts, the
disclosure of Koine 0.9.0 and the host feature `input-disclosures-v1`. Add L
and G tests.

## Context

- The section "Holds" of `docs/specs/app-input.md` is the contract. The schema
  is `docs/design/input-schema.graphql`, with
  `docs/design/input-operations.graphql`, and `task design:app-input-check`
  checks both.
- The commit of `input-keystrokes-k4` (9cf2ffdb) bundled input 1.0.0. It shows
  each file that an input bundle touches.
- `Providers/InputProvider/Logic` is the pure logic module. It builds the
  events of a chord from plain values. The events of a hold follow
  Modaliser's `KeystrokeEmitter`, as the spec states.
- The session route posts the press and the release of each held modifier at
  the HID event tap. The Space switch already posts there, in one turn of the
  main thread with its read of the front app.
- The verification record `docs/verification/hold-probe.md` holds the walks in
  Zed and Dia, the session-route walks among them.
- The lifecycle logic is one source module that the menus provider can later
  compile under its own module name, as the spec and
  `docs/adr/providers-own-interaction-lifecycles.md` state.

## Done when

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test before a post -->
- Under `input:control`, Start, Step, Renew, Confirm and Cancel act on a
  captured target in the designed order of events, on both routes. Every
  chord goes by `CGEventPostToPid`. On the session route, the press and the
  release go to the HID event tap.
- Start refuses in the designed order: an empty list, the consent, the target,
  Koine itself, `HOLD_OPEN` and `TARGET_NOT_FRONT`. It creates every event
  before the first post.
- Koine ends an open hold as a cancel on a change of the front app, after the
  target was in front. It also ends one after 10 seconds without a Start, Step
  or Renew, and in `Provider.stop()`. An ended target gives `TARGET_ENDED`.
  Koine never brings the target to the front.
- A later call on an ended hold reports `ENDED` with the reason and the
  cleanup. A reference of an earlier run reports `KOINE_STOPPED` with
  `UNCONFIRMED`. An end that Koine cannot post in full reports `UNCONFIRMED`.
- A call resolves the hold reference before it reads the consent, so a stored
  end needs no consent. A call at or after the deadline ends the hold with
  `INACTIVE` before it posts or renews. A call that finds an end reports
  `ENDED` and posts the cleanup of that end alone.
- The core serves the `input:control` text of Koine 0.9.0 and advertises
  `input-disclosures-v1`. The input bundle is release 1.1.0 with schema 1.1.0,
  and it requires that feature. The sealed catalogue names it, and
  `task check:provider-catalogue` passes.
- L tests in `InputProviderLogicTests` cover the events and their routes, the
  hold reference and the refusals. They cover the four ends of this leaf from
  plain inputs, with a test clock. They also cover the cases of "L, the order
  of the steps" in the spec, except the notice, which `hold-lifecycle-k5`
  adds. G tests cover the authority, the descriptions, the served disclosure
  and the refusal by a host without `input-disclosures-v1`. A G safety test
  calls a hold reference of an earlier run, which reports `KOINE_STOPPED`
  without consent too.
- `swift test` passes.
- These documents describe the served state: the spec
  `docs/specs/app-input.md`, the input schema, the composed schema
  `docs/design/desktop-input-menus-workspace-schema-extension-host.graphql`
  and its profile. So do the 0.9.0 disclosure in `docs/specs/machine.md`, the
  rows "Held-modifier start, step, renew, confirm and cancel", "Dia" and
  "Grant disclosure" of `docs/specs/workflow-providers.md`, `README.md` and
  `docs/client-guide.md`. The client guide states the two routes, Renew, the
  ends and the recovery. It also states that a client sends each chord of a
  walk with Step, because a chord or a Space switch can release a hold.

## Notes

- G safety applies. A G test calls a hold operation only where Koine refuses
  before it posts. No test holds a modifier in a real app on the host.
- `hold-lifecycle-k5` adds the framework minor 2 and the revocation end. This
  leaf records no grant scope yet.
- `held-interactions-k9` changed the order of a call on an open hold and the
  meaning of `ENDED`, after the design review. Its running log gives the
  reasons.

## Decisions (running log)

- **The served schema is the whole design, verbatim.** The design file is the
  contract, and `theServedSDLIsTheDesign` holds the served file to it. So the
  served descriptions already name the revocation end, and the 0.9.0
  disclosure names it too. `hold-lifecycle-k5` serves that end before the
  release. The spec's status line says which end this tree does not serve yet.
- **The input manifest stays at framework minimum minor 1.** It requires
  `additional-capabilities-v1` and `input-disclosures-v1`. `hold-lifecycle-k5`
  adds minor 2 and `grant-bound-lifetimes-v1`, as its task file states.
- **The compatibility pairs stay with acceptance.** `verify-compat-pairs.py`
  pins input 1.0.0 in its cases. The N seam belongs to
  `held-interactions-acceptance-k6`, whose task file names the pairs. This
  leaf gates on `swift test`.
- **The lifecycle is one file with no input types.**
  `Logic/InteractionLifecycle.swift` holds the reference, the bound, the front
  rule and the kept ends, generic over the interaction. `Logic/Hold.swift`
  holds the events of a hold, the cleanup and the order of the steps. The menus
  provider can link the first file by symlink, as input links
  `PostingConsent.swift` from desktop.
- **The logic follows the pattern of `Keystroke.perform`.** The native part
  passes the consent, the lookup, the front app and the event creation as
  closures. The logic returns the posts with their routes. So an L test
  can show that a step never read the consent, and that a refusal created no
  event.
- **A cancel chord posts whole or not at all, and a release posts each event
  that macOS creates.** A partial chord could leave a key down. An end without
  consent or with a missing event records `UNCONFIRMED`, as the spec states.
- **The run is 32 lowercase hexadecimal digits, and the serial has no leading
  zero.** The spec fixes no form. A reference with another well-formed run is a
  hold of an earlier run. Any other text is malformed.
- **The composed design gains the hold definitions in input's own order.**
  The five mutations follow `inputSwitchSpace`, and the seven types follow
  `InputSpaceSwitchOutcome`. The Koine 0.7.0 composition stays as it was
  released. Its test now shows that the served schema adds exactly the hold
  coordinates to it, as the desktop compositions did for desktop 1.0.2.
- **The L and G seams pass.** `InputProviderLogicTests` run 79 tests, 30 of
  them new in `HoldTests` and `InteractionLifecycleTests`. `InputHoldTests`
  holds the G cases, and the composition tests pass with the digest.
  `task design:app-input-check` passes, and `task check:provider-catalogue`
  passes on the signed app.
- **`swift test` fails in two places that this leaf does not touch.**
  `WorkspaceApplicationLocationTests` expects the error wording that macOS 27
  changed, as earlier commits record. `MenusProviderTests.aStaleTargetIsUnavailable`
  fails because this host now holds Accessibility consent and posting access
  (`AXIsProcessTrusted` and `CGPreflightPostEventAccess` both return true).
  With consent, the test expects `unavailable`. The menus read checks the
  Koine process identifier first (`MenuRead.swift:52`), so it reports
  `PROTECTED_TARGET` for the stale reference to the test process.
  `release-0-9-0-k7` now files that issue.
- **`task check:docs` reports one broken link, from earlier work.** It is the
  link in `ORDERING-PROVENANCE-RESULTS.md` that `held-interactions-k9`
  recorded. The new anchor `#holding-modifier-keys` resolves.
- **This leaf cuts no adversarial review.** The design had its adversarial
  review in `held-interactions-k8`. The implementation follows the steps of the
  spec, and an L test holds each step and each end. The acceptance leaf runs
  independent witnesses in a VM and on Antony's Mac before the release. So a
  fresh reviewer would repeat a challenge that already ran, and another follows.
