# App input

**This design delivered app input in Koine 0.7.0, and it adds held
interactions in Koine 0.9.0. This tree serves target capture, chords, Space
switching and the five hold operations, with every end of a hold. The end on a
revocation uses provider framework minor 2.**

App input is the first input provider. Release 1.0.0 with schema 1.0.0
captures a target app, and it sends one chord to that app, in front or in the
background. It also switches between the desktops of Mission Control. Release
1.1.0 with schema 1.1.0 adds holds. A hold keeps modifier keys down in a target
app across several client calls, and Koine owns its cleanup. The design is in the
[input design](../design/input-schema.graphql), with
[example operations](../design/input-operations.graphql), and
`task design:app-input-check` checks both.

The [machine contract](machine.md) owns the transport, the grants, the errors
and the capability disclosures. The
[workflow providers spec](workflow-providers.md#authority-allocation) allocates
the authority of every workflow effect. This spec owns the input surface. The
[app input views](../design/app-input/index.html#discussion) draw its two flows
and its two routes. The
[held interactions views](../design/held-interactions/index.html#discussion)
draw the routes and the lifecycle of a hold.

## Problem

Modaliser sends a keyboard shortcut to the front app for each row of an app
screen. Antony's configuration has such rows for Safari, Finder, Zed, Zotero,
Obsidian and other apps. Its "Switch Space" row sends Control and a digit, so
that macOS switches to that Mission Control desktop. A Koine client needs both actions, under
grants that a person can give apart from window focus and menu invocation.

Modaliser posts each chord at the HID event tap. There, the chord goes to
whichever app is in front when macOS reads it. So a chord can reach another
app than the one that Modaliser checked. Antony ruled that a chord must reach
only its target. He also wants Koine to stand in for the computer use of an
LLM harness, which controls windows that are not in front.

Modaliser's Dia screen also has a group "Recent Tabs". It holds Control and
sends Tab, so that Dia shows its list of recent tabs. Its keys step through the
list. Return releases Control, and Dia switches to the highlighted tab. Escape
sends Escape to Dia and then releases Control, so Dia keeps its tab. A client
needs that walk, and Koine must clean up a hold that the client leaves.

## Solution

A client captures a target under `input:read`. Then it sends a chord to that
target under `input:control`, whether or not the target is the front app.
Koine posts the events of the chord into the event stream of the target
process with `CGEventPostToPid`. So a chord reaches only the target,
whichever app is in front. The one exception needs macOS to reuse the process
identifier of the target during the posts, as
[Sending a chord](#sending-a-chord) explains.

Space switching is a separate operation under `input:control` and
`desktop:control`. Koine posts Control and the digit at the HID event tap,
because macOS must catch the chord there. Before it posts, it reads the
shortcut setting and the Mission Control desktops. It refuses each case where
these reads show that the chord would reach the front app instead. The
[limits of Space switching](#limits-of-space-switching) name the cases that the
reads cannot show.

<!-- tc: depart synonym-rotation because "Confirm" names the operation that ends a hold, and "check" names a test before a post -->
A client starts a hold under `input:control`, steps it, and ends it with
Confirm or Cancel. Every chord of a hold goes into the event stream of the
target. On the process route, the held modifiers go there too. On the session
route, Koine posts the press and the release of the held modifiers at the HID
event tap. Dia needs that route, because it reads the session keyboard state.

Koine ends a hold as a cancel in four cases. Another app comes to the front, or
10 seconds pass without a call. The user revokes the grant, or Koine quits.
The section [Holds](#holds) explains each case.

Each refusal that sends nothing is an outcome of the receipt, as
`POINTER_BUTTON_HELD` is for the pointer nudge. A provider error carries a
kind and a message, and no reason that a client can read.

## Targets

### Target capture

An input target names one process incarnation. Two reads return one, and each
needs `input:read`:

- `inputFrontTarget` returns the front app. It is null when macOS reports no
  front app.
- `inputTarget(process:)` returns the process incarnation that the client
  captured, as `{ pid, startedAt }`. The identity follows the
  [capture decision](../adr/desktop-capture-preserves-the-process-incarnation.md).
  An absent process, a live process identifier with another start instant,
  or a process that is not an app is ordinary null.

A target gives the name and the bundle identifier of the app, its protection,
and a reference. The name is the localised name that macOS reports. When macOS
reports none, the name is the name of the executable. A client chooses its rows
by the bundle identifier, as Modaliser chooses a screen.

A target is always an app. Koine treats a process as an app when
`NSRunningApplication` reports it. So a command-line tool or another process
that is not an app gives null, and Koine never sends it a chord.

The reference is an input reference, `koine://input/target/<pid>/<start>`. The
start is the start instant in whole microseconds since the Unix epoch. The
reference names the incarnation, and Koine resolves it again on every use. It
is not a desktop reference, and the two cannot be converted. A target that is
protected has no reference.

### Protected targets

Koine refuses one protected target, Koine itself. It recognises Koine by the
process identifier of the Koine process, and by the bundle identifier of
Koine. It refuses Koine before it issues a reference, and again before it
sends a chord. A client can build an input reference for any incarnation, so
the second check is the one that holds.

Koine refuses itself because a chord to its Settings window could approve the
grant request of the client that sends it. Then `input:control` would give
every capability, and the capabilities would cover nothing.

Every other app is a target under the capabilities, as Antony ruled. A chord
can answer a consent, password or security prompt of macOS. It can change a
setting in System Settings, and it can act in a terminal or a password
manager. The `input:control` disclosure states this reach.

## Chords

A chord is one key with its modifier keys, such as Command-L.
`inputSendKeystroke(target:, key:, modifiers:)` sends one chord to one target
under `input:control`.

### The keys

The key is a value of `InputKey`. Each value names one key of the US ANSI
layout by its key code, as Modaliser's key table does. The table below omits
Modaliser's modifier keys and its alternative names. A modifier key alone is a
held key, which belongs to held interactions.

| Values | Key codes |
| --- | --- |
| `A` to `Z`, top row | Q 12, W 13, E 14, R 15, T 17, Y 16, U 32, I 34, O 31, P 35 |
| `A` to `Z`, middle row | A 0, S 1, D 2, F 3, G 5, H 4, J 38, K 40, L 37 |
| `A` to `Z`, bottom row | Z 6, X 7, C 8, V 9, B 11, N 45, M 46 |
| `DIGIT_0` to `DIGIT_9` | 1 18, 2 19, 3 20, 4 21, 5 23, 6 22, 7 26, 8 28, 9 25, 0 29 |
| Punctuation | `EQUAL` 24, `MINUS` 27, `RIGHT_BRACKET` 30, `LEFT_BRACKET` 33, `QUOTE` 39, `SEMICOLON` 41, `BACKSLASH` 42, `COMMA` 43, `SLASH` 44, `PERIOD` 47, `GRAVE` 50 |
| Other keys | `RETURN` 36, `TAB` 48, `SPACE` 49, `DELETE` 51, `ESCAPE` 53, `LEFT` 123, `RIGHT` 124, `DOWN` 125, `UP` 126 |
| Function keys | `F1` 122, `F2` 120, `F3` 99, `F4` 118, `F5` 96, `F6` 97, `F7` 98, `F8` 100, `F9` 101, `F10` 109, `F11` 103, `F12` 111 |

A key is a key position, not a character. With another keyboard layout, the
app can read another character for the same key. An unknown key is not a
value of `InputKey`, so GraphQL validation refuses the request before any
execution.

The modifiers are a list of `InputModifier` values: `CONTROL`, `SHIFT`,
`OPTION` and `COMMAND`. The list is a set. A value that it holds twice counts
once, and the order in the list does not matter.

### The events of a chord

Koine builds the events of a chord as Modaliser's `send-keystroke` builds them:

1. A key-down event for each modifier, in the order Control, Shift, Option and
   Command. Each event carries the flags of the modifiers that are down so far.
2. A key-down event and a key-up event for the key. Both carry the flags of
   every modifier of the chord.
3. A key-up event for each modifier, in the reverse order. Each event carries
   the flags of the modifiers that are still down.

So a chord has between 2 and 10 events, and it ends with every modifier
released. Each event comes from an event source with the combined session
state, as in Modaliser and the probe. Koine puts no tag in the events.

### The front app

The front app is the app that macOS reports as active. It receives the
keyboard. Koine reads it with `NSWorkspace.shared.frontmostApplication`, as
Modaliser does. The call is public. `inputFrontTarget` returns it, and a
Space switch reads it to refuse while Koine is in front. A chord does not read
it.

AppKit keeps the front app from the activation notices of macOS. So the value
that Koine reads can lag a change of the front app for a short time.

### Sending a chord

The provider acts in this order:

1. Without Accessibility consent or without posting access, it reports
   `os-permission` and sends nothing.
2. It resolves the target. A malformed or wrong-kind reference, an ended
   process or a process with another start instant raises `unavailable`.
   Koine sends nothing.
3. When the target is Koine, the outcome is `PROTECTED_TARGET`. Koine
   sends nothing.
4. When macOS does not report the process as an app, it raises
   `unavailable`. Koine sends nothing.
5. It creates every event of the chord. When macOS does not create one, it
   reports `failed` and sends nothing.
6. It posts every event in order with `CGEventPostToPid` to the target
   process, with no check between the events. The outcome is `SENT`.

Koine checks itself before it checks for an app. So it refuses its own process
by the process identifier, whether or not macOS reports that process as an app.

Every check comes before the first event, so no refusal can leave a modifier
down in the target. `CGEventPostToPid` reports no result, so Koine
cannot detect an event that macOS drops.

`CGEventPostToPid` names the process by its process identifier alone, without
the start instant. So the checks of steps 2 to 4 bind the posts only while
macOS keeps that process identifier for the target. If the target ends during
the posts, the remaining events go to a process identifier that no process
holds. They reach another process only if macOS first issues that identifier
to a new process.

macOS issues process identifiers in sequence, and it issues one again only
after it cycles through the whole range. In the
[PID-recycling diagnostic](../verification/retained-ax-binding.md), PID 781 came
back after 99,413 allocations. So between the checks and the last post, a new process
can take the identifier only if macOS cycles through the whole range. Koine
accepts this limit, as the
[public Accessibility decision](../adr/desktop-automation-uses-public-accessibility.md)
accepts process reuse.

Koine never brings the target to the front, and it never focuses a window
first. A client that wants another app in front uses a desktop operation under
its own grant. The app's own reaction to a chord is not a Koine effect. A
chord can make the app open or focus a window, or come to the front.

### What a chord reaches

A chord posted with `CGEventPostToPid` enters the event stream of the target
process, after the session event tap. The
[route probe](../verification/keystroke-route-vm.md) established four
consequences in a VM:

- Safari, Finder, Zed, Zotero and Obsidian acted on such a chord while in front.
- Finder in the background acted on Command-N. It opened a window and came to
  the front. The probe sent no other chord to an app in the background.
- A Control-2 sent this way switched no Space. So a chord skips the system
  shortcuts, and the operation needs no list of refused chords.
- A keyboard tap at the session level did not see the chord. So a tap at the
  session level, a client's tap included, does not see it.

The probe created no tap for the target process. The macOS SDK header says
that a per-process post enters before the taps for the target process, and
that the event passes through them. A process with the needed access can
create such a tap with `CGEventTapCreateForPid`. So a tap for the target
process sees the chord, whichever process created that tap.

### Limits of a chord

- **An app in the background acts in its own way.** It can ignore a chord,
  act on a window behind other apps, or come to the front. The front app does
  not receive the chord instead.
- **A tap for the target process sees the chord.** Only a tap at the session
  level misses it.
- **A reused process identifier.** If macOS issues the identifier of the
  target to a new process during the posts, that process can receive the rest
  of the chord.
- **The keys are US ANSI positions.** Another keyboard layout can give the
  app another character.
- **The receipt says only that Koine sent the chord.** It does not say what
  the app did.

## Holds

A hold keeps one or more modifier keys down in one input target across
several client calls. Dia's recent-tab walk is the first consumer.

In that walk, the client holds Control and sends Tab, and Dia shows its list
of recent tabs. Each Tab or Shift-Tab moves the highlight. When Control goes up, Dia switches to the
highlighted tab. Koine owns the hold and its cleanup. The client owns the
walk: its keys, its overlay and its labels.

The [held interactions views](../design/held-interactions/index.html#discussion)
draw the routes, the lifecycle and the grant binding.

### The operations

Five operations act on a hold. Each needs `input:control`, and each returns an
`InputHoldReceipt`.

| Operation | What Koine sends |
| --- | --- |
| `inputStartHold(target:, modifiers:, opening:, cancel:, route:)` | The press of each held modifier, then the opening chord. |
| `inputStepHold(hold:, chord:)` | One chord, with the held modifiers down. |
| `inputRenewHold(hold:)` | Nothing. It renews the inactivity bound. |
| `inputConfirmHold(hold:)` | The release of each held modifier. |
| `inputCancelHold(hold:)` | The cancel chord, then the release of each held modifier. |

The client names the held modifiers and the chords. So the operations serve
any app that acts on the release of a modifier. A chord of a hold is an
`InputChord`, a key with the modifiers that the chord adds to the held
modifiers. For Dia, Start holds Control, sends Tab and names Escape as the
cancel chord. A step is Tab, or Tab with Shift added.

Start names the cancel chord, so Koine knows its cleanup when it admits the
hold. The cleanup needs no authority beyond `input:control`, which Start
already needs.

### The routes

Each app receives its key events in its own event stream. macOS also keeps the
session keyboard state, which records the modifiers that are down for the whole
login session. An app can take the state of a modifier from either source.

The [hold probe](../verification/hold-probe.md) tested both apps of the walk.
Zed takes the state of Control from the events in its own stream. Route A, the
route of a chord, held Control in Zed and committed a tab in 10 of 10 walks.
Dia takes the state of Control from the session keyboard state. Under route A,
each Control-Tab switched the tab at once, and Dia showed no list. The same
walk posted at the HID event tap showed the list and committed on the release.

Then the [session-route walks](../verification/hold-probe.md#the-session-route-walks)
held Control at the HID event tap and sent every step to Dia by route A. Dia
showed its list, moved the highlight and committed on the release.

So a hold has two routes, and the client names one at Start with
`InputHoldRoute`. Antony chose this design on 2026-12-05.

| Event | `PROCESS` route | `SESSION` route |
| --- | --- | --- |
| Press and release of a held modifier | Into the event stream of the target, with `CGEventPostToPid` | At the HID event tap |
| Each chord: the opening chord, a step and the cancel chord | Into the event stream of the target, with `CGEventPostToPid` | Into the event stream of the target, with `CGEventPostToPid` |

On the process route, no event of a hold reaches another app, and the session
keyboard state does not change. The target can be in front or in the
background.

On the session route, the HID event tap delivers each press and release to the
front app. The session keyboard state records the held modifiers until the
hold ends. So every app sees them as down, and the keys and clicks of the user
carry them. A click becomes a Control-click, for example. No chord of a hold
goes to the HID event tap, so no chord reaches another app on either route.

A session hold needs the target in front. Otherwise the held modifier would act
on the front app instead of the target. So Start refuses a session hold on a
target in the background with `TARGET_NOT_FRONT`. Koine reads the front app in
the same turn of the main thread as the posts, as a Space switch does.

### The events of a hold

Koine builds the events of a hold as Modaliser's `KeystrokeEmitter` builds
them, in the order Control, Shift, Option and Command:

1. **The press.** A key-down event for each held modifier. Each event carries
   the flags of the held modifiers that are down so far.
2. **A chord.** The opening chord, a step and the cancel chord each have the
   same events. A key-down event comes first for each modifier that the chord
   adds and the hold does not hold. Next come a key-down and a key-up event for
   the key. Both carry the flags of the held and the added modifiers. Then a key-up
   event comes for each added modifier, in the reverse order. Each modifier
   event carries the flags of the modifiers that are down after it. The held
   modifiers stay down.
3. **The release.** A key-up event for each held modifier, in the reverse
   order. Each event carries the flags of the held modifiers that are still
   down.

Each event comes from an event source with the combined session state, as a
chord does. Koine puts no tag in the events.

### The hold reference

A hold reference has the form `koine://input/hold/<run>/<serial>`. The run is a
random identifier that Koine draws when it starts. The serial counts the holds
of that run from 1. A client passes the reference unchanged.

A hold reference is a bearer reference under `input:control`, as an input
reference is. A client with `input:control` that holds it can act on the hold.
Koine keeps at most one open hold. Koine keeps the end of the latest 256 holds
of its run.

Koine resolves a hold reference in this order:

1. A malformed or wrong-kind reference raises `unavailable`.
2. A reference of another run is a hold that ended when Koine stopped. The
   outcome is `ENDED`, with the reason `KOINE_STOPPED` and the cleanup
   `UNCONFIRMED`. Koine cannot tell an orderly stop from a crash.
3. A serial of this run that Koine no longer keeps, or never issued, raises
   `unavailable`.
4. A hold that ended gives the outcome `ENDED` with its end.
5. Otherwise the hold is open.

### Starting a hold

The provider acts in this order:

1. An empty list of held modifiers is an invalid argument. Koine attempts
   nothing.
2. Without Accessibility consent or without posting access, it reports
   `os-permission` and sends nothing.
3. It resolves the target as a chord does. A malformed or wrong-kind
   reference, an ended process or a process with another start instant raises
   `unavailable`.
4. When the target is Koine, the outcome is `PROTECTED_TARGET`.
5. When macOS does not report the process as an app, it raises `unavailable`.
6. When a hold is open, the outcome is `HOLD_OPEN`.
7. When the provider has the notice for the grant of the request, Koine
   records the new hold as ended with `GRANT_REVOKED`. The outcome is
   `ENDED`, and Koine sends nothing. The receipt holds the new hold reference
   and the end. The cleanup is `SENT`, because the end has no event to post.
8. On the session route, when the target is not the front app, the outcome is
   `TARGET_NOT_FRONT`.
9. It creates every event of the press and the opening chord. When macOS does
   not create one, it reports `failed` and sends nothing.
10. It opens the hold and starts the inactivity bound. It records whether the
    target is the front app. Then it posts the press and the opening chord in
    order, with no test between the events. The outcome is `STARTED`.

Steps 2 to 10 run in one turn of the main thread. Every refusal comes before
the first event. After `PROTECTED_TARGET`, `HOLD_OPEN` and `TARGET_NOT_FRONT`,
the receipt holds no hold reference.

### A call on an open hold

Step, Renew, Confirm and Cancel act in this order:

1. It resolves the hold reference. An ended hold gives `ENDED` with its end,
   and Koine sends nothing. This step needs no consent, so a client can learn
   a stored end while macOS withholds the consent.
2. Without Accessibility consent or without posting access, the call reports
   `os-permission`. Koine sends nothing, and the hold stays as it was.
3. It resolves the target again by its process identifier and its start instant. When
   the process has ended, Koine ends the hold with `TARGET_ENDED`, and the
   outcome is `ENDED`.
4. It compares the time of the call with the deadline of the
   [inactivity bound](#the-inactivity-bound). At or after the deadline, Koine
   ends the hold with `INACTIVE`, and the outcome is `ENDED`.
5. It reads the front app. When the target is in front, Koine records that the
   target has been in front. When another app is in front after that, Koine
   ends the hold with `FRONT_APP_CHANGED`, and the outcome is `ENDED`.
6. It creates every event of the call. When macOS does not create one, it
   reports `failed`, sends nothing and keeps the hold open.
7. It posts the events in order, with no test between them. The outcome is
   `STEPPED`, `RENEWED`, `CONFIRMED` or `CANCELLED`.

A step and a renewal renew the inactivity bound. A call that reports
`os-permission` or `failed` does not renew it. Confirm and Cancel end the hold
with the reasons `CONFIRMED` and `CANCELLED`, and their receipts hold the end.

When a call ends the hold at step 3, 4 or 5, Koine sends the cleanup of that
end, as [the next section](#how-koine-ends-a-hold) states. It sends no event
of the call. So `ENDED` says that the call sent none of its own events. It
does not say that Koine sent nothing.

Each call runs in one turn of the main thread, and so does each end that Koine
chooses. So an end never interleaves with the events of a call.

### How Koine ends a hold

Koine ends an open hold in five cases that the client did not choose. Four of
them end the hold as a cancel, so no cleanup of Koine commits a tab. An app can
still act on its own loss of the front, as Dia does.

| End | How Koine learns of it | What Koine sends |
| --- | --- | --- |
| `FRONT_APP_CHANGED` | `NSWorkspace.didActivateApplicationNotification` names another app, after the target has been in front. A call reads the front app too. | The cancel chord, then the release |
| `INACTIVE` | A timer on the main thread passes 10 seconds after the last Start, Step or Renew. A call compares its time with the deadline too. | The cancel chord, then the release |
| `GRANT_REVOKED` | The host calls `grantEnded(_:)` with the scope of the grant that started the hold. | The cancel chord, then the release |
| `KOINE_STOPPED` | The host calls `Provider.stop()` when Koine quits in order. | The cancel chord, then the release |
| `TARGET_ENDED` | `NSWorkspace.didTerminateApplicationNotification` names the target. A call resolves the target again too. | On the session route, the release. Otherwise nothing. |

The cancel chord always goes into the event stream of the target, so no Escape
reaches a newly active app. On the session route, the release goes to the HID
event tap, so the new front app can receive it. The
[requirements](../requirements/modaliser-workflows.md#requirement-bound-abandoned-interactions-and-clean-up-owned-effects)
allow that release of the modifiers that Koine holds, and nothing more.

The front case applies only after the target has been in front. So a process
hold on a target in the background ends by the other cases. If a client
activates its own app to show an overlay, Koine ends the hold. Koine never
brings the target to the front.

Each end records its cleanup:

- `SENT`: Koine posted every event of the end. `CGEventPostToPid` and the post
  at the HID event tap report no result, so Koine cannot see whether the app
  received them.
- `UNCONFIRMED`: Koine could not post every event of the end, or it cannot
  know whether it did. Koine still posts each event of the release that it can
  create. It lacks the posting access, for example, or macOS does not create
  an event.

A later call on the hold reports `ENDED`, the reason and the cleanup.

### The inactivity bound

The inactivity bound is 10 seconds after the last Start, Step or Renew. It
covers a client that crashes or disconnects, because Koine cannot see either.
A client whose user reads the list without a step calls Renew within each 10
seconds. So the bound measures whether the client still acts, not how fast the
user reads.

The bound is short because a session hold keeps a modifier down for the whole
session. In the probe, the steps of a walk were 3 and 5 seconds apart. The
descriptions of Start, Step and Renew state the bound.

Koine measures the bound on a clock that never runs backwards and that counts
the time while the Mac sleeps, as Swift's `ContinuousClock` does. The timer is
the usual signal of the end. But the main thread can run a call after the
deadline and before the timer. So each call compares its own time with the
deadline before it posts or renews, at step 4 of
[a call on an open hold](#a-call-on-an-open-hold). A call at or after the
deadline ends the hold as a cancel. It renews nothing, and it commits nothing.

### The grant binding

The input provider sees three of the four ends of the lifecycle itself. It
cannot see a revocation, because a `ResolutionRequest` carries no grant and the
host tells a provider nothing about one. So the provider framework adds two
members in minor 2, under the host feature `grant-bound-lifetimes-v1`:

- `ResolutionRequest.grantScope` is an opaque string for the grant that
  admitted the request. The host draws one random scope for each grant at the
  first admission of that grant in a run. It is not the identifier of the
  grant, and it confers no authority. A request of a principal without a grant
  has an empty scope. Every control field of a provider needs a grant, so
  every hold has a scope.
- `Provider.grantEnded(_ grantScope: String) async` tells a provider that the
  grant of that scope ended. After the store commits a revocation, the host
  calls it once on each started provider. The framework gives it a default
  that does nothing, so a provider built for minor 1 works unchanged.

The input provider records the scope with each hold. On the notice, it ends the
open hold of that scope with `GRANT_REVOKED`. It keeps the ended scopes for its
run. An empty scope names no grant, so the provider never keeps it as ended.
The host refuses each later request of a revoked grant before dispatch, as it
does for every grant.

The host draws the scope inside the authority boundary, in the same critical
section as the admission check. A revocation reads it in the critical section
of its commit. So the notice of a revocation carries the scope of every
request that the boundary admitted before that commit, as the
[machine contract](machine.md#grant-bound-lifetimes) states.

A Start that dispatch admitted before the revocation can still be in flight.
The [revocation contract](machine.md#mutation-preflight-and-revocation) lets
it finish. The notice and that Start each run in one turn of the main thread,
in either order:

- When the notice comes first, the Start finds its scope among the ended
  scopes, at step 7 of [starting a hold](#starting-a-hold). It reports
  `ENDED` with `GRANT_REVOKED`, and Koine sends nothing.
- When the Start comes first, it opens the hold and posts the press and the
  opening chord. The notice then ends that hold as a cancel.

So no hold of a revoked grant outlives the notice.

The lifecycle logic itself lives in the input provider, as one source module.
The menus provider can compile that module under its own module name for
context menus. The
[workflow providers spec](workflow-providers.md#targets-and-authority) allows
such private helpers.

The framework keeps no lifecycle logic, because its interface is a permanent
promise. The cleanup of each provider is also its own: a cancel chord for
input, and a native dismissal for menus. The
[interaction lifecycle decision](../adr/providers-own-interaction-lifecycles.md)
records this placement and the alternatives.

### The hold logic and its seam

The lifecycle is a pure state machine in the logic module of the input
provider. It keeps the open hold and the kept ends, and it takes one event at a
time. The events are a client call, a change of the front app, a time, a
revocation notice, an orderly stop and an ended target. Each time is a plain
duration on the continuous clock. The logic returns the receipt and the posts
to make. Each post names its events and its route.

The native part of the provider owns every effect and every source of change.
It reads the consent, resolves targets, observes `NSWorkspace`, runs the timer
and posts the events. It passes each read and the creation of the events to the
logic as a function. The logic calls each function only at its step. It feeds
each event to the logic in one turn of the main thread, and then it makes the
posts that the logic returned.

That boundary is the seam of the L tests. A test feeds plain events, with a
test clock, and it compares the posts and the receipts. It also records which
reads the logic made, so it shows the order of the steps. So no L test posts an
event, and no L test waits for a real timer.

The reference, the bound, the front rule and the kept ends are in one file,
`Logic/InteractionLifecycle.swift`, which names no type of the input provider.
The events of a hold, its cleanup and the order of its steps are in
`Logic/Hold.swift`.

### Recovery after a crash

An abrupt crash of Koine can leave a modifier down. On the process route, only
the event stream of the target holds it. On the session route, the session
keyboard state holds it, so every app sees it until the user presses and
releases that key.

The recovery is the same for both routes:

1. Press Escape in the target app. The app closes its list without a commit.
2. Press and release each held modifier, such as Control.

Koine keeps the state of a hold in memory only, so a restart replays nothing.
After a restart, a call with an older hold reference reports `ENDED` with
`KOINE_STOPPED` and `UNCONFIRMED`. The descriptions of Start and of
`UNCONFIRMED` state the recovery.

### Limits of a hold

- **A session hold reaches the whole session.** The keys and clicks of the user
  carry the held modifiers in every app until the hold ends. A click becomes a
  Control-click, for example.
- **An app can act on its own loss of the front.** Dia commits the highlighted
  tab when another app comes to the front during a walk, before Koine learns
  of the change. The cancel chord then reaches Dia after its list has closed,
  so the Escape can stop a page load. Zed keeps its switcher open in the
  background, and the cancel chord keeps its tab.
- **The race of a session hold.** The front app can change between the read of
  the front app and the post of the press. Then another app receives a lone press of the
  modifier. Koine ends the hold when the activation notice arrives.
- **The front app lags.** AppKit learns of a change of the front app from the
  activation notices of macOS. So an end on a change of the front app comes
  after the change.
- **A release of a session hold clears the modifier for the session.** The
  user can hold the same modifier key at that moment. The session keyboard
  state can then show it as up until the user presses it again.
- **The process route serves only an app that follows its own events.** In
  Zed, a mouse event or an activation before the opening chord clears the held
  Control, as the probe found.
- **One open hold.** A second Start reports `HOLD_OPEN` until the first hold
  ends. Issue [#43](https://github.com/Linkuistics/Koine/issues/43) holds
  several open holds.
- **Other input operations act during a hold.** Koine does not end a hold for
  a chord or a Space switch. A chord to the target releases its own modifiers,
  and its key events carry only its own flags. So an app that follows its own
  events, such as Zed, can act as on the release of the hold. A Space switch
  posts Control at the HID event tap, so it can clear a session hold of
  Control. The hold stays open until one of its ends. A client sends each
  chord of a walk with Step. Issue
  [#44](https://github.com/Linkuistics/Koine/issues/44) holds an end or a
  refusal before such a post.
- **A Start in flight at a revocation.** A Start that dispatch admitted before
  the revocation can open its hold before the notice arrives. The notice then
  ends the hold as a cancel. The press and the opening chord have already
  reached the target.
- **A reused process identifier.** The limit of a chord applies to each post of
  a hold.
- **The receipt says only what Koine sent.** It does not say what the app did.

## Space switching

`inputSwitchSpace(number:)` switches to Mission Control desktop 1 to 9. It
needs `input:control` and `desktop:control`. A Mission Control desktop is a
Space that Mission Control names "Desktop N". A full-screen app has a Space
too, but that Space is not a Mission Control desktop.

### The shortcut setting

The "Switch to Desktop N" shortcuts of Mission Control are the entries 118 to
126 of `AppleSymbolicHotKeys` in the preferences domain
`com.apple.symbolichotkeys`. Entry 117 + N is for Mission Control desktop N. Koine reads the entry
with `CFPreferencesAppSynchronize` and `CFPreferencesCopyAppValue`. It never
writes the domain.

The call is public. Apple does not document the domain or its entries, so the
[route probe](../verification/keystroke-route-vm.md#how-koine-can-read-the-shortcut-for-control-and-a-digit)
is the evidence for its form. An entry holds `enabled` and three parameters:
the character, the key code and the modifier mask. Koine compares the entry
more strictly than the probe did:

- An absent entry acts as a disabled one. An absent entry or a disabled one
  gives `SHORTCUT_OFF`. Koine reads no parameter of a disabled entry.
- The key code must be the key code of the digit in the key table above. The
  mask must equal 262144, which is Control and no other bit. Otherwise the
  outcome is `SHORTCUT_REMAPPED`. Koine ignores the character.
- An entry in another form is `failed`. Examples are an entry whose `enabled`
  is not a boolean, and an entry without three integer parameters.

The mask admits no other bit, because it can hold more modifiers than the four
that Koine posts. On Antony's Mac, the entries 7 and 8 hold the mask 8650752, which is Control
with the Fn bit 8388608. Koine posts no Fn flag. No evidence shows that macOS
ignores such a bit when it matches a shortcut. So Koine refuses the entry,
rather than post a chord that macOS may pass to the front app. In the probe
and on Antony's Mac, each enabled entry from 118 holds the mask 262144 exactly.

### The Mission Control desktops

No public interface counts the Mission Control desktops. Koine counts them with
the private SkyLight call `SLSCopyManagedDisplaySpaces`, as Antony chose.
SkyLight is the private framework of the macOS window server. In the
[route probe](../verification/keystroke-route-vm.md#how-koine-can-count-spaces),
the call gave the live desktops at once after each change.

Koine looks up `SLSMainConnectionID` and `SLSCopyManagedDisplaySpaces` with
`dlopen` and `dlsym` when it first needs them. The desktop provider looks up
its private window lookup in the same way. A strong link would stop the whole
provider from loading if a macOS release removed a symbol. When a symbol is
missing, Koine reports `failed` and posts nothing. Chords do not use the call.

<!-- tc: depart synonym-rotation because "display" here names a monitor, a noun, and not the action "show" -->
The reply holds an entry for each display, and each entry lists its Spaces
with a type. Type 0 is a desktop, and type 4 is a full-screen Space. Koine
counts the Spaces of type 0 on every display, in the order of the reply. It
skips every other type. A reply in another form is `failed`.

The preferences domain `com.apple.spaces` gives a count through a public call.
Koine does not use it, because Apple does not document its form. On Antony's
Mac it kept 19 display entries where SkyLight reported one. In the probe, its
current Space lagged.

### Switching

The provider acts in this order:

1. A number outside 1 to 9 is an invalid argument. Koine attempts nothing.
2. Without Accessibility consent or without posting access, it reports
   `os-permission` and posts nothing.
3. It reads the shortcut entry for the number. The outcome can be
   `SHORTCUT_OFF` or `SHORTCUT_REMAPPED`, and Koine posts nothing.
4. It counts the Mission Control desktops. When Koine cannot count them, it
   reports `failed` and posts nothing. When there are fewer than the number,
   the outcome is `NO_SUCH_DESKTOP`, and Koine posts nothing.
5. It creates four events: Control down, the digit down and up with the
   Control flag, and Control up. When macOS does not create one, it reports
   `failed` and posts nothing.
6. When Koine is the front app, the outcome is `PROTECTED_FRONT_APP`.
   Koine posts nothing.
7. It posts the four events in order at the HID event tap, with no check
   between them. The outcome is `POSTED`.

Steps 2 to 7 run in one turn of the main thread. AppKit updates the front app
only between such turns, so the front app that step 6 reads is the front app
at the posts.

With the shortcut on and the Mission Control desktop present, macOS takes the digit and
switches the Space. The front app then receives Control down and up only. The
receipt does not say that the Space changed.

The four events pass the session event tap, so a keyboard tap of a client sees
them. Their source process, `kCGEventSourceUnixProcessID`, is Koine. A client
that holds keys back in its own mode passes these events, or it ends that mode
before it calls the operation.

### Limits of Space switching

- **The race.** The shortcut setting or the Mission Control desktops can
  change in the instant before macOS reads the chord. Then the front app can
  receive Control and the digit.
- **A setting that macOS has not applied.** Koine reads what the preferences
  hold. A value written without the step that applies it can differ from what
  macOS does. The probe did not test this case.
<!-- tc: depart synonym-rotation because "display" here names a monitor, a noun, and not the action "show" -->
- **Several displays and full-screen Spaces.** Koine numbers the desktops of
  all displays in the order of the SkyLight reply. The probe had one display
  and no full-screen app, so it did not show how macOS numbers them. If macOS
  numbers them another way, the front app can receive Control and the digit.

## Authority, consent and failures

| Field | Capability |
| --- | --- |
| `inputFrontTarget`, `inputTarget` and every field of `InputTarget` | `input:read` |
| `inputSendKeystroke` and every field of `InputKeystrokeReceipt` | `input:control` |
| `inputSwitchSpace` and every field of `InputSpaceSwitchReceipt` | `input:control` and the additional requirement `desktop:control` |
| `inputStartHold`, `inputStepHold`, `inputRenewHold`, `inputConfirmHold`, `inputCancelHold`, and every field of `InputHoldReceipt` and `InputHoldEnd` | `input:control` |

Read does not imply control, and control does not imply read. A client that
holds a reference can send a chord with `input:control` alone. A capability
error on `inputSwitchSpace` carries `requiredCapabilities` as
`["input:control", "desktop:control"]`. Input declares no other additional
requirement.

The [additional capability rules](machine.md#additional-capability-requirements)
make the desktop provider an owner of the input contribution. If the desktop
provider is not admitted, the missing-owner cascade removes the whole input
contribution, the chords and the holds included.

A chord, a hold and a Space switch post events under the Accessibility
consent of Koine, as the media keys do. The probe established that `CGEventPostToPid`
needs posting access, as the post at the HID event tap does. So every
operation that posts checks `AXIsProcessTrusted` and
`CGPreflightPostEventAccess` before any step that can post. A call on a hold
resolves its hold reference first, because a stored end needs no consent.

Neither check asks for consent, and no operation calls
`CGRequestPostEventAccess`. So no new permission dialog appears. The error
names `accessibility`, and its message names the access that macOS withholds.
The target capture needs no consent.

| Condition | Result |
| --- | --- |
| A capture without `input:read`, a chord or a hold operation without `input:control`, or a Space switch without both control capabilities | `permission`, `capability`. Koine refuses before any effect. |
| An unknown key or modifier | GraphQL validation, or input coercion for a variable. No execution. |
| A number outside 1 to 9 at a Space switch | An invalid argument at the field's path, with no `kind`. Koine attempts nothing. |
| No Accessibility consent or no posting access, at a chord, a Space switch, a Start or a call on an open hold | `permission`, `os-permission`, `accessibility`. Koine sent nothing. |
| A malformed, wrong-kind or stale input reference, or a process that is not an app, at a chord | `unavailable`. Koine sent nothing. |
| A target that is Koine | The outcome `PROTECTED_TARGET`, with no error. Koine sent nothing. |
| An empty list of held modifiers at Start | An invalid argument at the field's path, with no `kind`. Koine attempts nothing. |
| A malformed or wrong-kind hold reference, or a serial that Koine no longer keeps | `unavailable`. Koine sent nothing. |
| A hold is open at Start, or a session hold on a target that is not in front | The outcome `HOLD_OPEN` or `TARGET_NOT_FRONT`, with no error. Koine sent nothing. |
| A call on a hold that had ended, a hold reference of an earlier run, or a Start after the notice of its grant | The outcome `ENDED` with the end, with no error. Koine sent nothing. |
| A call that ends the hold, because the target ended, the inactivity bound passed or the front app changed | The outcome `ENDED` with the end, with no error. Koine sent the cleanup of that end, and no event of the call. |
| An end that Koine could not post in full | The reason of the end, with the cleanup `UNCONFIRMED`. |
| The shortcut is off or absent, or it uses another key | The outcome `SHORTCUT_OFF` or `SHORTCUT_REMAPPED`, with no error. Koine posted nothing. |
| The Mission Control desktop does not exist | The outcome `NO_SUCH_DESKTOP`, with no error. Koine posted nothing. |
| Koine in front at a Space switch | The outcome `PROTECTED_FRONT_APP`, with no error. Koine posted nothing. |
| macOS does not create an event, a shortcut entry has another form, or Koine cannot count the Mission Control desktops | `failed`. Koine posted nothing. |
| No front app, or an absent or non-app captured process, at a capture | Null, with no error. |

The [provider authority decision](../adr/provider-authority-follows-effects.md)
allocates application input, holds and bounded Space switching to input. The
[desktop automation decision](../adr/desktop-automation-uses-public-accessibility.md)
covers the posting routes, the two routes of a hold, the shortcut read and the
count of Mission Control desktops.

## Versions and composition

Koine 0.7.0 shipped input 1.0.0. Koine 0.9.0 ships input 1.1.0 with these
versions:

- The application is 0.9.0. The input provider is release 1.1.0 with schema
  1.1.0, bundle `Input.koineprovider` and signing identifier
  `dev.antony.Koine.provider.input`. Schema 1.1.0 adds the five hold operations
  and their types, and it changes no definition of 1.0.0.
- The provider framework is minor 2. It adds `ResolutionRequest.grantScope`
  and `Provider.grantEnded(_:)`, as [the grant binding](#the-grant-binding)
  states. Its host feature is `grant-bound-lifetimes-v1`, and the loader maps
  that feature to minimum minor 2.
- The input manifest names framework major 1 with minimum minor 2. It requires
  `additional-capabilities-v1`, `grant-bound-lifetimes-v1` and
  `input-disclosures-v1`.
- `input-disclosures-v1` says that the native grant views and the management
  catalogue of the host state the `input:control` text of Koine 0.9.0, with the
  reach of a hold. The core advertises it beside its other features. The
  [host-feature decision](../adr/native-workspace-requires-disclosure-capable-host.md)
  requires such a feature for a wider disclosure.
- The released 0.7.0 and 0.8.0 hosts lack both new features, and they supply
  framework minor 1. So each refuses input 1.1.0 before load.
- Desktop and workspace stay at release 1.0.2 with schema 1.0.2. Menus stays at
  release 1.0.0 with schema 1.0.0. Each runs unchanged against framework minor
  2, because the new `Provider` requirement has a default.
- In canonical order, input composes between the desktop and menus providers.
  The signed application serves the conformance profile
  `core-desktop-input-menus-workspace-extension-host`, with input 1.1.0. The
  implementation brings its
  [composed schema](../design/desktop-input-menus-workspace-schema-extension-host.graphql)
  and the profile to input 1.1.0. A test holds the served composition to that
  file.

The `input:read` and `input:control` disclosures are in the machine contract,
under [capability disclosures](machine.md#capability-disclosures).

## Test seams

The seams are the four that Antony agreed for this grove:

- **L.** A test target `InputProviderLogicTests` feeds plain values to the pure
  input logic. Nothing sends an event. It covers the events of a chord in
  order, the key table and the set of modifiers. It also covers the refusal
  of Koine and the Space-switch checks, from plain shortcut entries and plain
  lists of Spaces with their types. A mask with an extra bit, such as the Fn
  bit, gives `SHORTCUT_REMAPPED`.
- **G.** `KoineServerTests` load the real input bundle and query it over
  loopback. Read-only and desktop-only grants cannot send a chord. Input
  control alone cannot switch a Space. A denied or revoked grant refuses. The
  tests cover the descriptions and the served disclosures.
- **G safety.** A G test calls the keystroke operation only where Koine
  refuses before it sends. A stale target and the Koine process are two such
  cases. No G test switches a Space.
- **N.** The compatibility tasks run the signed input bundle against the new
  host and the released 0.6.0 host. The new host loads it, and the 0.6.0 host
  refuses it before load.
- **V.** One TestAnyware VM run, with independent witnesses. It checks the
  disclosures, the 21 rows of Safari and Finder, and one row each in Zed,
  Zotero and Obsidian. With TextEdit in front, a chord reaches Safari in the
  background, and TextEdit does not change. The run also checks the refusals
  that the root brief lists. A scheduled check on Antony's Mac sends one
  harmless chord each to Dia and Telegram.

The L and G seams pass for target capture, chords and Space switching.
[InputProviderLogicTests](../../Tests/InputProviderLogicTests) hold the key
table, the events of a chord, the input reference, the protection of Koine and
the order of the steps. They also hold the Space-switch checks from plain
shortcut entries and plain SkyLight replies, for one display and for two.

[InputProviderTests](../../Tests/KoineServerTests/InputProviderTests.swift)
hold the authority, the descriptions, the served disclosures and the captures.
They send a chord only where Koine refuses before it sends. On a host without
Accessibility consent, each such send reports `os-permission` first. They ask
for a Space switch only where Koine refuses before it reads anything. Those
cases are a grant without both control capabilities, a revoked grant and a
number outside 1 to 9.

Held interactions use the same seams, as Antony agreed in `plan-k1`:

- **L.** `InputProviderLogicTests` feed plain values to the pure hold logic,
  and nothing posts an event. They cover the events of Start, Step, Confirm and
  Cancel in order, with the flags of each event and the route of each event.
  They cover each end from plain inputs. The inputs are a change of the front
  app, a test clock past the bound, a revocation notice, an orderly stop and an
  ended target. Each of the first four ends is a cancel. A later call reports the end
  and its reason, and a failed post gives `UNCONFIRMED`. They also cover the
  hold reference, the run of a reference, the limit of 256 ends and the
  refusals of Start.
- **L, the order of the steps.** A stored end and a reference of an earlier
  run each report `ENDED` without consent. A call at the deadline, and a late
  call before the timer event, end the hold with `INACTIVE`. A call that finds
  an end reports `ENDED` with the posts of that end alone. A notice before a
  Start, and a notice after it, each leave no open hold.
- **G.** `KoineServerTests` load the real input bundle and query it over
  loopback. Read-only and desktop-only grants cannot start or drive a hold. A
  denied or revoked grant refuses. The tests cover the descriptions, the served
  disclosure and the refusal by a host without `input-disclosures-v1` or
  `grant-bound-lifetimes-v1`. Tests with the fixture provider show that a
  revocation and an orderly stop reach a provider. One of them revokes the
  grant after the admission of a request and before its resolution, at the
  ordering point of `RevocationOrderingTests`. The provider then receives the
  notice with the scope of that request.
- **G safety.** A G test calls a hold operation only where Koine refuses before
  it posts. A stale target, the Koine process and a hold reference of an
  earlier run are three such cases. The last reports `ENDED` with
  `KOINE_STOPPED` on a host without consent too. No G test holds a modifier in
  a real app.
- **N.** The compatibility tasks run the signed input bundle against the new
  host and the released 0.8.0 host. The new host loads it, and the 0.8.0 host
  refuses it before load. The binary compatibility tests of the framework add
  minor 2. An old host refuses a provider that needs it. A new host runs a
  provider built for minor 1 unchanged.
- **V.** One TestAnyware VM run with independent witnesses, on the signed
  candidate. In Zed, on the process route, Start opens the tab switcher, Step
  moves the highlight, Confirm switches the tab, and Cancel leaves the tab
  unchanged. Each end that Koine chooses leaves the tab unchanged. With Zed in
  front, the run repeats four ends on the session route. They are a change of
  the front app, the inactivity bound, a revocation and an orderly stop. After each end
  on either route, the hold witness of the probe reads the session keyboard
  state clear. At a change of the front app, the key witness records no key on
  the process route. On the session route, it records the release of Control
  and no other key. The run reads the disclosure in the three grant views and
  after a restart. It records how Zed behaves in the background.
- **H.** The scheduled tests on Antony's Mac. At acceptance, the signed
  candidate does one walk with Confirm and one with Cancel in Dia, on the
  session route. Antony sets the time and approves the exact actions.

The L and G seams pass for the hold operations and for the four ends that the
input provider sees itself. The N seam passes: the new host loads input 1.1.0,
and the released 0.8.0 host refuses it before load
([record](../verification/held-interactions-compatibility.md)). The revocation end, its notice and the framework
cases come with framework minor 2.

The V seam passes in Zed on both routes
([record](../verification/held-interactions-vm.md)).

The H seam passes in Dia on the session route, with one walk to Confirm and
one walk to Cancel ([record](../verification/held-interactions-host.md)).

[InteractionLifecycleTests](../../Tests/InputProviderLogicTests/InteractionLifecycleTests.swift)
hold the hold reference, the limit of 256 ends, the bound and the front rule.
[HoldTests](../../Tests/InputProviderLogicTests/HoldTests.swift) hold the
events of a hold with their routes, and the refusals of Start in order. They
also hold each call, each of the four ends and the cleanup that Koine cannot
post in full.

[InputHoldTests](../../Tests/KoineServerTests/InputHoldTests.swift) hold the
authority, the descriptions, the served disclosure and the refusal by a host
without `input-disclosures-v1`. They call a hold operation only where Koine
refuses before it posts. A hold reference of an earlier run reports `ENDED`
with `KOINE_STOPPED` on a host without consent too.

## Out of scope

- A declared client presentation. A client that activates its own app to show
  an overlay ends its hold. Issue
  [#41](https://github.com/Linkuistics/Koine/issues/41) holds the exception.
- Held keys other than modifiers, and several open holds. Issue
  [#43](https://github.com/Linkuistics/Koine/issues/43) holds several open
  holds.
- Context menus. They reuse the lifecycle of a hold.
- Menu invocation, pointer buttons and typing a text string.
- Pointer control of a window that is not in front. It is its own item in
  issue 11.
- The screens of VS Code, and the chords of the iTerm and herdr libraries.
- A post at the HID event tap for an app chord, or for a chord of a hold.
  Route A has no fallback. Only the press and the release of the held
  modifiers of a session hold go to the HID event tap.
- A Koine keyboard tap. Antony rejected it, because it would see every
  keystroke in the session.
