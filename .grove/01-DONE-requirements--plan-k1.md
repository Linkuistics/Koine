# plan-k1

## Goal

Agree with Antony the happy-path scope of held interactions and its test seams.
Held interactions is the next item of the roadmap in GitHub issue 11. Then write
the root brief and cut the leaves after this one.

## Context

- The roadmap is GitHub issue 11. Five items shipped. App and file search
  shipped in Koine 0.4.0, and window layout in Koine 0.5.0. Pointer and media
  shipped in Koine 0.6.0, app input in Koine 0.7.0 and the app menu bar in
  Koine 0.8.0. The next open checkbox is "Held interactions: the Koine-owned
  interaction lifecycle, with Dia's recent-tab walk as its first consumer".
- Context menus is the item after held interactions, and it reuses the
  lifecycle.
- Antony's Modaliser configuration has a "Recent Tabs" group in its Dia screen,
  in `app-trees/company.thebrowser.dia.scm`. On entry, the group releases a
  stale Control, holds Control and sends Tab. Its keys l and h send Tab and
  Shift-Tab. Return confirms: Modaliser releases Control, and Dia commits the
  highlighted tab. Escape or an unbound key cancels: Modaliser sends Escape to
  Dia, and then it releases Control.
- Modaliser posts each of these events at the HID event tap, in
  `KeystrokeEmitter.swift`. A lone key-down of Control records Control as held,
  and each later event carries the held flag. So the hold belongs to the whole
  session, and it reaches the app in front.
- Koine 0.7.0 posts a chord into the target process alone, with
  `CGEventPostToPid`, as `docs/specs/app-input.md` states. Antony chose that
  route so that a chord reaches only its target. The route probe found that a
  tap at the session level does not see such a chord, and that the chord skips
  the system shortcuts.
- The requirements are in `docs/requirements/modaliser-workflows.md`. The Dia
  row of the workflow inventory applies. So do "Scenario: Dia recent-tab
  interaction" and "Requirement: bound abandoned interactions and clean up
  owned effects". The Dia and cleanup cases of "Test seams and acceptance"
  apply too.
- `docs/specs/workflow-providers.md` allocates the start, step, confirm and
  cancel of a held modifier to `input:control`. It gives cleanup to the owner
  of the admitted interaction. It leaves the lifecycle algorithms, the
  inactivity bound, presentation declarations and crash recovery to the design
  of held interactions. Framework support for lifetimes bound to a grant needs
  an explicit framework minor and a required feature.
- A resolution request of the provider framework carries no grant, and the host
  tells a provider nothing about revocation. An orderly quit reaches each
  provider through `Provider.stop()`.
<!-- tc: depart synonym-rotation because "confirm" names the Dia outcome that a user chooses, and "check" names a scheduled test run -->
- A fresh VM cannot run Dia past its account gate, as issue #7 records. In
  Koine 0.7.0, a scheduled check on Antony's Mac sent New Tab to Dia, as
  `docs/verification/app-input-host.md` records.
- The prepared VM image holds Zed, which has a tab switcher on Control-Tab.
- Modaliser's overlay panel does not activate Modaliser by default, as
  `WebViewManager.swift` shows. So the target app stays in front during a walk.

## Done when

- Antony agreed to the happy-path scope of held interactions and to its test
  seams.
- The running log below records each decision that settled.
- The root brief holds the settled scope, and the leaves after this one exist.

## Notes

- On 2026-11-30, the first session of this leaf sent Antony the scope proposal
  below. Antony had to shut down the computer before answering, so no decision
  settled. Present the proposal again, and ask Antony to accept it or to change
  it.
- On 2026-12-04, the second session sent the proposal again, with these
  clarifications:
  - The probe also records what Dia does when a real key or pointer event
    arrives during a walk. Such an event carries the session keyboard state,
    without the held Control.
  - A cancel costs one Escape that reaches the target. After a change of the
    front app, Dia can close its switcher, and the Escape can then stop a page
    load. A release alone can commit a tab that the user did not choose, so the
    proposal keeps the cancel.
  - A hold on a target in the background ends by the other three cases. The
    front case applies only after the target comes to the front.
  - If a client activates its own app to show an overlay, Koine ends the hold.
  - Released hosts refuse the new input bundle in any case, because a hold
    widens the reach of the `input:control` disclosure. So the framework
    placement adds no refusal by released hosts.
  - With the per-process route, a crash leaves Control down in the target
    alone.
- On 2026-12-04, a read-only check showed that the terminal of this session
  holds Accessibility consent and posting access. `AXIsProcessTrusted` and
  `CGPreflightPostEventAccess` both returned true. No dialog appeared, and the
  check posted no event. The record of 28 November in
  `docs/verification/app-input-host.md` says that the session process then held
  neither.
