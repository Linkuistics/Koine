# held-interactions-vm-k10

## Goal

Accept held interactions on the signed bundle with one happy-path VM run of
the V cases, with independent witnesses.

## Context

- `held-interactions-acceptance-k6` split the acceptance into three siblings.
  It owns the N pairs, this leaf owns the V run, and
  `held-interactions-host-k11` owns the H test. Its running log gives the
  reason.
- The precedent is the V run of app input. See
  `docs/verification/app-input-vm.md`, `task app:vm-verify-app-input` and
  `scripts/vm-verify-app-input.sh`. The V run of the app menu bar,
  `task app:vm-verify-app-menus` with `scripts/vm-app-menus-accept-guest.sh`,
  runs a witness and its action in one guest script.
- The root brief holds the agreed V case under its test seams. The section
  "Test seams" of `docs/specs/app-input.md` states it for the two routes.
- The probe ran the walks in Zed with the probe binary. See
  `task fixture:hold-route-vm`, `scripts/vm-check-hold-route.sh`,
  `scripts/vm-hold-route-guest.sh` and `docs/verification/hold-probe.md`.
- `Fixtures/HoldWitness` reads the session keyboard state and the HID system
  state. `Fixtures/KeyWitness` records the keys that reach an app.

## Done when

- A new Taskfile task runs the V cases in one clone of the prepared launcher
  image, on the signed bundle, with independent witnesses. One run passes.
<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test run -->
- On the process route in Zed, Start opens the tab switcher, and Step moves
  the highlight. Confirm switches the tab, and Cancel leaves the tab
  unchanged.
- On the process route, the run covers each end that Koine chooses. These are
  a change of the front app, the inactivity bound, a revocation and an orderly
  stop. Each end leaves the tab unchanged.
- With Zed in front, the run repeats the four ends on the session route.
- After each end on either route, the hold witness reads the session keyboard
  state clear.
- At a change of the front app, the key witness records no key on the process
  route. On the session route, it records the release of Control and no other
  key.
- The run reads the disclosure in the three grant views and after a restart.
  It records how Zed behaves in the background.
- A verification record holds the procedure, the evidence and what the run
  does not claim.
- The trace rows "Dia" and "Interruption and cleanup" of
  `docs/specs/workflow-providers.md` link the evidence.
- The leaf lists each case that the V run defers, for the release leaf to
  file.

## Notes

- Run each VM witness and its action in one guest script with a guard
  directory, under `/bin/bash` 3.2. Fail the run when the watch did not span
  the action.
- Never run a GUI test on Antony's Mac. This leaf runs in a VM only.
