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

## Decisions (running log)

**Source and method.** The graph index did not connect in this session, so
the work reads the sources directly. The patterns are the acceptance of app
input (`1a56052f`) and the probe run `scripts/vm-check-app-menus.sh`.

**The released 0.7.0 tree.** `scripts/released-0.7.0.json` pins tag `v0.7.0`,
commit `fd0686960a16`. `task compat:released-0.7.0` builds it in its own tree.
That task builds desktop and workspace alone, so `build-compat-pairs.sh` also
builds the 0.7.0 input provider with the 0.7.0 scripts. Then the sealed root
of the bundled case holds the three bundles of the 0.7.0 application.

**The per-user host keeps input reserved-only.** The 0.7.0 tree defines its
"production" selection host with input reserved-only, so no host of that tree
carries the shipped catalogue verbatim. The released tree stays unedited. So
the per-user case checks that the menus entry of the sealed catalogue is the
shipped entry. It also checks that input is the only other difference.

**The compatibility pairs passed.** `compat:verify` ran 48 cases on
2026-11-29, in debug, with no failed check. The new host served menus 1.0.0
under the 0.8.0 profile, and both controls turned red. The 0.7.0 headless host
refused menus 1.0.0 as `unexpected-bundled-candidate`, and its input 1.0.0
still answered. The 0.7.0 selection host refused it as `reserved-only`. The
two catalogue checks turned red on two mutated copies of the sealed catalogue.

**The V run.** `task app:vm-verify-app-menus` runs
`scripts/vm-verify-app-menus.sh`. Fixtures/AppMenuProbe is the independent
reader. `scripts/vm-verify-app-menus-check.py` projects its tree onto Koine's
item fields by the rules of the contract, written again from the text. A dry
test on the probe's trees agreed, and a mutated item, another app and a path
with two matches each failed. Each Koine call runs with the menu witness in
one guest command (`scripts/vm-app-menus-accept-guest.sh`), which records the
start and the end of the call.

**Choice of presses.** The background press with TextEdit in front is Safari
New Tab, because Safari stayed in the background in the probe. TextEdit New
goes to TextEdit in the background with Safari in front. Finder takes Show
Path Bar in front, because New Finder Window brings Finder to the front by its
own reaction. The disabled refusal is the same Show Path Bar in the
background, and the later press of the same reference in front is its
control. The fresh press of the Open Recent entry is the control of the
refusal of the replaced entry.

**Two stale controls of the VM conformance check.** `menus-read-k4` moved
`scripts/vm-verify-conformance.sh` to the 0.8.0 profile, but two controls of
`scripts/conformance-lib.sh` still assumed that no host serves menus. That is
the same repair that `app-input-acceptance-k6` made for input.

The field-order
control now lets the menus fields stay between input's and workspace's. The
unserved provider of its profile control is now `iterm`. Five menus controls
hold the front target root, the read of the app menu bar, each press root and
one press outcome.

A local stand-in showed that each control changes the 0.8.0
design, and that the field-order control still changes each older design. A
mutated pattern changed nothing.

**The first V run stopped at two faults of the script.** In
`app-menus-acceptance-20261129T163312.log`, the disclosure steps, the six app
reads and the two presses in the background passed. Each read agreed with the
probe, and the witness saw no menu open and no front change. Two faults were
the script's own:

- The `AppleMenu` operation asks for no shortcut, but the comparison read one.
  It now compares the fields that the operation asks for. Offline, the same
  read then agreed with its tree, and the tree of another app failed.
- Finder in that clone showed its path bar, so its View menu listed "Hide
  Path Bar". The run now takes the title that the read lists, and it expects
  ShowPathbar to become 1 from "Show Path Bar" and 0 from "Hide Path Bar".

**The second V run met a title that follows the front state.** In
`app-menus-acceptance-20261129T171204.log`, every step passed up to the
press of the path bar item in front. With ShowPathbar absent, Finder titled
the item "Hide Path Bar" in the background and "Show Path Bar" in front. So
the press of the background reference gave `CHANGED`, as the contract
requires. The client read again, and the script then looked for the old
title. The script now takes the title again from the fresh read.

**The third V run met a slow Safari.** In
`app-menus-acceptance-20261129T174639.log`, the first read of Safari in the
background failed after 2,120 ms with "The app did not answer in time. Read
again." One element did not answer within its timeout of 2 s.

The contract
lists this limit, and the client reads again. Run 2 of the probe saw the same
slowness of Safari. So the script now records such a failure, checks that the
failed read was passive too, waits 10 s and reads once more. The result
lists each recorded failure. This is a candidate for an issue, not a refusal
of the happy path.

**The fourth V run stopped at the client.** In
`app-menus-acceptance-20261129T175757.log`, every step passed up to About
This Mac. That includes the refusals of the disabled item, the submenu and
the replaced entry, the control press of gamma.txt and both Window entries.

Koine refused the Apple menu press under menus control alone with HTTP 403,
as the machine contract states for a capability refusal. The client let
`urllib` raise on that status. It now prints the status and the body, as the
enrolment client does, and the check requires 403. A stub server showed the
client printing a 403 body, and the check failing on a 200 answer.

**The fifth V run is accepted.** `app-menus-acceptance-20261129T185924.log`
passed every step on the bundle with CDHash
`7bbba2732fdb2af66e708f1681eab46582cf8af7`, which was unchanged afterwards.
The six app reads and the Apple menu read agreed with the probe, and all 22
witnessed calls were passive. No read failed in time. The presses acted, and
the refusals gave `DISABLED`, `HAS_SUBMENU`, `CHANGED`, HTTP 403 and
`APPLE_MENU_ITEM` with no effect. About This Mac opened System Information
under both grants.

The record is
`docs/verification/app-menus-acceptance-vm.md`, and the compatibility record
is `docs/verification/app-menus-compatibility.md`. The trace rows link both.

**Candidates for issues.** The release leaf files them. The first is the
timed-out read of Safari in the background in the third run, a limit that the
contract states. The second is the path bar item that Finder retitles by the
front state, so a reference from a background read gives `CHANGED` in front.
The run accepts both behaviours, and neither breaks the happy path.
`task conformance:headless` passed with the changed library.

**The VM conformance check passed.** `task conformance:vm` passed in
`conformance-20261129T200049.log`. The signed bundle served the 0.8.0 design
exactly, with digest `73381709413c`, and its four candidates matched the pin.
Every control turned red, the five menus controls and the two repaired
controls among them.

**No review leaf follows.** This leaf is acceptance evidence, and its records
state what the runs do not claim. The adversarial read of the design is
`menu-bar-k8`. So this leaf cuts no `review-impl` step.
