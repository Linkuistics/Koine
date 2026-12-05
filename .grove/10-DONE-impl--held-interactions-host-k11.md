# held-interactions-host-k11

## Goal

Accept held interactions on Antony's Mac with the scheduled H test. The signed
candidate does one walk with Confirm and one with Cancel in Dia, on the
session route.

## Context

- `held-interactions-acceptance-k6` split the acceptance into three siblings.
  It owns the N pairs, `held-interactions-vm-k10` owns the V run, and this
  leaf owns the H test. Its running log gives the reason.
<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names the host test of Koine 0.7.0 -->
- The precedent is the host check of app input. See
  `docs/verification/app-input-host.md`, `task app:host-check-app-input` and
  `scripts/host-check-app-input.sh`. It left the installed Koine, its grants
  and Antony's apps as it found them.
- The host part of the probe ran the walks in Dia from the terminal. See
  `task fixture:hold-probe-host`, `scripts/host-hold-probe.sh` and
  `docs/verification/hold-probe.md`, with the session-route walks of
  `held-interactions-k3`.
- `Fixtures/HoldWitness` reads the session keyboard state and the HID system
  state.

## Done when

- Antony approved the procedure and the actions of the host test, and he set
  its time.
- The test ran at that time, and it passed. The walk with Confirm changed
  Dia's front tab. The walk with Cancel left it unchanged. After each walk,
  the hold witness read the session keyboard state clear.
- The Mac is as the test found it: the installed Koine, its data directory,
  its grants and Antony's apps.
- A verification record holds the procedure, the evidence and what the test
  does not claim.
- The trace row "Dia" of `docs/specs/workflow-providers.md` links the
  evidence.
- The leaf lists each case that the H test defers, for the release leaf to
  file.

## Notes

- Until Antony sets the time, the leaf stays live. Ask him, and finish the
  turn while you wait.
- Never run a GUI test on Antony's Mac without his schedule. He sets the time,
  and he approves the exact actions before they run.
- A witness on Antony's Mac logs whether the front tab of Dia changed, never a
  tab title.
- Check the Accessibility consent of the terminal again, without a dialog, at
  the scheduled time.

## Decisions (running log)

- **The new task is `app:host-check-held-interactions`.** Its script,
  `scripts/host-check-held-interactions.sh`, keeps the phases of the host
  check of app input. The walk phase replaces the single chord.
- **Only the candidate posts events.** The hold witness, the tab witness and
  the consent read of the keystroke probe post nothing.
- **The walks need no renewer.** The script calls Koine every 3 seconds, so
  each call comes before the inactivity bound of 10 seconds.
- **The walk with Confirm has two steps.** Start opens the list on the first
  recent tab. Step forwards moves the highlight, and Step back returns it.
  Confirm then switches to that tab, so the tab witness must read a change.
- **The exit trap asks Koine to cancel an open hold.** It posts nothing
  itself. If Control stays down, it prints the recovery that the disclosure
  states.
- **The candidate is the bundle of the accepted VM run.** Its CDHash is
  `57b4bfb56d1050b7d3f396ab25a16959f15ff012`, and it still reports version
  0.8.0.
- **Antony set the time with "now" and approved the procedure as written.**
  The test ran from 13:15 to 13:18 on 5 December 2026, and both walks
  passed. The record is `docs/verification/held-interactions-host.md`.
- **No adversarial review leaf follows this leaf.** The leaf adds a test run
  and its record. It changes no design and no served behaviour.

## Deferred cases, for the release leaf to file

- **The ends that Koine chooses, in Dia.** The test ran Confirm and Cancel
  only. The probe found that Dia switches to the highlighted tab when another
  app comes to the front during a session hold. So in Dia, the end at a change
  of the front app can change the tab, although Koine ends the hold as a
  cancel. No client can learn this from the receipt.
<!-- tc: depart synonym-rotation because "Launch Services" is the name of a macOS service, not the action "start" -->
- **The registrations of Launch Services at the start.** The restore phase
  registers the installed Koine again, but the record phase does not save the
  registrations. After the test, Launch Services also listed a candidate from
  the working tree `Koine.gh-issue-15`, which this test never opened.
- **The notarised 0.9.0 bundle.** The test used the signed bundle, which still
  reports version 0.8.0.
