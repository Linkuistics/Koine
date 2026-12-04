# held-interactions-acceptance-k6

## Goal

Accept held interactions on the signed bundle with the N check, one happy-path
VM run and the scheduled test on Antony's Mac.

## Context

- The precedent is the acceptance of app input. See
  `docs/verification/app-input-compatibility.md`,
  `docs/verification/app-input-vm.md`, `docs/verification/app-input-host.md`,
  `task app:vm-verify-app-input` and `task app:host-check-app-input`.
- `task compat:released-0.7.0` shows how the pairs build a released host from
  its tag.
- The root brief holds the agreed V and H cases under its test seams. The
  section "Test seams" of `docs/specs/app-input.md` states them for the two
  routes. The VM run uses Zed on the process route for the walk and every end.
  With Zed in front, it repeats four ends on the session route. The host test
  uses Dia on the session route.
- `Fixtures/HoldWitness` of the probe reads the session keyboard state and the
  HID system state.
- `docs/verification/hold-probe.md` shows how Zed and Dia behave, with the
  session-route walks of `held-interactions-k3`.

## Done when

- The compatibility pairs pass. The new host loads the signed input bundle,
  and the released 0.8.0 host refuses it before load.
- A new Taskfile task runs the V cases with independent witnesses, and one run
  passes. It covers each end that Koine chooses and the key witness at a
  change of the front app. It reads the disclosure in the three grant views
  and after a restart.
- On the session route, the run covers a change of the front app, the
  inactivity bound, a revocation and an orderly stop. After each end on either
  route, the hold witness reads the session keyboard state clear. At a change
  of the front app on the session route, the key witness records the release
  of Control and no other key.
- Antony approved the procedure and the actions of the host test, and he set
  its time. The test ran at that time, and it passed.
- A verification record holds the procedure, the evidence and what the runs
  do not claim.
- The trace rows link the evidence.
- The leaf lists each case that acceptance defers, for the release leaf to
  file.

## Notes

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test run -->
- The host test does one walk with Confirm and one with Cancel in Dia. It
  leaves Antony's installed Koine, its grants and his apps as it found them,
  as the host check of Koine 0.7.0 did.
- Until Antony sets the time, the leaf stays live. Ask him, and finish the
  turn while you wait.
- Run each VM witness and its action in one guest script with a guard
  directory, under `/bin/bash` 3.2.
