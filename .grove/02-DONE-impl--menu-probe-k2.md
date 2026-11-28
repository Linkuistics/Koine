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

## Decisions (running log)

- **Instruments.** `Fixtures/AppMenuProbe` reads and presses through public
  Accessibility only. It reads attributes with one
  `AXUIElementCopyMultipleAttributeValues` call for each item, and it presses
  with `AXPress`. Its `serve` mode holds elements across steps, as Koine would
  hold an item between a read and a press.
- **Witness.** `Fixtures/MenuWitness` shares no code with the probe. It
  watches three sources: the menu and activation notifications of the app, the
  windows at the pop-up menu level, and the front app. Two controls must see a
  menu that a click opens and a change of the front app. Without them, a quiet
  read is no evidence.
- **Pressed items.** Finder View > Show Path Bar, Safari File > New Tab and
  TextEdit File > New, each with another app in front. The run also presses
  Safari File > New Window and two Safari Window entries. About This Mac is
  the one press in the Apple menu, through Safari in the background.
- **No cleanup of About This Mac.** The run kills no process after that press,
  because a system process can own the window.
- **Exploration before the full run.** An exploration clone of the same image
  showed four facts before the full run. In the background, Finder, Safari and
  TextEdit disable the items that act on a window or a document. A held Open
  Recent element follows its position, so it answers with the title of the
  replacement. Every item names itself as its primary element. Alternates are
  ordinary siblings with the same key and other modifiers.
- **Finder presses.** The background press in Finder is File > New Finder
  Window. The run tries View > Show Path Bar in the background, where Finder
  disables it, and then presses it with Finder in front. Exit 7 reports an item
  that acts in front but is disabled in the background.
- **A failed read is read again.** In one run, a background read of Safari
  returned `kAXErrorCannotComplete` after the 5 s messaging timeout. The
  exploration clone did not repeat it in five reads. So the run records such a
  failure and reads once more after 10 s.
- **The witness must cover each action.** In runs 3 and 4, the witness ended at
  its 90 s limit before seven reads and one control click, because guest
  retries delayed them. Those quiet watches read nothing. The witness now
  watches for up to 900 s and reports what ended the watch. The run fails when
  a witness did not watch from before an action until after its answer.
- **One guest command for each watched action.** Run 5 stopped when the agent
  reported twelve false timeouts while the witness started.
  `scripts/vm-app-menus-guest.sh` now starts the witness, runs the probe, and
  stops the witness in one guest command, with a guard directory. The host
  reads the answer files afterwards, so a false timeout is not fatal.
- **Disabled items in the background (Antony, 29 November 2026).** Safari,
  Finder, TextEdit and Zed disable window and document items while the app is
  in the background. Finder View > Show Path Bar is the case that ended run 6
  with exit 7. I gave three options: accept the enabled state of the app, let
  the press bring the app forward, or press disabled items. Antony chose the
  first, with the words "I agree". Koine reads and presses in the background,
  reports the enabled state and refuses a disabled item. A client that needs a
  window item brings the app forward with the desktop focus operation first.
  Koine adds no activation. The design leaf records this limit in the contract.
