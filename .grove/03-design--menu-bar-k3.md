# menu-bar-k3

## Goal

Design the menus provider for Koine 0.8.0 from the evidence of
`menu-probe-k2`. It covers target capture, the reads of the app menu bar and
the Apple menu, and the two press operations. Write the design into the
durable documents that the root brief's "Docs" item names.

## Context

- The design leaf of app input is the precedent. Its schema is
  `docs/design/input-schema.graphql`, and its example operations are
  `docs/design/input-operations.graphql`. `task design:app-input-check` checks
  them. `docs/specs/app-input.md` is the contract that it wrote.
- The verification record of `menu-probe-k2` holds the evidence of the probe.
- The running log of `menu-probe-k2` records Antony's decision on disabled
  items. In the background, several apps disable window and document items.
  Koine refuses such an item and adds no activation. A client brings the app
  forward with the desktop focus operation first.
- `Providers/InputProvider/schema.graphql` shows target capture with the
  process identity `{ pid, startedAt }`, and a receipt.
- `Sources/KoineCore/CapabilityDisclosures.swift` holds the served disclosure
  texts. `Sources/KoineCore/Composition.swift` names the features of the host.
- The framework feature `additional-capabilities-v1` supports the extra
  desktop control of the Apple menu press, as it supports the Space switch.
- `docs/adr/native-workspace-requires-disclosure-capable-host.md` decides when
  a wider reach needs a disclosure feature of the host.

## Done when

- A design schema and its example operations cover target capture, the two
  reads and the two press operations. A Taskfile task checks them.
- Each operation states its authority, its receipt and its failures. The Apple
  menu press needs menus control and desktop control. The press on app items
  needs menus control alone.
- The design states how an item reference names a held Accessibility element.
  It states the comparison that allows a press: the same element, enabled,
  with the same title and shortcut. Any other result refuses.
- The design names the refusals for a stale item, a changed item, a disabled
  item and an item with a submenu. It also names the refusals for an item of
  the other press operation and for the Koine process.
- The design states how Koine recognises the Apple menu and keeps it out of
  the menus of the app. It states which menu bar Koine reads the Apple menu
  through.
- The design states how a read reports a submenu that is not yet known. It
  also states how a read reports an app without a menu bar.
- The menus contract states the new surface. The leaf chooses whether that
  contract is a spec of its own, as `docs/specs/app-input.md` is for input.
- In `docs/specs/workflow-providers.md`, the menu authority rows and the trace
  rows "Application menu bar" and "Grant disclosure" match the design. A new
  authority row holds the Apple menu press.
- The leaf compares the "Application-menu requirements" with the design. It
  records the separate Apple menu and its grants there, and it changes any
  statement that disagrees.
- The disclosure texts for menus read and menus control are final. So is the
  addition to the desktop control disclosure. They state the reach that the
  root brief lists.
- The glossary names the new concepts, such as the app menu bar, a menu item
  and an unknown submenu. Each term stays apart from the menu bar item of
  Koine. The entry **Apple menu** already exists, and it matches the design.
- `provider-authority-follows-effects` records the grants of the Apple menu,
  with the options that the running log of `plan-k1` rejects.
- This task file records the new version numbers, and whether menus needs a
  disclosure feature of the host.
- The leaf names the documents that each implementation leaf brings to the
  served state, the README and the client guide among them.
- The leaf decides whether its design needs an adversarial review, and it cuts
  the review leaf if so.

## Notes

- The design chooses the shapes. For example, a read can return the whole
  tree, or a client can descend one menu at a time through nested fields.
- If the probe found that a read fills a submenu, state whether that counts as
  opening. The requirements forbid only the opening of a menu and a change to
  the desktop.
- If the comparison cannot tell a reused element with a new title from the old
  item, state that limit in the descriptions.
- The addition to the desktop control disclosure can need a disclosure feature
  of the host. Decide it under the host-feature decision.