- After Antony accepted the scope, the session asked the route to evidence from
  Dia as its own question. It recommended a scheduled test on Antony's Mac
  during the probe and again at acceptance. The probe runs from the terminal
  with its consent, and a witness logs no tab title. The test seams and the plan
  follow the answer, as one check.
- **Proposed release.** This grove ships held interactions as Koine 0.9.0.
  Dia's recent-tab walk is the first consumer.
- **Proposed mechanism.** A hold uses the per-process route of the chords in
  Koine 0.7.0. Control down, each step, the cancel chord and Control up reach
  the target alone. So the hold never reaches another app, and the keyboard
  state of the session does not change.
- **Probe first.** Dia can learn the state of Control from its events or from
  the keyboard state of the session. A probe settles this before the design. If
  Dia does not follow the per-process route, the session stops and asks Antony.
  The other route is Modaliser's post at the HID event tap, with its
  session-wide hold.
- **Proposed operations.** A client captures a target under input read. Each
  operation needs input control:
  - Start holds the modifiers that the client names, and it sends an opening
    chord. It also names the cancel chord, so Koine knows its cleanup when it
    admits the hold. For Dia, Start holds Control, sends Tab and names Escape.
  - Step sends one chord with the held modifiers. For Dia, a step is Tab or
    Shift-Tab.
  - Confirm releases the held modifiers, and Dia commits the highlighted tab.
  - Cancel sends the cancel chord, and then it releases the modifiers.
- The client names the modifiers and the chords, so the operations serve any
  switcher that commits on the release of a modifier. From general knowledge of
  Zed, its tab switcher on Control-Tab is likely one. The probe tests it in the
  VM first. Koine owns the hold and its cleanup. The client owns the walk: its
  keys, its overlay and its labels.
- **Proposed lifecycle.** Koine ends an open hold as a cancel, so an end that
  the user did not choose never commits a tab. Koine ends a hold in four cases:
  - The target stops being the front app. Koine does not bring the target back.
  - The inactivity bound passes with no client call on the hold. The design
    chooses the bound and how a client renews the hold.
  - The grant that started the hold is revoked.
  - Koine quits in an orderly way.
- A later call on an ended hold reports that the hold ended, and why. When
  Koine cannot complete a cleanup, it reports the cleanup as unconfirmed.
- Context menus reuse the lifecycle, so the design decides where it lives. The
  likely place is the provider framework, where the host binds each interaction
  to its grant. That shape needs a framework minor and a host feature. Released
  hosts then refuse the new input bundle.
- **Background targets.** Koine does not refuse a hold on a target in the
  background, under Antony's rule "everything available, covered by
  capabilities". The probe records how Zed behaves in the background.
- **A crash of Koine.** The docs give the recovery: press Escape in Dia, then
  press and release Control. A restart replays nothing.
- **Consent.** No capability is new, and no permission dialog appears. Before
  the release, the Settings window and the field descriptions state the reach of
  a hold.
- **Deferred to issues:** declared client presentation, an acceptance run that
  crashes Koine during a hold, and Dia's four other rows, which wait with issue
  #7.
- **Out of scope:** context menus, held keys other than modifiers, pointer
  buttons and the typing of text.
- **The next question** follows the answer on scope. It covers the test seams,
  the route to evidence from Dia and the plan. The planned leaves are
  `hold-probe`, `held-interactions`, `input-holds`, `hold-lifecycle`,
  `held-interactions-acceptance` and `release-0-9-0`. The recommended route to
  evidence from Dia is a scheduled check on Antony's Mac, during the probe or at
  acceptance. The other route is a Dia account in the VM, under issue #7.

## Decisions (running log)

**Roadmap item and scope.** This grove delivers held interactions, the next
open checkbox of the roadmap in issue 11, as Koine 0.9.0. Dia's recent-tab
walk is the first consumer. On 2026-12-04, Antony accepted the proposal in the
notes above, with the clarifications of 2026-12-04, in one word:

<!-- tc: off because these are the human's words, quoted verbatim -->

> accept

<!-- tc: on -->

The accepted scope has these parts:

- A hold keeps one or more modifier keys down in a target app across several
  client calls. A hold uses the per-process route of the chords in Koine
  0.7.0. Control down, each step, the cancel chord and Control up reach the
  target alone. So a hold never reaches another app, and the session keyboard
  state does not change.
- A probe comes before the design. It settles whether Dia learns the state of
  Control from its own events or from the session keyboard state. If Dia does
  not follow its events, the probe session stops and asks Antony. The other
  route is the HID event tap route, with a hold that reaches the whole session.
- The probe also records what Dia does when a real key or pointer event arrives
  during a walk, and how Zed behaves in the background.
