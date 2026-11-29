# menu-bar-acceptance-k6

## Goal

Accept the app menu bar on the signed bundle with the N check and one
happy-path VM run.

## Context

- The precedent is the acceptance of app input. It is
  `docs/verification/app-input-compatibility.md`,
  `docs/verification/app-input-vm.md` and `task app:vm-verify-app-input`.
- `task compat:released-0.6.0` shows how the pairs build a released host from
  its tag. This leaf adds the same task for 0.7.0.
- The root brief holds the agreed V cases under its test seams.

## Done when

- The compatibility pairs pass. The new host loads the signed menus bundle,
  and the released 0.7.0 host refuses it before load.
- A new Taskfile task runs the V cases with independent witnesses, and one run
  passes. Its name stays apart from `app:vm-verify-menu-bar`, which checks the
  menu bar item of Koine.
- The V refusals include a press on an item with a submenu, which Koine
  refuses with `HAS_SUBMENU` and which opens no menu. No G test can hold such
  an item, so this run is the native witness of that refusal.
- A verification record holds the procedure, the evidence and what the run
  does not claim.
- The trace rows link the evidence.

## Notes

- Never press Sleep, Lock Screen, Log Out, Restart or Shut Down in the run.
- If a case needs Antony's Mac, ask him to schedule a host check. Until he sets
  the time, the leaf stays live.
- The probe record already holds the name `docs/verification/app-menus-vm.md`.
  Give the acceptance record another name, such as
  `docs/verification/app-menus-acceptance-vm.md`.
- `docs/specs/app-menus.md` holds the limits that the record states as not
  established.
