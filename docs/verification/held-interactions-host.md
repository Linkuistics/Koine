# Held interactions: the scheduled test on Antony's Mac

This record is the H seam of held interactions. A VM cannot run Dia past its
account. So the signed Koine 0.9.0 candidate walked Dia's list of recent tabs
on Antony's Mac. It ran at the time that he set, with the procedure and the
actions that he approved.

**Both walks passed on the session route.** In the walk with Confirm, Dia
opened its list, and the highlight moved forwards and back. Dia switched to
the highlighted tab when Koine released Control. In the walk with Cancel, the
list closed on Escape, and Dia kept its tab. After each walk, the hold witness
read both keyboard states without Control.

**The Mac is as the test found it.** The Koine data directory is identical to
its state before the test, file by file. The temporary grant is gone with the
candidate's other changes. The candidate is no longer registered with Launch
Services. The installed Koine 0.8.0 is unchanged, and it stays closed, as it
was before the test. iTerm is in front again.

The design is "Holds" in [the app input spec](../specs/app-input.md). The V
seam is [held-interactions-vm.md](held-interactions-vm.md), and the probe of
the two routes is [hold-probe.md](hold-probe.md).

## Procedure

```sh
KOINE_HOST_CHECK=approved mise exec -- task app:host-check-held-interactions -- <phase>   # scripts/host-check-held-interactions.sh
```

The task builds the hold witness and the keystroke probe into
`.build/hold-probe`. Each phase refuses unless `KOINE_HOST_CHECK=approved`.
Antony acts between the phases.

1. **`record`** reads the installed Koine, the candidate, the front app and Dia.
   It reads the consent of the terminal and both keyboard states. It changes
   nothing.
2. Antony quits the installed Koine, if it runs.
3. **`backup`** writes a SHA-256 manifest of the Koine data directory. Then it
   copies the directory beside itself.
4. **`launch`** opens the candidate from `.build/app/Koine.app`. The candidate
   has the identifier and Team ID of the installed Koine. So the Accessibility
   consent of the installed Koine covers it.
5. **`enrol`** requests a grant for `input:read` and `input:control`. Antony
   approves it in the candidate's Settings window.
6. **`walk confirm`** and **`walk cancel`** each run one walk. The steps of a walk
   follow this list.
7. **`front`** brings the first front app to the front again.
8. Antony quits the candidate.
9. **`restore`** puts the copy back into the data directory, and the manifest
   must match. It deletes the copy and unregisters the candidate from Launch
   Services. It opens the installed Koine only if that Koine was running
   before.

<!-- tc: depart synonym-rotation because "Launch Services" is the name of a macOS service, not the action "start" -->
A walk reads the consent of the terminal first, without a dialog. Both
keyboard states must be clear. The walk brings Dia to the front and waits 3
seconds, because a switch of Space animates after the activation. The tab
witness records the front tab. Target capture under the grant must name Dia.
Then the hold witness starts its watch, and the client sends these calls 3
seconds apart:

| Walk | Calls | Required |
| --- | --- | --- |
| Confirm | Start, Step forwards, Step back, Confirm | `STARTED`, `STEPPED`, `STEPPED`, then `CONFIRMED` with the cleanup `SENT`. The front tab of Dia changed |
| Cancel | Start, Step forwards, Cancel | `STARTED`, `STEPPED`, then `CANCELLED` with the cleanup `SENT`. The front tab of Dia did not change |

The client is `scripts/vm-verify-app-input-client.py`. It sends the text of
`OpenRecentTabs`, `NextRecentTab`, `PreviousRecentTab`, `ChooseRecentTab` and
`LeaveRecentTabs` from `docs/design/input-operations.graphql`, unchanged.
Start holds Control on the `SESSION` route, sends Tab and names Escape. The
calls come 3 seconds apart, so each comes before the inactivity bound of 10
seconds, and no renewal is necessary.

Koine never witnesses its own holds. Two tools from `Fixtures/HoldWitness`
read each effect, and they post nothing:

- The watch samples the session keyboard state, the HID system state and the
  front app, with a wait of 10 milliseconds between samples. The walk fails
  unless the watch began before Start and ended after the last call. The
  session state must hold Control during the hold, so each walk is the
  positive control of the witness. Dia must stay the front app.
- The tab witness reads the front tab of Dia through Accessibility. It keeps
  an HMAC of the window title, and the index and frame of the selected tab. It
  logs only whether a title is present, the number of tabs, the selected index
  and whether the tab changed. It never logs a title.

