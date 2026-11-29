# menus-read-k4

## Goal

Ship the first menus provider bundle. It serves target capture and the reads
of the app menu bar and the Apple menu, and the core serves the menus
disclosures. Add L and G tests.

## Context

- The design leaf `menu-bar-k3` fixes the schema, the descriptions, the
  version numbers and the disclosure texts. The integration `menu-bar-k9`
  changed them after the review `menu-bar-k8`. Its running log records why.
- The commit of `input-keystrokes-k4` first bundled input. It shows each file
  that a new bundle touches. These are the package manifest, the provider
  directory, the sealed catalogue and the tests. They also include the build,
  signing, conformance and release scripts.
- `Providers/InputProvider/Logic` is the pattern for the pure logic module. It
  takes the native facts as plain values.

## Done when

- The sealed catalogue enables the menus slot with its bundle, versions and
  signing identifier. The app build signs and seals the bundle, and
  `task check:provider-catalogue` passes.
- Target capture returns a menus target under menus read, and it refuses the
  Koine process.
- The read of the app menu bar lists the menus and items of the app in their
  order, without the Apple menu. Each item has the fields that the root brief
  lists. An empty submenu reads as not yet known.
- The read of the Apple menu lists the Apple menu on its own.
- The read of the app menu bar reports `MISPLACED_APPLE_MENU` when a later
  menu holds the identifier of About This Mac.
- Each item reference carries check digits under the secret key of the
  provider run. They cover the item and every title and shortcut of its menu.
- A read has one deadline, 4 s after it starts. Each call has a timeout of 2 s
  or the time left, whichever is less, and no call starts after the deadline
  or after cancellation.
- No read opens a menu, activates an app or sends a key.
- The core serves the menus disclosures, and the descriptions state the reach
  and the limits.
- L tests in `MenusProviderLogicTests` cover the item fields, the split of the
  Apple menu and the unknown submenu. They also cover an Apple menu in a later
  place, the keyed check digits and the deadline of each call.
- G tests cover the authority, the descriptions and the served disclosures.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- No test on the host reads or presses the menus of a real app. The root brief
  keeps that work in VMs, and the G safety rule applies.
- The contract is `docs/specs/app-menus.md`, and the design files are
  `docs/design/menus-schema.graphql` and `docs/design/menus-operations.graphql`.
  The served schema holds the capture and read definitions of the design word
  for word. `menus-press-k5` adds the press definitions.
- Bring these documents to the served state:
  - `docs/specs/app-menus.md`: the status, "Targets" and "Reads".
  - `docs/specs/machine.md`: the served text under "Capability disclosures",
    and the enabled menus slot under "Reserved identities".
  - `docs/specs/workflow-providers.md`: the menu hierarchy row, the reads of
    the trace row "Application menu bar", and "Grant disclosure".
  - `README.md`: a paragraph on the menus provider and its reads.
  - `docs/client-guide.md`: a section on target capture and the two reads.
  - The composed design file
    `docs/design/desktop-input-menus-workspace-schema-extension-host.graphql`
    and the profile `core-desktop-input-menus-workspace-extension-host`.
- The served disclosure text in `CapabilityDisclosures` matches the machine
  contract word for word, the addition to `desktop:control` included.

## Decisions (running log)

**Source and method.** The graph index did not connect in this session, so the
work reads the sources directly. The pattern is the commit of
`input-keystrokes-k4`, and the walk follows `Fixtures/AppMenuProbe/main.swift`.

**Bundle layout.** `Providers/MenusProvider` mirrors input. `Logic` holds the
pure code: targets, item fields, the split of the Apple menu and the deadline.
It also holds the item reference with its keyed check digits, and the held
items. `Sources` holds
the factory, the Accessibility walk and the conversion to provider values. The
kernel start-instant helpers are the desktop provider's, linked by symlink.

**Served schema.** `Providers/MenusProvider/schema.graphql` holds 14 of the 19
design blocks word for word. It leaves out the mutation extension, the two
press receipts and their two outcome enums. `menus-press-k5` adds them. The
descriptor requires `additional-capabilities-v1`, as the manifest of the design
does. The core admits it with no field that uses an additional requirement.

**Shortcut facts.** The probe trees show that an item without a key gives no
value for the character, the key code and the glyph. So a shortcut is null
exactly when all three are absent. A key with no mask gives null modifiers,
because Koine cannot tell which modifiers the menu shows. The contract now
states this case.

**Missing facts.** A missing title is empty, and a missing enabled state is
false. A menu bar item with no `AXMenu` child gives a menu with no items.

**Walk.** One `AXUIElementCopyMultipleAttributeValues` call reads the fields,
the identifier and the children of each item. For an item with children, the
walk reads the role of each child, and then the children of the `AXMenu`
child. A missing attribute, as an error value or `CFNull`, is absent. Every
other error fails the read. The SDK header `AXUIElement.h` states both
behaviours that the walk relies on.

**Check digits.** The HMAC-SHA256 uses a random key of 32 bytes. It covers
the process, the session, the token, the item and every item of its menu.
Each value carries its length or its presence, so two sets of values never give
one message. A separator gets no reference, and the provider holds no
separator. The token is a decimal number from 1.

**Held items.** After each completed read, the provider holds exactly what the
read listed for that process and kind of read. A read that lists nothing, such
as a misplaced Apple menu, holds nothing for that process and kind. At each
read, the provider drops the elements of each process that ended. The contract
now states both rules.

**Workflow tables.** The authority and trace rows sit inside `pending` regions
that span whole tables, and a marker between rows would break the table. As
`menu-bar-k3` and `input-keystrokes-k4` did, this leaf edits the rows in place
in controlled English, and it checks the new text apart.

**Unrelated failures.** Two failures predate this leaf. A workspace long-path
test expects the text "File name too long", and macOS 27.2 words that error
differently. `task check:docs` reports one target under `.grove/` that the
commit of `finish-k10` removed. This leaf touches neither.