- A client captures a target under `input:read`. Start, Step, Confirm and
  Cancel each need `input:control`. Start holds the named modifiers, sends an
  opening chord and names the cancel chord. Step sends one chord with the held
  modifiers. Confirm releases the held modifiers. Cancel sends the cancel chord,
  and then it releases the modifiers.
- The client names the modifiers and the chords. So the operations serve any
  switcher that acts on the release of a modifier. Koine owns the hold and its
  cleanup. The client owns the walk: its keys, its overlay and its labels.
- When the user did not choose the end, Koine ends an open hold as a cancel.
  Koine ends a hold in four cases. The target stops being the front app, or
  the inactivity limit passes. The user revokes the grant that started the
  hold, or Koine quits in an orderly way. Koine does not bring the target to
  the front again.
- The front case applies only after the target is the front app. A hold on a
  target in the background ends by the other three cases. If a client
  activates its own app to show an overlay, Koine ends the hold.
- The cost of the cancel is one Escape that reaches the target, which can stop
  a page load in Dia. A release alone could switch to a tab that the user did
  not choose.
- A later call on an ended hold reports that the hold ended, and why. When
  Koine cannot complete a cleanup, it reports the cleanup as unconfirmed.
- The design chooses the inactivity limit, how a client renews a hold, and
  where the lifecycle lives. Context menus reuse the lifecycle. The likely
  place is the provider framework, which needs a new minor version and a host
  feature. Released hosts refuse the new input bundle in any case, because a
  hold widens the reach of the `input:control` disclosure.
- Koine does not refuse a hold on a target in the background.
- The docs give the recovery after a crash of Koine: press Escape in Dia, then
  press and release Control. A restart replays nothing.
- No capability is new, and no permission dialog appears. Before the release,
  the Settings window and the field descriptions state the reach of a hold.
- Issues take three deferred cases. A client can declare its overlay as an
  exception. An acceptance run can crash Koine during a hold. Dia's four other
  rows wait with issue #7.
- These are out of scope: context menus, held keys other than modifiers,
  pointer buttons and the typing of text.

This scope becomes the agreed basis of a spec. So the session asked Antony to
state what a hold is and how Koine ends one, in his own words. His reply gave
no restatement.

**The route to evidence from Dia.** On 2026-12-04, Antony chose the
recommended route, option 1 of three, with the answer "1". Dia's evidence
comes from scheduled tests on his Mac, during the probe and again at
acceptance.

He rejected a test at acceptance alone, which saves one session
but finds a Dia failure only after the implementation. He also rejected a Dia
test account in the VM under issue #7. With it, this grove would wait for the
account-dependent item of the roadmap. The route has these parts:

- The probe runs from the terminal of the session, with the Accessibility
  consent and the posting access that the terminal already holds. Nothing
  changes in System Settings. If the terminal lacks that consent at the
  scheduled time, the probe task asks Antony before it uses another route.
- A witness reads through Accessibility whether the front tab of Dia changed.
  It logs no tab title.
- Antony sets the time, and he approves the exact list of actions before they
  run. Each walk starts with Dia in front. The list holds six walks:
  - The probe holds Control and sends Tab. Antony reports whether the switcher
    opens and stays open. The probe reads the session keyboard state, and
    Control must stay clear.
  - The probe sends Tab and Shift-Tab. Antony reports whether the highlight
    moves.
  - The probe releases Control. Antony reports whether Dia switches to the
    highlighted tab.
  - The probe opens the switcher again, sends Escape and then releases
    Control. Dia must stay on its tab.
  - During another walk, Antony presses Shift or moves the pointer, and he
    reports what Dia does.
  - During another walk, Antony brings the key witness to the front. The probe
    then sends Escape and releases Control in Dia. The key witness must record
    no key, and Antony reports what Dia does.
- No step types text or closes a tab. The worst effects are a tab switch, which
  Antony undoes by hand, or an Escape that stops a page load.
- At acceptance, the signed Koine candidate does the walk in Dia, as the host
  check of Koine 0.7.0 did.
- In the VM, the same probe tests the tab switcher of Zed.

**Test seams and plan.** On 2026-12-04, Antony agreed to the test seams and to
the plan of six leaves with the answer "yes". The root brief records the agreed
seams under its pointers, and the six leaves follow this one in the order of
the plan.

The seams are those of app input, and none is new. They are L, G, G safety, N,
V, and H for the scheduled tests on Antony's Mac. A G test calls a hold operation only
where Koine refuses before it posts, so no G test holds a modifier in a real
app. The VM run uses Zed, because a fresh VM cannot run Dia. At acceptance, the
signed candidate does one walk with Confirm and one with Cancel in Dia.

The requirements and the specs name the time limit of an idle hold the
inactivity bound. The exchange called it the inactivity limit. The brief and
the leaves use the inactivity bound, the name in the requirements.

The glossary records two terms that this session settled: **Hold** and
**Session keyboard state**.
