# Koine.gh-issue-11 — brief

## Goal

This grove ships held interactions, the next item of the roadmap in GitHub
issue 11, as Koine 0.9.0 through the Homebrew cask. A client with input control
holds modifier keys in an app across several calls, and Koine owns the cleanup
of each hold. Dia's recent-tab walk is the first consumer. Context menus, the
next item of the roadmap, reuse the lifecycle.

Antony settled this scope in `plan-k1`. Its running log holds each decision in
his words, and this brief holds the result.

## Done when

- **Holds.** Under input control, a client starts a hold on a captured input
  target, steps it, and ends it with Confirm or Cancel. Start holds the
  modifiers that the client names, sends an opening chord and names the cancel
  chord. Step sends one chord with the held modifiers. Confirm releases the
  held modifiers. Cancel sends the cancel chord, and then it releases the
  modifiers. Target capture stays under input read.
- **Route.** The probe found that Dia reads the session keyboard state, so
  Antony chose two routes on 2026-12-05. The client names one at Start. Every
  chord of a hold goes into the event stream of the target alone, with
  `CGEventPostToPid`, on both routes. On the process route, the press and the
  release of the held modifiers go there too. On the session route, Koine
  posts them at the HID event tap. A session hold needs the target in front.
- **Lifecycle.** When the user did not choose the end, Koine ends an open hold
  as a cancel. It does so in four cases. The target stops being the front app,
  or the inactivity bound passes. The user revokes the grant that started the
  hold, or Koine quits in an orderly way.
- **Lifecycle limits.** Koine never brings the target to the front. The front
  case applies only after the target is the front app. A later call on an ended
  hold reports the end and its reason. Koine reports a cleanup that it cannot
  complete as unconfirmed.
- **Targets.** Koine does not refuse a hold on a target in the background. It
  refuses its own process, before it issues anything and again before each
  effect, as it does for a chord.
- **Consent and disclosure.** No capability is new, and no permission dialog
  appears. Before the release, the Settings window and the field descriptions
  state the reach of a hold. Acceptance covers a new grant request, an existing
  grant after a restart and the field descriptions.
- **Compatibility.** A host feature for the new disclosure makes released hosts
  refuse the new input bundle before load. If the lifecycle lives in the
  provider framework, its new minor version keeps old providers working.
- **Recovery.** The docs give the recovery after a crash of Koine: press Escape
  in the target app, then press and release Control. A restart replays nothing.
- The agreed test seams (Pointers) pass, and so do the scheduled tests on
  Antony's Mac.
- **Docs** describe the current state. They cover the design schema, the spec,
  the authority and trace rows, the requirements rows and the glossary. They
  also cover the decision records, the README and the client guide.
<!-- tc: depart synonym-rotation because "check" names a test run of the release, and "Confirm" names the operation that ends a hold -->
- **Koine 0.9.0 is released.** It is notarised, its release checks pass on the
  notarised build, and it is tagged. The GitHub release is published, the cask
  is bumped, and the Homebrew check passes. The held interactions checkbox in
  issue 11 is ticked.
- **Issues are filed.** One issue holds declared client presentation, and
  another holds an acceptance run that crashes Koine during a hold. Dia's four
  other rows stay with issue #7. Each case that acceptance defers is an issue,
  and so is each review finding that does not break the happy path.

## Decomposition

The leaves are flat siblings under the root, because they share this brief's
one scope. Their positions encode their dependencies.

1. `hold-probe` (impl): the probe of the per-process route for a hold. In a VM,
   it posts a hold in parts to Zed. On Antony's Mac, it runs the approved list
   in Dia from the terminal. It goes first, because its result can change the
   core of the design.
2. `held-interactions` (design): the design from the evidence of the probe. It
   writes the schema, the spec, the authority and trace rows, the disclosure,
   the glossary terms and the versions. It chooses the inactivity bound, the
   renewal of a hold and the place of the lifecycle. It decides whether its
   design needs an adversarial review. It needs 1.
3. `input-holds` (impl): the five operations in the input provider on both
   routes, with their receipts. It serves four ends: a change of the front
   app, the inactivity bound, an ended target and an orderly stop. It also
   adds the disclosure, the host feature, and L and G tests. It needs 2 and its
   review.
4. `hold-lifecycle` (impl): framework minor 2 and the end on a revocation. It
   adds L, G and N tests. It needs 3.
5. `held-interactions-acceptance` (impl): the N pairs. It needs 3, 4 and any
   review.
6. `held-interactions-vm` (impl): the VM run of the V cases. It needs 3 and 4.
7. `held-interactions-host` (impl): the scheduled test on Antony's Mac. It
   needs 3 and 4.
8. `release-0-9-0` (impl): the version, notarisation, the release checks on the
   notarised build, publishing and the issues. Antony approves each public
   step. It needs 5, 6 and 7.

## Pointers

- Glossary: **Hold**, **Session keyboard state**, **Input target**, **Chord**,
  **Front app**, **Protected target**, **Process incarnation**, **Capability**,
  **Grant** and **Settings window** (`CONTEXT.md`).
