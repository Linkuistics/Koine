# menus-press-k5

## Goal

Serve the two press operations in the menus provider, with L and G tests.

## Context

- The design leaf `menu-bar-k3` fixes the operations, the comparison before a
  press, the refusals and the descriptions. The integration `menu-bar-k9`
  changed the comparison after the review `menu-bar-k8`. Its running log
  records Antony's choice of the check of the whole menu.
- The verification record of `menu-probe-k2` says how a press behaves in an
  app in the background. It also says what happens to a replaced element.
- `menus-read-k4` serves the bundle that this leaf extends.
- The Space switch of input is the precedent for an operation with an
  additional capability requirement for desktop control.

## Done when

- Under menus control, the press on app items presses one listed item without
  a submenu, through `AXPress`.
- The press acts only while Koine holds the same element, and while the item
  is enabled with the same title and shortcut. The other titles and shortcuts
  of its menu must be unchanged, and a read of this provider run must have
  issued the check digits. Otherwise it refuses and presses nothing.
- Before `AXPress`, each press tests the live place of the element. An app
  item must be under a later menu bar item, outside the Apple menu by its
  content. An Apple menu item must be under the first menu bar item, in the
  Apple menu by its content.
- A press uses the deadline of a read, and it never starts `AXPress` after the
  deadline or after cancellation.
- Under menus control and desktop control, the Apple menu press presses one
  item of the Apple menu, under the same comparison.
- Each press refuses the Koine process, an item of the other press operation
  and a stale item.
- Neither press adds an activation or focus call. A receipt says only that
  Koine pressed the item.
- L tests cover the decision to press or refuse, from plain values. They
  cover a change elsewhere in the menu, an item whose live place moved under
  the other menu, and check digits that a client built.
- G tests cover the authority. Menus control alone cannot press an Apple menu
  item, and desktop control alone cannot either. A menus read grant cannot
  press.
- G tests call a press only where Koine refuses before it presses.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- No test on the host presses an item. The G safety rule of the root brief
  applies.
- "Presses" in `docs/specs/app-menus.md` fixes the order of the checks. The
  refusal of the Koine process comes before the search for a held element.
- The agreed G safety cases include an item with a submenu. A held item comes
  only from a read, and the root brief keeps reads of real apps off the host.
  A test may be unable to hold such an item without GUI work on the host.
  Then ask Antony before the agreed seam changes. The running log of `menu-bar-k3` holds this
  risk.
- Bring these documents to the served state:
  - `docs/specs/app-menus.md`: "Presses" and the status.
  - `docs/specs/workflow-providers.md`: the menu invocation row, the row of the
    Apple menu press, and the presses of the trace row "Application menu bar".
  - `README.md` and `docs/client-guide.md`: the two presses, the outcomes, and
    the focus of a window before a press on a disabled item.
  - The composed design file and the profile.

## Decisions (running log)

**Source and method.** The graph index did not connect in this session, so the
work reads the sources directly. The pattern is the read of `menus-read-k4`
and the Space switch of input.

**Press logic.** `Logic/MenuPress.swift` holds the ten steps of a press in the
order of the contract. The provider passes the consent check, the process
check and the Accessibility calls in, through the protocol `PressSystem`. So
the L tests decide every outcome from plain values, and no test presses an
app. `PressOutcome` serves both receipts. The outcome of the other operation
is `APPLE_MENU_ITEM` from the press of app items, and `APP_MENU_ITEM` from the
press of the Apple menu.

**A reference for another process.** The reference names a process, and the
held entry names a process too. When the two differ, the reference names no
held element, and the press raises `unavailable`. The check digits would also
refuse it, but step 4 of the contract decides first.

**Shared calls.** The deadline-bound calls of the walk move into
`Sources/AccessibilityCalls.swift`, so a press uses the deadline and the
timeouts of a read. Each operation has its own failure messages. A read
message now ends with "Read again." in every case.

**The way up.** `AccessibilityPress` follows `AXParent` from the menu through
each item with a submenu to the menu bar item. Then it finds that item among
the children of the live `AXMenuBar`. The SDK header AXAttributeConstants.h
requires `AXParent` of every element except the application. The probe
recorded `AXParent` on every item and every menu bar item, but not on an
`AXMenu`. So the V run of `menu-bar-acceptance-k6` is the first witness of the
parent of a menu.

A way of more than 32 menus counts as a way that Koine cannot follow. The
contract now states this bound.

**Same values for read and press.** `CheckedItem(_:)` builds the checked
values from the item facts, for the read and for the press. So an empty title
and a missing shortcut part compare the same way in both.

**G safety.** The G tests press only where Koine refuses before a press. The
cases are the missing grants, the Koine process, a stale item and a reference
of another kind. A reference of another provider in a press needs the control of that
provider too, as the core requires. This host gives the test runner no
Accessibility consent. So the refusals of a press take the consent branch
here, as the reads of `menus-read-k4` do.

**Test results.** `task test` ran 1,039 tests, and one test failed. That test
is the workspace long-path test, which `menus-read-k4` records as older than
this grove. Every menus test and every conformance test passes.

I made three mutations of `MenuPress`, and each one fails the L tests. The first drops the
check of the live place. The second counts a missing enabled state as enabled.
The third drops the refusal of Koine.

**The refusal of a submenu: settled, option A (Antony, 29 November 2026).** The
agreed G safety cases include an item with a submenu. A G test cannot reach
that refusal, because Koine refuses a submenu only after it finds a held
element. Only a read of a real app holds an element, and the root brief keeps
those reads off the host. The test runner is also the Koine process, which
Koine refuses before the search.

The session offered three options. Option A
moves the case to the L tests and the V run. Option B starts a fixture app on
the host, and option C adds a test entry point to the bundle. Antony answered:

<!-- tc: off because this is the human's answer, quoted verbatim -->

> I accept A

<!-- tc: on -->

So the L tests cover a listed and an unknown submenu. The contract states the
change under "Test seams", and `menu-bar-acceptance-k6` now names the refusal
of a submenu among its V refusals.
