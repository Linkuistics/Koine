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