- Requirements: `docs/requirements/modaliser-workflows.md`. The Dia row of the
  workflow inventory applies. So do "Scenario: Dia recent-tab interaction" and
  "Requirement: bound abandoned interactions and clean up owned effects". The
  Dia and cleanup cases of "Test seams and acceptance" apply too.
- Specs: `docs/specs/app-input.md` owns the input surface. It states the
  per-process route, which it calls route A, the events of a chord, target
  capture and the protected target.
- `docs/specs/workflow-providers.md` owns the "Authority allocation" and the
  "Operation-to-capability trace". Its authority rows for this grove are
  "Held-modifier start/step/confirm/cancel" and "Cleanup on revocation,
  inactivity, foreground loss and orderly shutdown". Its trace rows are "Dia"
  and "Interruption and cleanup". Its section "Compatibility and delivery"
  gives framework support for grant-bound lifetimes to this design.
- `docs/specs/machine.md` is the machine contract. Its sections "Capability
  disclosures" and "Additional capability requirements" apply.
- Decision records that bind: `provider-authority-follows-effects`,
  `desktop-automation-uses-public-accessibility`,
  `desktop-capture-preserves-the-process-incarnation`,
  `bearer-grants-and-live-revocation`, `resilient-provider-framework` and
  `native-workspace-requires-disclosure-capable-host`. The second covers the
  posting route. The last requires a host feature for a wider disclosure.
- Modaliser is the reference implementation, at
  `~/Development/KeyboardDrivenUI/Modaliser`.
  `Sources/Modaliser/KeystrokeEmitter.swift` posts held modifiers at the HID
  event tap. `WebViewManager.swift` shows the overlay panel that does not
  activate Modaliser. Antony's Dia screen is
  `~/.config/modaliser/app-trees/company.thebrowser.dia.scm`, with its group
  "Recent Tabs".
- Koine precedents: `Fixtures/KeystrokeProbe`, `Fixtures/KeyWitness` and
  `Fixtures/WindowIdentityProbe` with `task fixture:keystroke-route-vm` are the
  route probe of 0.7.0. `scripts/host-check-app-input.sh` with
  `task app:host-check-app-input` is the scheduled host check of 0.7.0.
  `scripts/vm-app-menus-guest.sh` runs a witness and its action in one guest
  script. The commit of `input-keystrokes-k4` bundled input 1.0.0.
- **Test seams, agreed with Antony:**
  - *L*: `InputProviderLogicTests` feed plain values to the pure input logic,
    and nothing posts an event. They cover the events of Start, Step, Confirm
    and Cancel in order, with the flags of each event. They also cover each end
    of a hold from plain inputs. The inputs are a change of the front app, a
    test clock past the inactivity bound, a revocation and an orderly stop.
    Each end is a cancel, and a later call reports the end and its reason. A
    failed post gives an unconfirmed cleanup.
  - *G*: `KoineServerTests` load the real input bundle and query it over
    loopback. Read-only and desktop-only grants cannot start or drive a hold. A
    denied or revoked grant refuses. The tests cover the descriptions, the
    served disclosure and the refusal by a host without the new host feature.
    If the lifecycle lives in the framework, tests with a fixture provider show
    that a revocation and an orderly stop reach the provider.
  - *G safety*: a G test calls a hold operation only where Koine refuses before
    it posts. A stale target and the Koine process are two such cases. No G
    test holds a modifier in a real app.
  - *N*: the compatibility tasks run the signed input bundle against the new
    host and the released 0.8.0 host. The new host loads it, and the 0.8.0
    host refuses it before load. A new minor version of the framework adds the
    binary compatibility tests of the framework.
  - *V*: one TestAnyware VM run with independent witnesses, on the signed
    candidate. In Zed, Start opens the tab switcher, Step moves the highlight,
    Confirm switches the tab, and Cancel leaves the tab unchanged. Each of the
    four ends leaves the tab unchanged and the session keyboard state clear, on
    both routes. At the change of the front app, the key witness records no key
    on the process route. On the session route, it records only the release of
    the held modifiers. The run also
    reads the disclosure in the three grant views and after a restart. It
    records how Zed behaves in the background.
  - *H*: the scheduled tests on Antony's Mac. During the probe, the approved
    list runs in Dia from the terminal. At acceptance, the signed candidate
    does one walk with Confirm and one with Cancel in Dia. Each time, Antony
    sets the time and approves the exact actions.

## Notes

- On 2026-12-04, a read-only check showed that the terminal of the session
  holds Accessibility consent and posting access. The host part of the probe
  runs from there. Check the consent again, without a dialog, at the scheduled
  time.
- Never run a GUI test on Antony's Mac without his schedule. He sets the time,
  and he approves the exact actions before they run.
- A witness on Antony's Mac logs whether the front tab of Dia changed, never a
  tab title.
- In a VM probe, start the witness, run the action and stop the witness in one
  guest script with a guard directory. Fail the run when the watch did not span
  the action. The host runs these scripts under `/bin/bash` 3.2, so use no
  bash 4 feature.
- Antony's rules for Koine: everything available, covered by capabilities, and
  Koine refuses only its own process. Modaliser's mechanisms come first, and a
  safety gap gets the smallest mechanism that closes it.
- The `input:control` disclosure of Koine 0.7.0 describes single chords only.
