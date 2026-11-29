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

## Decisions (running log)

**Contract placement.** The menus contract is a spec of its own,
`docs/specs/app-menus.md`, as input has `docs/specs/app-input.md`. Menus is a
new provider with its own surface. The machine contract keeps the transport,
the errors and the capability disclosures. The file stem "app menus" follows
the probe record `app-menus-vm.md`, and it stays apart from the menu bar item
of Koine. The design files are `docs/design/menus-schema.graphql` and
`docs/design/menus-operations.graphql`, and `task design:app-menus-check`
checks them.

**Operation shapes.** Two captures, two reads and two presses:

- `menusFrontTarget` and `menusTarget(process:)` capture a target under
  `menus:read`, as input does. A target has its own menus reference.
- `menusAppMenuBar(target:)` reads the menus of the app, and
  `menusAppleMenu(target:)` reads the Apple menu. Each read returns a status
  and a list that is null unless the status is `READ`. So an app without a
  menu bar is never an empty list.
- `menusPressItem(item:)` presses an item of the app under `menus:control`.
  `menusPressAppleMenuItem(item:)` presses an item of the Apple menu under
  `menus:control` and `desktop:control`.

A read returns the whole tree at once. Each menu has one flat list of every
item of the menu and of its submenus. Each item comes before the items of its
submenu, and it gives its depth. A nested type would make a client spell the depth of
its query, and a bookmark folder can nest deeper than any fixed query. The
machine contract also limits a query to depth 16. The probe's deepest item
was depth 3 below the menu bar.

**Item reference.** A menu item reference is
`koine://menus/item/<pid>/<start>/<session>/<token>/<check>`. The provider
holds the Accessibility element of each listed item, with the menu that lists
it and the read that it came from. `<session>` names the provider run, and
`<token>` names the held element in that run.

One element keeps one token across reads. The provider compares a listed
element with the held ones by `CFEqual`. `<check>` is the first 16
hexadecimal digits of the SHA-256 digest of the title and the four parts of
the shortcut that the read gave.

The digest binds each reference to what its read saw. The probe showed that a
held element follows its position, so a refreshed held title would let an old
reference press the replacement. Holding the values for each read would need
an expiry rule that a client can see. A separator gets no reference.

**No decision record for the item identity.** The reference is opaque by
contract, so a later release can change the scheme without a change to a
client. The choice fails the test "hard to reverse". The spec records it with
its rejected alternatives. The public Accessibility decision gains one
paragraph on menus, because it holds the limits of held elements that Koine
accepts.

**The check before a press.** The provider acts in this order. It checks
Accessibility consent, and it refuses a reference that names the Koine
process. Then it resolves the reference to a held item, and it refuses an
item from the read of the other press. It checks that the process incarnation
is live, and that the menu still lists the held element.

Then it reads the item again, in one call. It refuses a changed title or
shortcut, then a submenu, then a disabled item. Then it performs `AXPress`. A
reference that names no held item, an ended process and an item that its menu
no longer lists raise `unavailable`. The other refusals are
outcomes: `CHANGED`, `HAS_SUBMENU`, `DISABLED`, `APPLE_MENU_ITEM` or
`APP_MENU_ITEM`, and `PROTECTED_TARGET`.

`DISABLED` is an outcome, so that a client can act on Antony's decision of 29
November 2026. It focuses a window of the app with `desktopFocusWindow` and
presses the same reference again. `CHANGED` comes before `DISABLED`, because a
changed item needs a fresh read and a disabled one does not.

**The Apple menu.** The provider treats the first menu bar item of each app as
the place of the Apple menu. The read of the app never lists it, whatever it
holds. The read of the Apple menu lists it only when its menu holds an item
with the identifier `_aboutThisMacRequested:`. Otherwise the status is
`NO_APPLE_MENU`.

A change of the identifiers in a later macOS release can hide
the Apple menu. It can never let `menus:control` alone press Sleep or Shut
Down.

Koine reads the Apple menu through the menu bar of the target that
the client names. The probe found the same 21 items in each of six apps, and a
press through Safari in the background opened About This Mac.

**Reads of Koine.** A read refuses Koine with the status `PROTECTED_TARGET`,
as target capture and the presses do. So no reference ever names an item of
Koine.

**Unknown submenus and an app without a menu bar.** An item whose submenu
lists no items has the state `UNKNOWN`, never `LISTED` with no items. In the
probe, a read never filled a submenu, and Open Recent listed its entries
without opening. So no read counts as opening. An app that gives Accessibility
no menu bar has the status `NO_MENU_BAR` and no list.

**Item fields.** The title is the title that Accessibility gives, and empty
when it gives none. A separator is an item with no title that is disabled and
has no shortcut and no submenu, because Accessibility marks no separator.
`ticked` is true when the item gives a mark. The probe saw only "✓".

The shortcut gives the character, the key code and the glyph as the app gives
them. The modifiers are a list of `COMMAND`, `SHIFT`, `OPTION`, `CONTROL` and
`FUNCTION`. The mask bit 16 is not in the SDK header, but the probe saw it on
the Globe-key shortcuts, such as Finder's Enter Full Screen. A mask with an
unknown bit gives null modifiers. The check compares the raw mask.

