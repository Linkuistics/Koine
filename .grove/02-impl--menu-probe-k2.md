# menu-probe-k2

## Goal

Probe menu reads and presses through Accessibility in a TestAnyware VM, before
any design or implementation. Settle the native facts that the design of the
menus provider depends on.

## Context

- The running log of `plan-k1` records the scope, the separate Apple menu and
  its grants.
- The precedent for a signed probe in a VM is the route probe of app input. It
  is `Fixtures/KeystrokeProbe`, `Fixtures/KeyWitness`,
  `scripts/vm-check-keystroke-route.sh`, `task fixture:keystroke-route-vm` and
  `docs/verification/keystroke-route-vm.md`.
- `scripts/launcher-apps.json` records how the VM tooling installs Zed, Zotero
  and Obsidian from their casks. Obsidian stops at its vault chooser until it
  has a vault.
- The root brief lists the menu elements, the item attributes and the press
  action of the Accessibility API.
- Apple's menu-update contract lets an app change the contents of a menu when
  the menu opens. So some submenus can stay empty to Accessibility until they
  open. The requirements cite the contract under "Evidence and design
  handoff".

## Done when

- A small signed instrument reads the menu bar of a named app through
  Accessibility, and it presses one named item. A new Taskfile task runs it in
  a clean VM, and never on the host.
- A verification record holds the procedure, the evidence and what the probe
  does not claim.
- The instrument reads the menu bars of Safari, Finder, TextEdit, Zed, Zotero
  and Obsidian without opening a menu. A witness shows that no menu opened and
  that the front app did not change.
- For each app, the record lists the submenus that Accessibility lists with no
  items until they open. It states whether a read alone fills such a submenu.
- The record states where Accessibility lists the Apple menu in each menu bar.
  It states how a reader can recognise the Apple menu without its title.
- The record states which item attributes each app gives. They are the title,
  the separator state, the enabled state, the mark, the shortcut key, the
  modifiers, the glyph and the alternates.
- The instrument presses chosen items in Safari, Finder and TextEdit while
  another app is in front. The record states whether each action ran, whether
  a menu showed and whether the app came forward.
- The record states what happens to a held Open Recent element of TextEdit
  when the app replaces that entry. The element can stop resolving, or it can
  resolve with a new title.
- The record states whether two items with the same title are distinct
  elements under `CFEqual`. Two Safari windows in the Window menu are one such
  case.
- The instrument presses About This Mac in the Apple menu, and the record
  states the result.
- The record states how long a full read of each menu bar takes.

## Notes

- If a top-level menu of a test app stays unknown until it opens, stop and ask
  Antony. He decides whether opening comes into 0.8.0.
- If a press acts only while the app is in front, stop and ask Antony. The
  root brief requires presses in the background.
- If a press shows a menu or activates the app, record that fact. Never add a
  click or a keystroke as a workaround.
- Never press Sleep, Lock Screen, Log Out, Restart or Shut Down. About This Mac
  is the one press in the Apple menu.
- Choose items whose effect a witness can read and whose action keeps focus.
  Finder's View > Show Path Bar is one such item.
- If a permission dialog appears, record it and stop. Consent posture is
  Antony's decision.
