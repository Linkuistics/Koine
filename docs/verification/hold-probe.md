# Hold probe: route A for a held modifier

This record is the probe of leaf hold-probe-k2, before the design of held
interactions. A hold keeps a modifier down in a target app across several
posts. Route A sends each post into the event stream of the target with
`CGEventPostToPid`. The other route is the HID event tap. It holds the
modifier for the whole session, so every app sees it.

The probe asks one question for each app. Does the app follow the Control
events in its own event stream, or does it read the session keyboard state?
Route A changes the stream of the target only. The session state stays
without Control.

**Zed follows its own event stream.** A route A hold opened Zed's tab
switcher, and Tab and Shift-Tab moved the highlight. The release of Control
committed the highlighted tab in 10 of 10 walks in VM run 4. Each route A post
left the session state and the HID system state without Control.

**A mouse event or an activation before the Tab stops the commit.** In the
first exploration and in VM run 1, the release left the switcher open. Zed's
source names two events that clear a held Control in Zed: a mouse event and an
activation. In VM run 5, a pointer move before the Tab left the switcher open
on the release in 3 of 3 walks. An activation of Zed before the Tab did the
same. A pointer
move after the Tab changed nothing, and the release committed in 3 of 3.

**Dia does not follow its own event stream for a hold.** On Antony's Mac,
route A delivered Control-down, Control-Tab and the release to Dia. Each
Control-Tab switched tabs at once, as a quick tap does, and Dia showed no
recent-tab list. The same walk at the HID event tap showed the list, moved the
highlight, and switched tabs on the release. So Dia reads the event's flags for
the action of the key, and a global keyboard state for the hold. Route A
cannot hold Control in Dia.

**The session route serves Dia.** The design leaf held-interactions-k3 chose
two routes. On the session route, Control goes down and up at the HID event
tap, and every chord goes to the target alone by route A. On 5 December, that
walk opened Dia's list, moved the highlight and committed on the release.
Escape to Dia alone before the release left the tab unchanged. When another
app came to the front during the walk, Dia committed the highlighted tab
itself.

## The probe

`Fixtures/KeystrokeProbe` posts the parts of a hold as Modaliser's
`KeystrokeEmitter` builds them:

| Command | Events |
| --- | --- |
| `hold-down <pid\|hid> ctrl` | The Control key-down event, alone. |
| `hold-step <pid\|hid> ctrl <chord>` | The chord, with the Control flag on each event. The chord modifiers that are not held get their own key events around it. |
| `hold-up <pid\|hid> ctrl` | The Control key-up event, with no flags. |
| `keystate` | The consent of the process, the session state, the HID system state and the front app. It posts nothing. |

`pid` posts by route A. `hid` posts at the HID event tap, and only the VM
control walk uses it. Each answer holds the posted events with their flags,
the start time and the end time.

Three witnesses share no code with the probe:

- `Fixtures/HoldWitness` samples the session state, the HID system state and
  the front app every 10 ms during each post. A check fails unless the watch
  began before the post and ended after it.
- In the VM, OCR reads Zed's switcher and the word in the editor. Zed previews
  the highlighted tab. So the word names the highlighted tab while the
  switcher is open, and the active tab after it closes.
- `Fixtures/KeyWitness` records each key event that reaches it while it is in
  front, with the event flags and the class property `NSEvent.modifierFlags`.

On the host, `HoldWitness tab` reads Dia's front tab through Accessibility. It
keeps an HMAC of the window title and the index and frame of the selected tab.
The key is random, and it stays in a file with mode 600. The witness logs only
whether a title is present, the number of tabs, the selected index and whether
the tab changed. It never logs a title.

## Zed's source

The citations are from Zed 1.25.3, the version in the VM.

