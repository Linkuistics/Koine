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

## Decisions (running log)

- **The run revokes a grant through `koineRevokeGrant`, not in the window.**
  The reading grant holds `koine:manage`, and a guest client sends the
  mutation. The Settings window would come to the front, and that change of
  the front app would end the hold before the revocation.
- **The orderly quit is the quit Apple event.** Command-Q needs Koine in
  front, for the same reason. The event goes through `applicationShouldTerminate`,
  which stops the server and its providers. The run requires that the front app
  stays Zed during the quit.
- **A renewer in the guest renews each hold every 2 seconds.** A guest
  command can take 30 seconds to return, and an OCR read of Zed takes several
  seconds. So the host cannot meet the 10-second bound between two calls. The
  renewer is a client whose user reads the list, as the spec allows. The idle
  case stops it, and then it waits 13 seconds.
- **Zed is in front at each Start on both routes.** The front rule applies
  only after the target is the front app. So the process route needs Zed in
  front for its change of the front app. The record of Zed in the background
  is a separate walk.
- **Each session hold is the positive control of the hold witness.** The
  witness must read Control in the session keyboard state during the hold. So
  a clear read after an end comes from an instrument that can see a held
  Control.
- **The source process of the HID release is an observation.** The run
  requires one key at the key witness, the release of Control. It records the
  source process of that event, because no earlier run showed what macOS
  reports there.
- **The run confirms the switch only with Zed in front.** With the key witness
  in front, Start and Step reach Zed, but the release of Control commits
  nothing. Zed keeps its switcher open until the user brings it to the front.
  So the record states this as an observation, and the run requires no tab
  change there.
- **No adversarial review leaf follows this leaf.** The leaf adds a test run
  and its record. It changes no design and no served behaviour.

## Deferred cases, for the release leaf to file

- **The target quits during a hold.** The run does not end a hold with
  `TARGET_ENDED` in the VM. L tests cover that end.
- **A crash during a hold.** The run does not stop Koine without its orderly
  quit. So it does not walk the recovery that the disclosure states.
- **A revocation or a quit in Koine's window.** The window comes to the front,
  so the end is a change of the front app. The run uses the management API and
  the quit Apple event instead.
- **The exact time of the inactivity bound.** The run waits 13 seconds with no
  call. It does not measure when Koine ends the hold after the 10 seconds.
- **Zed in the background after Confirm.** The switcher stays open, and a
  later Escape with Zed in front leaves the highlighted tab active. A client
  cannot learn this from Koine's answer, which reports `CONFIRMED`.
- **The source process of the session release.** The key witness reports
  Koine's pid as the source of the release of Control. No contract states this
  value.
- **The notarised 0.9.0 bundle.** The run used the signed bundle, which still
  reports version 0.8.0. The release leaf runs the task again on the notarised
  bundle.