The keystroke probe reads the consent of the terminal and both keyboard
states. In this test, it posts nothing. Only the candidate posts events.

If a walk stops with the hold open, the exit trap asks Koine to cancel the
hold. If a keyboard state still holds Control after that, the trap prints the
recovery that the disclosure states. Press Escape in Dia, and then press and
release Control.

## Run of 5 December 2026

The test ran from 13:15 to 13:18 on macOS 27.2.1 (26B131), with Dia 1.60.1.
Antony set the time with "now", and he approved the procedure as written. The
candidate carried CDHash `57b4bfb56d1050b7d3f396ab25a16959f15ff012`, the bundle
that the accepted VM run used. Its version still reads 0.8.0, because the
release leaf sets 0.9.0. The installed Koine was 0.8.0, with CDHash
`9194a47a08c8b33b58f983db10aebcacc5e486d5`, and it was not running. The
transcript is
[`host-check-20261205.log`](held-interactions-host/host-check-20261205.log).

| Step | Observation |
| --- | --- |
| Before the test | The installed Koine was not running. iTerm was in front. Dia ran as pid 4885. The terminal held Accessibility consent and posting access. Neither keyboard state held Control. |
| Copy | The data directory held 36 files. The copy matched the manifest. |
| Candidate | The candidate opened as pid 76616 and wrote its endpoint. |
| Grant | Antony approved `k11-host-check`, with the comparison code ACSW-NMG8. The grant held `input:control` and `input:read`. |
| Walk with Confirm, 13:16 | Target capture named Dia, `company.thebrowser.dia`, pid 4885, `ADDRESSABLE`. Koine reported `STARTED`, `STEPPED`, `STEPPED`, and then `CONFIRMED` with the cleanup `SENT`. The watch took 769 samples. Both keyboard states held Control during the hold, and Dia stayed in front. After the walk, neither state held Control. The selected tab moved from index 32 to 31. Antony answered "yes, worked perfectly" when asked whether the list opened, whether the highlight moved forwards and back, and whether Dia switched tabs. |
| Walk with Cancel, 13:17 | Target capture named Dia again. Koine reported `STARTED`, `STEPPED`, and then `CANCELLED` with the cleanup `SENT`. The watch took 572 samples. Both keyboard states held Control during the hold, and Dia stayed in front. After the walk, neither state held Control. The selected tab stayed at index 31. Antony answered "worked" when asked whether the list opened, whether the highlight moved, and whether the list closed on Escape without a switch. |
| Front app | iTerm came to the front again. |
| Restore | The candidate changed `grants.sqlite`, and it staged its desktop, input, menus and workspace bundles. After the restore, the manifest matched the record. Neither Koine was running, and neither keyboard state held Control. |

After the restore, a separate read of the data directory matched the manifest
again. Launch Services listed `/Applications/Koine.app` and a candidate from
another working tree, `Koine.gh-issue-15`. The test never opened that
candidate. The test did not record the registrations of Launch Services at the
start, so this record cannot say when that registration began.

## What this does not claim

- **The ends that Koine chooses, in Dia.** The test ran Confirm and Cancel
  only. The VM run covers a change of the front app, the inactivity bound, a
  revocation and an orderly stop, in Zed. The probe found that Dia switches to
  the highlighted tab when another app comes to the front during a session
  hold. So in Dia, the end at a change of the front app can change the tab.
  Issue [#46](https://github.com/Linkuistics/Koine/issues/46) holds this case.
- **The process route in Dia.** The probe found that Dia reads the session
  keyboard state for its list, so a process hold cannot open it.
- **The other rows of Dia.** They wait with issue #7.
- **A crash during a hold.** The test did not walk the recovery that the
  disclosure states. Issue [#42](https://github.com/Linkuistics/Koine/issues/42)
  holds that run.
- **The notarised bundle.** The candidate is the signed bundle that `task app`
  builds. The notarised 0.9.0 bundle passed the
  [release runs](held-interactions-vm.md#release-checks-on-the-notarised-bundle)
  in VMs, and no test on Antony's Mac ran it. Issue
  [#48](https://github.com/Linkuistics/Koine/issues/48) holds that test and
  the registrations of Launch Services.
- **What Dia received.** The receipt `SENT` says only that Koine sent the
  events. The tab witness and Antony read the effect in Dia.
