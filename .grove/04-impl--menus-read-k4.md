# menus-read-k4

## Goal

Ship the first menus provider bundle. It serves target capture and the reads
of the app menu bar and the Apple menu, and the core serves the menus
disclosures. Add L and G tests.

## Context

- The design leaf `menu-bar-k3` fixes the schema, the descriptions, the
  version numbers and the disclosure texts.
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
- No read opens a menu, activates an app or sends a key.
- The core serves the menus disclosures, and the descriptions state the reach
  and the limits.
- L tests in `MenusProviderLogicTests` cover the item fields, the split of the
  Apple menu and the unknown submenu.
- G tests cover the authority, the descriptions and the served disclosures.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- No test on the host reads or presses the menus of a real app. The root brief
  keeps that work in VMs, and the G safety rule applies.
