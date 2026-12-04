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
