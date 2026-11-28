# menus-press-k5

## Goal

Serve the two press operations in the menus provider, with L and G tests.

## Context

- The design leaf `menu-bar-k3` fixes the operations, the comparison before a
  press, the refusals and the descriptions.
- The verification record of `menu-probe-k2` says how a press behaves in an
  app in the background. It also says what happens to a replaced element.
- `menus-read-k4` serves the bundle that this leaf extends.
- The Space switch of input is the precedent for an operation with an
  additional capability requirement for desktop control.

## Done when

- Under menus control, the press on app items presses one listed item without
  a submenu, through `AXPress`.
- The press acts only while Koine holds the same element, and while the item
  is enabled with the same title and shortcut. Otherwise it refuses and
  presses nothing.
- Under menus control and desktop control, the Apple menu press presses one
  item of the Apple menu, under the same comparison.
- Each press refuses the Koine process, an item of the other press operation
  and a stale item.
- Neither press adds an activation or focus call. A receipt says only that
  Koine pressed the item.
- L tests cover the decision to press or refuse, from plain values.
- G tests cover the authority. Menus control alone cannot press an Apple menu
  item, and desktop control alone cannot either. A menus read grant cannot
  press.
- G tests call a press only where Koine refuses before it presses.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- No test on the host presses an item. The G safety rule of the root brief
  applies.
