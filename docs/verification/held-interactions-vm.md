# Held interactions: VM acceptance

This record is the V seam of held interactions. Koine 0.9.0 bundles input
release 1.1.0, which serves the five hold operations on two routes. A client
with `input:control` holds Control down in an app across several steps, as for
a list of recent tabs. The run accepts the happy path in Zed on the signed
bundle, in one clean VM.

**The accepted run passed every step.** On the process route, Start opened
Zed's tab switcher, and Step moved the highlight forwards and back. Confirm
switched the tab, and Cancel left the tab unchanged.

**Each end that Koine chooses left the tab unchanged, on both routes.** The
four ends are a change of the front app, the inactivity bound, a revocation and
an orderly quit. After each end, the hold witness read both keyboard states
without Control. A later call reported the end with its reason. At a change of
the front app, the key witness recorded no key on the process route. On the
session route, it recorded the release of Control and no other key.

**The disclosures hold.** The create-grant view, the request view and the grant
list showed the served `input:read` and `input:control` texts. The
`input:control` text states the reach of a hold. After a restart, the grants
were unchanged, and the grant list showed the same texts.

The transcript is
[held-interactions-20261205T042814.log](held-interactions-vm/held-interactions-20261205T042814.log).
The design is "Holds" in [the app input spec](../specs/app-input.md). The N
seam is [held-interactions-compatibility.md](held-interactions-compatibility.md),
and the probe of the two routes is [hold-probe.md](hold-probe.md).

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test run -->
The notarised 0.9.0 bundle passed the same run again, with five other release
checks ([Release checks on the notarised bundle](#release-checks-on-the-notarised-bundle)).

## Procedure

```sh
task app:vm-verify-held-interactions   # scripts/vm-verify-held-interactions.sh
```

The task starts a clone of the prepared launcher image
(`task launchers:prepare`). That image holds Zed past its first run. The task
installs the signed `Koine.app` in the clone. It posts no event on the host,
and it never starts the application there.

Koine never witnesses its own holds. A tool that shares no code with Koine
reads each effect:

- `Fixtures/HoldWitness` samples the session keyboard state and the HID system
  state, with a wait of 10 milliseconds between samples. It also records each
  front app. After its
  watch, it reads both states and the front app once more.
- `Fixtures/KeyWitness` is an app that records each key event that reaches
  it, with its flags and the source process.
- `Fixtures/WindowIdentityProbe` names the front app and gives the frame of
  Zed's window.
- OCR of the guest screen reads Zed. While the switcher is open, Zed's editor
  shows the highlighted file. After the switcher closes, it shows the active
  file. The run counts the file names in the switcher as its rows.

Each file holds one word, so the word names the file. `alpha.txt` holds
Kilimanjaro, `bravo.txt` holds Matterhorn and `charlie.txt` holds Everest.

The guest script `scripts/vm-held-interactions-guest.sh` runs one action of a
hold while the hold witness watches. The watch starts before the action and
stops after a settle time, all in one guest command under `/bin/bash` 3.2. The
run fails unless the watch began before the action and ended after it. The
TestAnyware agent can report a complete command as timed out, and the host then
repeats it. So each action takes a guard directory, and a repeat does nothing.

The guest client `scripts/vm-verify-app-input-client.py` knows only the
endpoint descriptor, a protected credential file and
`docs/design/input-operations.graphql`. It sends each operation with the text
of that file, unchanged. The process route uses `OpenZedTabSwitcher`, and the
session route uses `OpenRecentTabs`. Both hold Control and send Tab, and both
name Escape as the cancel chord.

A guest command can take 30 seconds to return, and an OCR read of Zed takes
several seconds. So the host cannot call within the 10-second bound. A renewer
in the guest therefore sends `KeepRecentTabsOpen` every 2 seconds, as a client
whose user reads the list. It stops when the hold ends or the run tells it to
stop.

1. **Disclosures.** A reading grant holds `koine:manage` and `input:read`. The
   served disclosures must be the eight texts of the bundled providers. Each
   view must show the served input texts. The `input:control` text must state
   the reach of a hold, its ends and the recovery after a crash.
2. **Grants.** A controlling grant holds `input:control`. Two more grants hold
   `input:control`, one for each revocation. A client asks for `input:read` and
   `input:control`, and the run approves the request in the window.
3. **Consent.** The run gives Koine its Accessibility consent in System
   Settings, as a user does. No permission dialog may show before the holds.
4. **Zed.** The run starts the key witness. Then it opens the three files in
   Zed and brings Zed to the front. Target capture under the reading grant must
   name Zed, with its pid in the reference.
5. **Confirm walk, process route.** Start must report `STARTED`, and Zed must
   show three rows with another file highlighted. Step forwards must move the
   highlight, and Step with Shift must move it back. Confirm must report
   `CONFIRMED` with the cleanup `SENT`. The switcher must close on the
   highlighted file.
6. **Cancel walk, process route.** After Start and one Step, Cancel must report
   `CANCELLED` with the cleanup `SENT`. The switcher must close on the start
   file.
7. **Ends, process route.** Each end runs on a hold that Start opened and one
   Step moved, with Zed in front. After the end, a Step must report `ENDED`
   with the reason and the cleanup below. Then Zed in front must show the start
   file with the switcher closed.
8. **Restart.** The orderly quit restarts Koine. After the restart, the grants
   must be unchanged, and the grant list must show the input texts again.
9. **Ends, session route.** With Zed in front, the run repeats the four ends.
10. **Zed in the background.** With the key witness in front, the run sends
    Start, Step and Confirm on the process route. It records what Zed shows,
    and the key witness must record no key. Then it brings Zed to the front
    and presses Escape with the keyboard of the VNC session.

| End | Action | Required |
| --- | --- | --- |
| Change of the front app | The guest opens the key witness, which comes to the front | `FRONT_APP_CHANGED`, `SENT`. On the process route, no key at the key witness. On the session route, one key, the release of Control |
| Inactivity bound | The renewer stops, and the guest waits 13 seconds | `INACTIVE`, `SENT`. Zed stays the front app |
| Revocation | The reading grant sends `koineRevokeGrant` for the grant that started the hold | `GRANT_REVOKED`, `SENT`. Zed stays the front app |
| Orderly quit | The guest sends Koine the quit Apple event, and Koine exits. The run starts Koine again | `KOINE_STOPPED`, `UNCONFIRMED` from the new run. Zed stays the front app during the quit |

During each hold on the process route, neither keyboard state may hold Control.
During each hold on the session route, both must hold Control. So each session
hold is the positive control of the hold witness. A clear read after an end
then comes from an instrument that can see a held Control.

The revocation goes through the management API, and the quit goes through the
quit Apple event. Koine's window or Command-Q would bring Koine to the front.
That change of the front app would end the hold before the revocation or the
quit.

## Run of 5 December 2026

The run used macOS 27.0.1 (26A434) in the guest, on a clone of the image
`koine-launchers-prepared`, with Zed 1.25.3. The host ran macOS 27.2.1
(26B131). The bundle carried CDHash `57b4bfb56d1050b7d3f396ab25a16959f15ff012`,
with the signature of Developer ID Application, Team ID TA43A4RUP3.

The bundle still reports version 0.8.0, because the release raises the
version. Its input provider reports version 1.1.0 and framework 1.2. It requires
`additional-capabilities-v1`, `grant-bound-lifetimes-v1` and
`input-disclosures-v1`. The bundle, the two scripts and the guest client had
the same SHA-256 digests before and after the run.

| Step | Observation |
| --- | --- |
| Disclosures | The served disclosures were the eight texts. Each of the three views showed the served input texts, and the `input:control` text stated the reach of a hold. |
| Consent | No consent dialog showed before the holds. |
| Zed | Zed showed Matterhorn with no switcher. Target capture named Zed with pid 1281. |
| Confirm walk | Start highlighted Everest in three rows. Step moved the highlight to Kilimanjaro, and Step with Shift moved it back to Everest. Confirm closed the switcher on Everest. |
| Cancel walk | Start highlighted Matterhorn, and Step moved the highlight to Kilimanjaro. Cancel closed the switcher on Everest, the start file. |
| Front change, process | The key witness came to the front and recorded no key. Zed showed Everest with no switcher, in the background and in front. |
| Inactivity, process | The renewer stopped. Zed stayed in front for the 13 seconds, and the switcher closed on Everest. |
| Revocation, process | Koine reported the grant `REVOKED`. Zed stayed in front, and the switcher closed on Everest. |
| Quit, process | Koine exited, and Zed stayed in front. The switcher closed on Everest. |
| Restart | The grants were unchanged, and the grant list showed the input texts again. |
| Front change, session | The key witness recorded one key, a `flagsChanged` event with key code 59 and no flags. Zed showed Everest with no switcher, in the background and in front. |
| Inactivity, session | The renewer stopped. Zed stayed in front, and the switcher closed on Everest. |
| Revocation, session | Koine reported the grant `REVOKED`. Zed stayed in front, and the switcher closed on Everest. |
| Quit, session | Koine exited, and Zed stayed in front. The switcher closed on Everest. |
| Dialogs | No consent dialog showed after the holds. At the end, both keyboard states held no flag. |

Every Start reported `STARTED`, and every Step reported `STEPPED`. After each
end, the later call reported the reason and the cleanup that the table above
requires. During every process hold, neither keyboard state held Control.
During every session hold, both held Control, and both were clear after each
end.

The run captured the screen at each read of Zed. The repository keeps 13 of the
captures in [held-interactions-vm](held-interactions-vm/). They show the
switcher during the Confirm walk, the closed switcher after Confirm, after
Cancel and after the session quit, and the three grant views.

### Observations

- **The source of the session release.** The key witness reported pid 2308,
  Koine's own process, as the source of the release of Control. The run
  records this value, and it requires none.
- **Zed in the background.** With the key witness in front, Start opened Zed's
  switcher with Kilimanjaro highlighted. Step moved the highlight to Matterhorn.
  Confirm reported `CONFIRMED` with the cleanup `SENT`, but the switcher stayed
  open on Matterhorn. Both keyboard states stayed without Control, and the key
  witness recorded no key.
- **Escape after the background walk.** With Zed in front again, the switcher
  was still open on Matterhorn. After a real Escape, the switcher closed, and
  the editor showed Matterhorn, not Everest.

So a process hold reaches Zed in the background, but the release of Control
does not commit the switch there. The probe found the same open switcher after
a change of the front app ([hold-probe.md](hold-probe.md)). The capture
[bg-confirm](held-interactions-vm/held-interactions-20261205T042814-bg-confirm.png)
shows the open switcher behind the key witness.

## Earlier run

[held-interactions-20261205T025804.log](held-interactions-vm/held-interactions-20261205T025804.log)
passed every step of the same procedure, in another clean clone. Its script
read the version of the input provider from a file that the provider does not
have, so that line reports an error. The script now reads the manifest of the
provider. Nothing else in the script changed. Its background walk showed the
same behaviour of Zed, with Kilimanjaro highlighted at Confirm and after
Escape.

## Release checks on the notarised bundle

Koine 0.9.0 shipped as the notarised bundle with CDHash
`f000ca8e40c8b478e7bf48dd98c868fef3fb5227`. Apple accepted submission
`53684ece-84d3-490b-90b5-086e50a7ce6e`, and the ticket is stapled. The zip of
the GitHub release has the SHA-256
`6c5678c6b5b289a933a6917eb4e42c5ebbf3c802142b880fddcdf2d4edc35ecd`.

The six release checks ran on that bundle on 2026-12-05. The held interactions check
ran in a clone of the launcher image, with macOS 27.0.1 (26A434). Four other
checks ran in clones of macOS 27.2.1 (26B131). The menu-bar check ran in a
clone of `testanyware-golden-macos-27`.

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test run -->
| Check | Result |
|---|---|
| `task app:vm-verify-held-interactions` | Every summary line of the accepted run passed again ([held-interactions-20261205T132643.log](held-interactions-vm/held-interactions-20261205T132643.log)). The guest read Koine 0.9.0 and input 1.1.0. The walk with Confirm switched the tab, and the walk with Cancel left it. Each of the eight ends left the tab unchanged and both keyboard states without Control. |
| `task app:vm-verify-release` | Passed (`release-20261205T132703.log`). |
| `task app:vm-verify-grant-workflows` | Passed (`grant-workflows-20261205T133415.log`). |
| `task app:vm-verify-notarized` | Passed (`notarized-20261205T134059.log`). The bundled desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2 were `ACTIVE` under quarantine. |
| `task app:vm-verify-disclosure` | Passed (`disclosure-20261205T134446.log`). Koine served eight disclosures, the two input disclosures among them. |
| `task app:vm-verify-menu-bar` | Passed (`menu-bar-20261205T134917.log`). This check is about the menu bar item of Koine itself. |

In the held interactions check, only the start tab of Zed differed from the
accepted run. The key witness again reported Koine's own process as the source
of the session release. Zed in the background again kept its switcher open
after Confirm.

The first attempt of the menu-bar check refused before it started a clone,
because `KOINE_TESTANYWARE_CLI` was not set. The second attempt passed. Every
other check passed on the first attempt. After each run, the bundle had the
same CDHash. The transcripts other than the held interactions transcript stay
in `.build/vm-verify` on the host that ran them.

## What this does not claim

- **Dia.** A fresh VM stops at Dia's work-email gate. The
  [scheduled test on Antony's Mac](held-interactions-host.md) walks Dia on the
  session route.
- **Other apps.** The run holds Control in Zed alone.
- **The end when the target quits.** The run does not end a hold with
  `TARGET_ENDED`. L tests cover that end. Issue
  [#47](https://github.com/Linkuistics/Koine/issues/47) holds the VM case.
- **A crash during a hold.** Koine stops only by its orderly quit in this run.
  The run does not walk the recovery that the disclosure states. Issue
  [#42](https://github.com/Linkuistics/Koine/issues/42) holds that run.
- **A revocation or a quit in Koine's window.** That window comes to the
  front, so the hold ends with `FRONT_APP_CHANGED` first. Issue
  [#47](https://github.com/Linkuistics/Koine/issues/47) holds this case.
- **The exact time of the inactivity bound.** The run waits 13 seconds with
  no call. It does not measure when Koine ends the hold after the 10 seconds.
  Issue [#47](https://github.com/Linkuistics/Koine/issues/47) holds the
  measurement.
- **A switch in Zed in the background.** Confirm there leaves the switcher
  open. Koine reports `CONFIRMED`, because it posted the release. Issue
  [#46](https://github.com/Linkuistics/Koine/issues/46) holds this case.
- **Another macOS release or keyboard layout.** The guest ran macOS 27.0.1
  with the US layout.