- [`TabSwitcher::new`](https://github.com/zed-industries/zed/blob/v1.25.3/crates/tab_switcher/src/tab_switcher.rs#L181-L185)
  keeps `window.modifiers()` as `init_modifiers` only when that value holds a
  modifier.
- [`handle_modifiers_changed`](https://github.com/zed-industries/zed/blob/v1.25.3/crates/tab_switcher/src/tab_switcher.rs#L199-L215)
  commits the highlighted tab when a modifier of `init_modifiers` goes up.
  With no `init_modifiers`, it does nothing.
- [`Window::modifiers`](https://github.com/zed-industries/zed/blob/v1.25.3/crates/gpui/src/window.rs#L3401-L3403)
  returns a field.
  [GPUI sets that field](https://github.com/zed-industries/zed/blob/v1.25.3/crates/gpui/src/window.rs#L5616-L5654)
  from each ModifiersChanged event and from each mouse event.
- [GPUI reads the platform modifiers](https://github.com/zed-industries/zed/blob/v1.25.3/crates/gpui/src/window.rs#L1999-L2006)
  when the window becomes active or inactive.
  [The macOS window](https://github.com/zed-industries/zed/blob/v1.25.3/crates/gpui_macos/src/window.rs#L1669-L1672)
  reads them from `[NSEvent modifierFlags]`.

Walk 7 shows that `[NSEvent modifierFlags]` stays 0 in the target during a
route A post. So route A serves Zed's switcher through its own
ModifiersChanged events. A mouse event or an activation replaces the field
with a value that holds no Control.

## The VM part

```sh
mise exec -- task fixture:hold-route-vm   # scripts/vm-check-hold-route.sh
```

The task starts one clean clone of the prepared launcher image
(`koine-launchers-prepared`, from task `launchers:prepare`). It never posts on
the host. It opens three files in Zed, and each holds one word: Kilimanjaro,
Matterhorn and Everest. Zed asks whether to trust the folder, and the run
clicks "Stay in Restricted Mode". The walks:

1. Route A: open, stay open for 5 s, Tab and Shift-Tab, then the release.
2. Control walk at the HID event tap: the same walk with a session-wide hold.
3. Route A: open, Tab, then Escape and the release.
4. Route A: a real Shift-F19 press and pointer moves during the hold. The VNC
   channel sends Shift only as the modifier of another key, and Zed binds no
   action to F19.
5. Route A: the hold while the key witness is in front and Zed is behind it.
6. Route A: the key witness comes to the front during the hold. Then the
   probe sends Escape and the release to Zed.
7. Route A: Control down, Tab and the release to the key witness, three
   times.
8. Route A: walk 1 ten times, to count the commits.
9. Route A: three cases, three times each. A pointer move over Zed comes
   before the Tab, or after it. Or Zed becomes active before the Tab.

Each route A post must leave the session state and the HID system state
without Control. Exit 3 means that Zed opened no switcher on the route A hold.
Exit 4 means that the HID control walk did not commit a tab.

### Runs of 4 December 2026

Each run used macOS 27.0.1 (26A434), arm64, and Zed 1.25.3. The transcripts
and captures are in [hold-probe/](hold-probe/).

| Run | Transcript | Outcome |
| --- | --- | --- |
| 1 | [hold-route-20261204T192806.log](hold-probe/hold-route-20261204T192806.log) | Walk 1: the route A release left the switcher open. Walk 2 committed. The run stopped at walk 4, because TestAnyware has no lone Shift key. |
| 2 | [hold-route-20261204T194218.log](hold-probe/hold-route-20261204T194218.log) | Walk 1 committed. The run stopped at walk 5 with a false failure. Its `grep` found no line in an empty log, and `pipefail` made that an error. |
| 3 | [hold-route-20261204T200435.log](hold-probe/hold-route-20261204T200435.log) | Walks 1 to 6 ran, and walk 1 committed. |
| 4 | [hold-route-20261204T205115.log](hold-probe/hold-route-20261204T205115.log) | Walks 1 to 8 ran. Walk 8 committed in 10 of 10. |
| 5 | [hold-route-20261204T220610.log](hold-probe/hold-route-20261204T220610.log) | Walks 1 to 9 ran. Walk 8 committed in 10 of 10. |

The observations of run 4:

| Walk | Observation |
| --- | --- |
| 1 | The release closed the switcher and showed the highlighted tab, Everest to Kilimanjaro. |
| 2 | The HID release closed the switcher and showed the highlighted tab. |
| 3 | Escape closed the switcher, and Zed showed the start tab again. The release changed nothing. |
| 4 | The real Shift-F19 closed the switcher, and Zed kept the highlighted tab. The Shift event did not hold Control, so `handle_modifiers_changed` committed the tab. The pointer moves changed nothing. |
| 5 | With the key witness in front, Zed opened its switcher and moved the highlight. The front app stayed the key witness. After the release, the switcher stayed open, and it stayed open when Zed came to the front. The key witness recorded no event. |
| 6 | The switcher stayed open while the key witness was in front. The key witness recorded no event from the probe. When Zed came to the front, the switcher was closed and the tab was unchanged. |
| 7 | In each of three tries, the key witness got the probe's Control-down, Tab and release with the Control flag on the events. `NSEvent.modifierFlags` was 0 at each Tab. |
| 8 | The release committed the highlighted tab in 10 of 10 walks. |

The observations of run 5 repeat those of run 4 for walks 1 to 8. Walk 9:

| Case | Release in three walks | Capture |
| --- | --- | --- |
| A pointer move over Zed before the Tab | The switcher stayed open, 3 of 3. | [w9-pointer-before](hold-probe/hold-route-20261204T220610-w9-pointer-before-1-release.png) |
| A pointer move over Zed after the Tab | The release committed, 3 of 3. | [w9-pointer-after](hold-probe/hold-route-20261204T220610-w9-pointer-after-1-release.png) |
| An activation of Zed before the Tab | The switcher stayed open, 3 of 3. | [w9-activation](hold-probe/hold-route-20261204T220610-w9-activation-1-release.png) |

So route A holds Control in Zed only until the next mouse event or activation
reaches Zed. Zed reads the held Control when its switcher opens, so an event
after the opening Tab has no effect on the commit. The record does not show
what disturbed run 1 and the first exploration. Their setups match those of
the later runs.

### Controls

- The HID walk shows that the hold witness sees a session-wide Control, and
  that Zed commits when the session state holds Control.
- Zed opened its switcher in every route A walk, so the posts reached Zed.
- The tab witness compared Safari's front tab in three states. It read no
  change with no switch, a change after Command-Shift-[, and no change after
  the switch back. A record taken while a page loads compares as changed, so
  each walk records a settled tab. The output is
  [tab-witness-safari-20261204.txt](hold-probe/tab-witness-safari-20261204.txt).

## The host part

```sh
KOINE_HOST_PROBE=approved mise exec -- task fixture:hold-probe-host -- <walk>   # scripts/host-hold-probe.sh
```

The task builds the three fixtures into `.build/hold-probe`. Each walk refuses
unless `KOINE_HOST_PROBE=approved`. Each walk brings Dia to the front, and it
refuses when Dia does not come to the front. Each walk is one command with
timed pauses. Antony watches Dia, and he reports after the walk ends, because
a reply typed into the terminal would take the front from Dia.

1. **consent** reads the Accessibility consent and the posting access of the
   terminal, without a dialog. It posts nothing.
2. **commit** opens the switcher, waits 5 s, and sends Tab and Shift-Tab with
   3 s between them. Then it sends the release.
3. **cancel** opens the switcher and sends Tab. Then it sends Escape and the
   release. The tab must stay unchanged.
4. **real-input** opens the switcher and waits 12 s. Antony presses Shift once
   and moves the pointer. Then the walk sends Escape and the release.
5. **front-change** opens the switcher, and the key witness comes to the
   front. Then the walk sends Escape and the release to Dia. The key witness
   must get no event from the probe.

**commit-hid** is the commit walk at the HID event tap. Control stays down in
the session for about 12 s. Each post must show Control in the session state,
with Dia in front. After the release, neither state may hold Control. Antony
keeps his hands off the keyboard and the mouse during the walk.

Dia can be in another Space. The switch to its Space animates after Dia comes
to the front. So each walk waits 3 s more, and it checks again that Dia is in
front.

**release** sends Escape and the release to Dia, as the recovery after a
failed walk. The exit trap sends the same events when a walk stops with the
hold open. No step types text or closes a tab.

### Run of 4 December 2026

The walks ran from 22:09 to 22:22 on macOS 27.2.1 (26B131), with Dia 1.60.1.
Antony set the time, and he approved each walk before it ran. Dia was in a
Space of its own, apart from the terminal. The transcript is
[host-20261204.log](hold-probe/host-20261204.log).

| Walk | Observation |
| --- | --- |
| consent | The terminal held Accessibility consent and posting access. Neither keyboard state held Control. No dialog appeared. |
| commit, 22:09 | Each post reached Dia, with Dia in front, and neither state held Control. The tab witness read no change. Antony: "I saw nothing change". The walk waited 2 s after the activation of Dia. |
| Control | Antony pressed Control-Tab by hand: "ctrl-Tab shows the recent tab list and switches to the next one on release". |
| commit, 22:19 | The walk now waited 3 s more for the switch of Space. Neither state held Control. The selected tab moved from index 32 to 31. Antony: "The recent tab window didn't appear, but it did change tabs back and forth". |
| commit-hid, 22:22 | Both states held Control during each post, with Dia in front. After the release, neither held Control. The selected tab moved from index 31 to 32. Antony: "The list appeared, the highlight moved and then moved back, then it disappeared." |

The first commit walk changed nothing that Antony saw. The second walk
differed only by the wait for the switch of Space. So the posts of the first
walk probably reached Dia during the switch, and the record does not count
that walk.

The other walks, cancel, real-input and front-change, did not run. Each needs
the recent-tab list open under route A, and Dia never opened it.

## The session-route walks

The design leaf held-interactions-k3 added four walks to the host script for
the session route. Each walk posts the press and the release of Control at the
HID event tap, while Dia is in front. It sends each chord to Dia alone with
`CGEventPostToPid`, with the Control flag. The walks prove that Dia follows
the steps of a session hold when they come by route A.

```sh
KOINE_HOST_PROBE=approved scripts/host-hold-probe.sh <walk>
```

1. **commit-session** holds Control and sends Tab. After 5 s it sends Tab,
   and after 3 s more Shift-Tab. Then it releases Control.
2. **cancel-session** holds Control and sends Tab twice, 3 s apart. Then it
   sends Escape to Dia and releases Control.
3. **front-change-session** holds Control and sends Tab. After 3 s, the key
   witness comes to the front. After 2 s more, the walk sends Escape to Dia
   alone and releases Control at the HID event tap. The walk fails when a
   probe event other than the release of Control reaches the key witness.
4. **release-session** sends Escape to Dia and releases Control at the HID
   event tap, as the recovery after a failed walk.

During each post, the hold witness requires Control in the session state. It
also requires Dia in front, until the key witness comes to the front in walk 3.
After each walk, neither keyboard state may hold Control. The exit trap of a
session walk sends Escape to Dia alone and the release at the HID event tap.

### Run of 5 December 2026

The walks ran from 00:50 to 00:53 on macOS 27.2.1 (26B131), with Dia 1.60.1.
Antony set the time with "now", and he approved the list of walks before they
ran. Each walk read the consent of the terminal first, without a dialog. The
transcript is [host-20261205.log](hold-probe/host-20261205.log).

| Walk | Observation |
| --- | --- |
| consent | The terminal held Accessibility consent and posting access. Neither keyboard state held Control. No dialog appeared. |
| commit-session | Both keyboard states held Control during each post, with Dia in front. After the release, neither held Control. The selected tab moved from index 32 to 31. Antony answered "yes" when asked whether the list opened and stayed open, whether the highlight moved, and whether Dia switched tabs. |
| cancel-session | Both keyboard states held Control during each post, with Dia in front. After the release, neither held Control. The tab witness read no change. Antony answered "yes" when asked whether the list opened, whether the highlight moved, and whether the list closed on Escape without a switch. |
| front-change-session | The key witness got one event from the probe: the release of Control, a flags-changed event with key code 59. After the release, neither keyboard state held Control. The selected tab moved from index 31 to 32, the highlighted recent tab. Antony: "the tab switched when the key witness came to the front". |

So Dia acts on the steps of a session hold that come by route A. The release
at the HID event tap commits, and Escape before the release cancels.

Dia commits the highlighted tab itself when it loses the front with its list
open. The commit came before the probe sent Escape, so no cleanup can prevent
it. Zed behaves otherwise: in VM walk 6, its switcher stayed open in the
background, and the Escape before the release kept the tab. So Koine keeps
the cancel chord on a change of the front app, and the spec states Dia's
commit as a limit.

## What the probe does not claim

- The VM part proves route A for Zed 1.25.3 on macOS 27.0.1. It proves no
  other app and no other version.
- The host part tests Dia 1.60.1 only, and only its recent-tab switcher. Dia
  may follow its own events for another hold.
- The session-route walks ran once each. They test no real key or pointer
  event during a session hold, and no app other than Dia.
- The record does not show which state Dia reads for the hold. The session
  state, the HID system state and `[NSEvent modifierFlags]` each lack Control
  under route A.
- The probe tests the switchers that commit on the release of a modifier. It
  does not test an app that reads `[NSEvent modifierFlags]` at the moment of
  a key. Walk 7 shows that such an app sees no Control under route A.
- Koine is not installed, and the probe tests no Koine code. The design of
  held interactions comes after this probe.
