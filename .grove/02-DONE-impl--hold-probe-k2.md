# hold-probe-k2

## Goal

Probe the per-process route for a hold before the design. In a TestAnyware VM,
post a hold in parts to Zed. On Antony's Mac, run the approved list in Dia from
the terminal, at the time that he sets. Record whether each app follows the
Control events in its own event stream.

## Context

- The running log of `plan-k1` holds the approved list for Dia and the route
  that Antony chose for its evidence.
- `docs/verification/keystroke-route-vm.md` is the route probe of Koine 0.7.0.
  It uses `Fixtures/KeystrokeProbe`, `Fixtures/KeyWitness`,
  `Fixtures/WindowIdentityProbe` and `task fixture:keystroke-route-vm`. The
  prepared launcher image holds Zed past its first run.
- `docs/verification/app-input-host.md` is the scheduled host check of Koine
  0.7.0, with its procedure and its limits.
- Modaliser's `KeystrokeEmitter.swift` holds Control with a lone key-down
  event, and each later event carries the held flag. The group "Recent Tabs"
  in Antony's Dia screen shows the walk. A comment in that file records that
  the switcher of Dia waits for a separate Control key-up event.

## Done when

- `Fixtures/KeystrokeProbe` posts a hold in parts with `CGEventPostToPid`. The
  parts are the modifier key-down events, the step chords with the held flags,
  a cancel chord and the modifier key-up events in reverse order.
- A new Taskfile task runs the VM part in a clone of the prepared launcher
  image, and never on the host. One run records these facts for Zed, each with
  an independent witness:
  - Control down and Tab open the tab switcher, and it stays open during the
    hold.
  - Tab and Shift-Tab move the highlight.
  - The release of Control switches to the highlighted tab.
  - Escape and then the release leave the tab unchanged.
  - The session keyboard state shows no Control during the hold.
  - What Zed does when a real key or pointer event arrives during a hold.
  - What Zed does with a hold while it is in the background.
  - The front app changes during a hold, and then the probe sends Escape and
    the release to Zed. The record states what reaches the key witness in
    front, and what Zed does.
- The host part runs at the time that Antony set, after he approved the exact
  list. It first reads the consent of the terminal, without a dialog. A
  witness reads through Accessibility whether the front tab of Dia changed,
  and it logs no tab title.
- A verification record holds both parts, the versions, the evidence and what
  the probe does not claim.

## Notes

- If Dia does not follow its events, stop and ask Antony before any design
  work. The other route is the HID event tap route, with a hold that reaches
  the whole session.
- Ask Antony for the time of the host part early. Do the VM part while you
  wait. Until the host part runs, the leaf stays live.
- No step on the host types text or closes a tab. The worst effects are a tab
  switch, which Antony undoes by hand, or an Escape that stops a page load.
- Zed's tab switcher on Control-Tab is expected to act on the release of
  Control. That expectation comes from general knowledge of Zed, and the probe
  establishes it.
- Run each VM witness and its action in one guest script with a guard
  directory. Fail the run when the watch did not span the action.

## Decisions (running log)

- **Zed follows its own event stream, and route A serves its switcher.** On
  2026-12-04, the first exploration and VM run 1 showed a route A release
  that did not commit. Runs 2, 3 and 4 committed, and run 4 committed in 10 of
  10 walks. An earlier entry in this log said that Zed reads the session state
  when its switcher opens. Zed 1.25.3's source shows otherwise.
  `TabSwitcher::new` keeps `window.modifiers()` only when that value holds a
  modifier. `Window::modifiers()` returns a field that GPUI sets from each
  ModifiersChanged event and each mouse event. GPUI reads
  `[NSEvent modifierFlags]`, the session state, only when the window becomes
  active or inactive. Run 4's walk 7 shows that this class property stays 0
  during a route A post. So a mouse event or an activation between the
  Control-down and the Tab can clear the held Control. In run 5, walk 9
  showed both causes in 3 of 3 walks each. A pointer move after the Tab left
  the commit intact.
- **The VM run records the release, and it does not fail on it.** The release
  in Zed is a finding about Zed, not a fault of the harness. The run fails
  only when the route A hold opens no switcher, or when the HID control walk
  does not commit a tab.
- **The probe adds a HID form of each hold command.** It is a control run in
  the VM only. It shows that the witnesses can see a session-wide hold, and
  that Zed commits on the release when the session state holds Control.
- **Each walk on the host is one command with timed pauses.** A reply typed
  into the terminal during a walk would take the front from Dia. So Antony
  watches each walk, and he reports after it ends. The exit trap of the host
  script sends Escape and the release when a walk stops early.
- **Walk 4 presses Shift-F19, not Shift alone.** The VNC channel of TestAnyware
  sends Shift only as the modifier of another key, and Zed binds no action to
  F19.
- **Dia does not follow its own event stream for its recent-tab list.** On
  2026-12-04, Antony set the time of the host part, and he approved each walk.
  Under route A, each Control-Tab switched tabs at once, and Dia showed no
  list. His hand press of Control-Tab showed the list. So did the walk at the
  HID event tap, which Antony approved as a control. The three other walks
  need the list under route A, so they did not run. Antony chose to retire the
  leaf with this result, and the design leaf chooses the route.
- **Each host walk waits for the switch of Space.** Dia was in a Space of its
  own. The first route A walk showed nothing, and the repeat with a wait of 3 s
  more switched tabs. So the record does not count the first walk.
