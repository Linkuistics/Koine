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