**Bounds of a read.** The provider sets a messaging timeout of 2 s on each
element, as desktop does. It stops its walk 4 s after it starts, and the read
then fails. The engine stops each request at 5 s, and it gives a provider no
deadline. A failed call during a walk fails the whole read, so a read is never
partial. The slowest read of the probe took 3.9 s, so a deferred issue can ask
for partial reads if acceptance meets this limit.

**Consent.** Both reads and both presses check `AXIsProcessTrusted` first, and
they report `os-permission` without it. No step asks for consent. `AXPress`
needs no posting access. Target capture needs no consent, as in input.

**Version numbers and host feature.** The application becomes 0.8.0. The
menus provider is release 1.0.0 with schema 1.0.0, bundle
`Menus.koineprovider` and signing identifier
`dev.antony.Koine.provider.menus`. Its manifest names framework major 1 with
minimum minor 1, and the one required feature `additional-capabilities-v1`.
Desktop and workspace stay at 1.0.2 with schema 1.0.2, and input stays at
1.0.0 with schema 1.0.0.

Menus needs no disclosure feature of the host. Every released host keeps the
menus slot reserved-only, so it refuses a menus bundle before load. A grant
request with an unknown capability fails, so no earlier grant holds a menus
capability. The addition to the `desktop:control` text describes a press that
needs `menus:control` in the same grant. So no earlier grant gets that reach
either. The core advertises no new feature, and `desktop-disclosures-v2`
keeps its meaning.

**Disclosure text.** The final `menus:read`, `menus:control` and
`desktop:control` text is in "Capability disclosures" of
`docs/specs/machine.md`. The `menus:control` and `desktop:control` texts both
state the Apple menu press. They name Sleep, Restart, Shut Down, Lock Screen
and Log Out. They also say that Restart and Shut Down each have an item that
acts at once. The probe found those alternates, `_restartNowRequested:` and
`_shutDownNowRequested:`.

**Koine is refused before the held element.** A press refuses a reference
that names the Koine process before it looks for a held element. A read
refuses it before it resolves the target. Reads never hold an item of Koine.
So with the check after the lookup, a built reference to Koine would raise
`unavailable`, and `PROTECTED_TARGET` could never occur, in use or in a G
test.

**Requirements.** The leaf compared "Application-menu requirements" with the
design, after converting that section in its own commit. Three statements
changed. "Whether a submenu still needs opening" claimed knowledge that
Accessibility does not give. So the hierarchy scenario now says whether Koine
knows the items of each submenu. The lazy population scenario reports an
unknown submenu as not yet known.

The hierarchy scenario also states Antony's decision on disabled items in the
background. A new scenario, "the Apple menu", records the separate model and
its grants. The context target, opening and cleanup statements belong to
later roadmap items, and they agree with the design.

**Glossary.** `CONTEXT.md` gains app menu bar, menus target, menu item,
unknown submenu and press. "App menu bar" avoids "menu bar" alone, which also
names the menu bar item of Koine. "Press" names the operation, and the
requirements keep "menu invocation" for the effect. The entry Apple menu
already matches the design.

**Workflow providers spec.** The menu hierarchy row and the menu invocation
row state menus 1.0.0. A new authority row, "Pressing an item of the Apple
menu", needs `menus:control` AND `desktop:control`. The trace row
"Application menu bar" names every coordinate, and "Grant disclosure" states
the menus disclosures and the host-feature decision. The rows are in a
pending region of a table, as the rows of app input are. So their new text
follows the rules without a conversion of the whole table.

**Views.** The discussion views are in `docs/design/app-menus`, with the
bundled viewer, three D2 sources and their SVG exports.
`task design:app-menus-render` regenerates the exports with D2 0.10.0, and
`task design:app-menus-serve` serves them on port 8767. The session opened
each view in a browser. The model view read badly from left to right, so it
reads from top to bottom.

**Documents for each implementation leaf.** Each leaf brings these documents
to the served state:

- `menus-read-k4`:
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
- `menus-press-k5`:
  - `docs/specs/app-menus.md`: "Presses" and the status.
  - `docs/specs/workflow-providers.md`: the menu invocation row, the row of
    the Apple menu press, and the presses of the trace row "Application menu
    bar".
  - `README.md` and `docs/client-guide.md`: the two presses, the outcomes, and
    the focus of a window before a press on a disabled item.
  - The composed design file and the profile.
- `menu-bar-acceptance-k6`: the records of the compatibility pairs and the VM
  run, and the evidence links of the trace rows. The VM record needs a name
  apart from the probe record `app-menus-vm.md`, such as
  `app-menus-acceptance-vm.md`.
- `release-0-8-0-k7`: the release paragraph in `README.md`, and the release
  checks of the notarised bundle.

**A seam risk for the review.** The agreed G safety cases include an item
with a submenu. A held item comes only from a read, and the root brief keeps
reads of real apps off the host. So a G test can reach `HAS_SUBMENU` only
through an app that the test itself runs. The implementation leaf finds out
whether such a fixture counts as GUI work on the host. If it does, that leaf
asks Antony before it changes an agreed seam.

**Adversarial review.** The design needs one. It fixes a public contract that
clients code against. It also sets an authority boundary that lets two grants
put the Mac to sleep or shut it down. A fail-safe rule keeps that reach from
`menus:control` alone. The session inserts a `review-design` leaf
before `menus-read-k4`.
