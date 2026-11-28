# The app menu bar through Accessibility: VM probe

This record answers the native questions that the design of the menus provider
needs before Koine 0.8.0. Can Koine read the menu bar of an app without opening
a menu? Which submenus stay empty until they open? Where is the Apple menu, and
how can Koine recognise it? Which item attributes do apps give?

It also answers three questions about presses and held items. Does a press act
while the app is in the background? What happens to an element that Koine holds
when the app changes the menu? Are two items of one title distinct elements?

**A read is passive and complete.** The probe read the menu bars of Safari,
Finder, TextEdit, Zed, Zotero and Obsidian, in the background and in front.
The witness saw no menu open and no change of the front app. Every top-level
menu listed its items. Two submenus listed no items, and neither filled on a
later read. In the cited run, a read took between 79 ms and 3.9 s.

**A press acts in the background, but only on an enabled item.** Presses on
Safari New Tab, TextEdit New and Finder New Finder Window acted with another
app in front. But while an app is in the background, Safari, Finder, TextEdit
and Zed disable the items that act on a window or a document. Finder's Show
Path Bar was disabled in the background and acted in front.

**A held item is a position, not an item.** When TextEdit replaced its Open
Recent entries, each held element answered with the title of the entry now at
its position. `CFEqual` called it equal to the fresh element there. Only the
title shows the replacement.

**The Apple menu is the first menu bar item of every app.** Its items carry
the selector names of the system as identifiers, such as
`_aboutThisMacRequested:`. A press on About This Mac through Safari in the
background opened the System Information window.

## Procedure

```sh
task fixture:app-menus-vm   # scripts/vm-check-app-menus.sh
```

The task starts a clone of the prepared launcher image
(`task launchers:prepare`). That image holds Zed, Zotero and Obsidian past
their first runs. The task installs no Koine, and it reads and presses no menu
on the host.

Three test tools, which Koine never ships, do the work:

- `Fixtures/AppMenuProbe` uses public Accessibility only. A read walks the
  `AXMenuBar` attribute of the app, each `AXMenuBarItem`, the `AXMenu` under
  it, and each `AXMenuItem` and submenu in turn. It reads the attributes of
  each item with one `AXUIElementCopyMultipleAttributeValues` call. It performs
  no action. A press finds one item by a path of titles and performs `AXPress`
  on it. The probe refuses a path that matches two items at one level, a
  disabled item and an item with a submenu. Its `serve` mode holds elements
  across the steps of the run, as Koine would hold an item between a read and
  a press.
- `Fixtures/MenuWitness` watches one app during each read and each press. It
  shares no code with the probe. It records three sources. The first source is
  the notifications of the app. They report a menu that opens or closes, a
  selected item, a change of activation, a new focused window and a new window.
  The second source is the window server's list, which the witness samples
  every 50 ms. It reports each new window at the pop-up menu level. The third
  source is the front app.
- `Fixtures/WindowIdentityProbe` names the front app and its focused window,
  and lists the windows of an app and the windows on screen.

The TestAnyware agent starts the probe and the witness, so both inherit the
Accessibility consent of the agent. `scripts/vm-app-menus-guest.sh` runs each
read and press in one guest command. It starts the witness, waits until the
witness watches, runs the probe, waits for a settle time and stops the witness.
The settle time is 1 s after a read and 3 s after a press.

The agent can report a complete command as timed out, and the host then
repeats it. So each action takes a guard directory, and a repeat does nothing.
The host reads the answer files afterwards. The run fails when a witness did
not watch from before its action until after the answer. A quiet watch that
ended early would otherwise count as evidence.

1. **Apps.** The run opens a Finder window, then Safari, Zed, Zotero and
   Obsidian, and then a document in TextEdit. The window witness names each
   app in front, and the run keeps its process identifier.
2. **Reads in the background.** With TextEdit in front, the probe reads the
   menu bar of each other app. With Finder in front, it reads TextEdit. The
   witness watches the app during each read. A second pass repeats each read.
   When the app gives no menu bar, the run records the error and reads again
   after 10 s.
3. **Reads in front.** The run brings each app to the front and reads it once
   more.
4. **Witness controls.** A click on TextEdit's File menu opens that menu, as a
   user does, and the witness must see it. Then Safari comes to the front, and
   the witness must see the change. A quiet read is evidence only because the
   same witness sees these two events.
5. **Presses in the background.** With TextEdit in front, the probe presses
   File > New Finder Window in Finder. It tries View > Show Path Bar in Finder.
   Then the run brings Finder to the front, and the probe presses View > Show
   Path Bar there. With TextEdit in front again, the probe presses File > New
   Tab in Safari. With Safari in front, it presses File > New in TextEdit. A
   witness reads each effect, and the menu witness watches each press.
6. **Open Recent.** TextEdit opens two more documents. The holding probe holds
   every entry of File > Open Recent. Then TextEdit opens a fourth document,
   and the probe reads each held entry again. It also reads the submenu afresh.
   It compares each held element with each fresh one under `CFEqual`. A full
   read of the menu bar follows, and then the same comparison again.
7. **Two windows of one title.** The probe presses File > New Window in Safari.
   With Safari in front, the holding probe holds the items of the Window menu.
   It compares the items of one title under `CFEqual`. Then it presses the
   second such item, and then the first. After each press, the window witness
   names the focused window.
8. **About This Mac.** TextEdit is in front. The probe presses the first item
   of Safari's first top-level menu, by index and title. The window
   witness lists the new windows on screen.
9. **Permission dialogs.** OCR looks for a consent dialog at the start, after
   the reads, after the presses and at the end.
10. **Enabled items.** The run counts the enabled items under each top-level
    menu in two trees of each app. They are the first read in the background
    and the read in front.

| App | Pressed item | Witness of the effect |
| --- | --- | --- |
| Finder | File > New Finder Window | Accessibility: the count of Finder's standard windows, through the window witness |
| Finder | View > Show Path Bar | `ShowPathbar` in the preferences domain `com.apple.finder` |
| Safari | File > New Tab | Accessibility: the tab elements of Safari's tab bar, through the TestAnyware agent |
| TextEdit | File > New | Accessibility: the count of TextEdit's standard windows, through the window witness |
| Safari | Window entries of one title | The focused window, through the window witness |
| Apple menu | About This Mac | The new windows on screen, and OCR |

The run never presses Sleep, Lock Screen, Log Out, Restart or Shut Down.

## Run of 29 November 2026

The run used macOS 27.0.1 (26A434) in the guest, on a clone of the image
`koine-launchers-prepared`. The apps were Safari 27.0.1, Finder, TextEdit
1.21, Zed 1.30.2, Zotero 10.0.6 and Obsidian 1.14.5. The transcript is
[app-menus-20261129T011829.log](app-menus-vm/app-menus-20261129T011829.log).
The folder [run-20261129T011829](app-menus-vm/run-20261129T011829) holds each
probe answer and each witness answer. Its `trees.tar.gz` holds each menu tree.

The run ended with exit 7. Finder's View > Show Path Bar was disabled in the
background and acted in front. Every other check passed. The task notes say to
stop and ask Antony in that case, and the section "Presses in the background"
gives the evidence.

Antony decided on 29 November 2026 that Koine accepts the
enabled state that the app gives. Koine refuses a disabled item and adds no
activation. A client that needs a window item brings the app forward first,
with the desktop focus operation.

### Reads

| App | Menus | Elements | Background, first | Background, second | In front | Submenus with no items |
| --- | --- | --- | --- | --- | --- | --- |
| Safari | 9 | 386 | 963 ms | 3,948 ms | 123 ms | History > Recently Closed |
| Finder | 8 | 277 | 136 ms | 100 ms | 104 ms | None |
| TextEdit | 8 | 286 | 131 ms | 90 ms | 287 ms | File > Import From Device |
| Zed | 10 | 247 | 151 ms | 123 ms | 79 ms | None |
| Zotero | 8 | 320 | 245 ms | 241 ms | 136 ms | None |
| Obsidian | 9 | 229 | 144 ms | 100 ms | 92 ms | None |

"Menus" counts the top-level menus with the Apple menu. "Elements" counts the
menu bar items and the menu items of the first background read. The count
changes a little between reads, because apps change their menus with their
state.

- **The witness saw no menu open during any read.** It saw no new window at
  the menu level and no menu notification. The front app did not change.
- **The controls worked.** The click on TextEdit's File menu gave a new
  TextEdit window at the menu level and the notifications AXMenuOpened and
  AXMenuClosed. When Safari came to the front, the witness saw AXApplicationActivated
  and the change of the front app.
- **Every top-level menu listed its items.** So no top-level menu of these
  apps waits for opening, and the stop condition for opening did not occur.
- **No read needed a second try.** Run 2 had one failure, which the section
  "Earlier runs" describes.

### Submenus with no items

Two submenus listed no items. Neither filled on the second read or on the read
in front.

- **Safari's History > Recently Closed** was empty to Accessibility. The run
  closed no tab, so Safari had nothing to list. Accessibility gives no
  attribute that tells an empty submenu from one that the app fills on opening.
- **TextEdit's File > Import From Device** had the title
  `<<Import From Device - unlocalized>>` to Accessibility. On screen, the open
  File menu showed it as "Insert from iPhone or iPad", with a submenu arrow.
  So TextEdit fills this submenu, and gives its real title, only when the menu
  opens.

The capture [control-menu.png](app-menus-vm/run-20261129T011829/control-menu.png)
shows that open File menu. The Open Recent submenu of TextEdit was not empty.
It listed its entries without opening, and it changed when TextEdit opened a
document.

### The Apple menu

Accessibility listed the Apple menu as the first menu bar item of each of the
six apps. Its title was "Apple". It had 21 items, the same in each app.

| What a reader can compare | Apple menu | Menus of the app |
| --- | --- | --- |
| Position | Index 0 of the menu bar, frame x 10, width 34 | Index 1 and later |
| Owner | The process of the app, as `AXUIElementGetPid` reports it | The same |
| `AXIdentifier` of the bar item | None in every app | Safari, Finder, TextEdit and Zotero give one. Zed and Obsidian give none |
| `AXIdentifier` of its items | System selector names, such as `_aboutThisMacRequested:` and `_sleepRequested:` | The app's own names, or none |

So the owner and the identifier of the bar item do not tell the Apple menu
apart. Its items do. In each app, the first item had the identifier
`_aboutThisMacRequested:`. The other items had `_systemSettingsRequested:`,
`_recentsRequested:`, `_forceQuitPanelRequested:`, `_sleepRequested:`,
`_restartRequested:`, `_shutDownRequested:`, `_lockScreenRequested:` and
`_logOutRequested:`, among others.

The Apple menu holds the system actions and their alternates. "Restart…" and
"Shut Down…" ask before they act. Their alternates "Restart" and "Shut Down"
have the identifiers `_restartNowRequested:` and `_shutDownNowRequested:`.

A read lists the entries of Recent Items without opening it. In this run they
were ten apps, the document `front.txt` and a "Show in Finder" item for each.

### Item attributes

The counts come from the read of each app in front. They count the menu bar
items and the menu items.

| Attribute | Safari | Finder | TextEdit | Zed | Zotero | Obsidian |
| --- | --- | --- | --- | --- | --- | --- |
| Elements | 365 | 264 | 294 | 247 | 322 | 231 |
| `AXTitle`, not empty | 290 | 218 | 244 | 202 | 277 | 186 |
| `AXEnabled` | 365 | 264 | 294 | 247 | 322 | 231 |
| `AXMenuItemMarkChar` | 3 | 3 | 8 | 1 | 13 | 3 |
| `AXMenuItemCmdChar` | 90 | 106 | 71 | 86 | 30 | 44 |
| `AXMenuItemCmdVirtualKey` | 19 | 25 | 18 | 37 | 15 | 17 |
| `AXMenuItemCmdGlyph` | 7 | 13 | 6 | 25 | 3 | 5 |
| `AXMenuItemCmdModifiers` | 365 | 264 | 294 | 247 | 322 | 231 |
| `AXMenuItemPrimaryUIElement` | 364 | 263 | 293 | 246 | 321 | 230 |
| `AXIdentifier` | 310 | 237 | 261 | 181 | 271 | 162 |

- **The mark is a character.** A ticked item gave "✓". An item with no mark
  gave no value (`kAXErrorNoValue`).
- **The shortcut has four parts.** The key is a character, a virtual key code
  or a glyph. The modifiers follow the masks of `AXMenuItemModifiers` in
  `AXAttributeConstants.h`. Zero means Command alone, and 8 means no Command.
  An item without a shortcut gave modifiers 8 and no key.
- **No attribute marks a separator.** Each separator was an `AXMenuItem` with
  no title, no subrole and enabled false. Finder's tag colour row, with the
  identifier `cmdSetLabel:`, also had no title, but it was enabled.
- **No attribute marks an alternate.** Each item gave itself as
  `AXMenuItemPrimaryUIElement`, under `CFEqual`, alternates included.
  Accessibility lists an alternate as an ordinary sibling. It has the key of
  its primary item and other modifiers.
- **Titles repeat in one menu.** Safari's File menu lists "Close Window" twice
  and "Save As…" twice. Each pair differs only in its modifiers, 0 and 1. So a
  path of titles does not name one item.

### Presses in the background

| Press | Front app | Probe | Effect | Menu shown | Front app afterwards |
| --- | --- | --- | --- | --- | --- |
| Finder, File > New Finder Window | TextEdit | Pressed | Finder's standard windows went from 1 to 2 | No | Finder. The witness saw Finder activate |
| Finder, View > Show Path Bar | TextEdit | Refused: not enabled | `ShowPathbar` stayed absent | No | TextEdit |
| Finder, View > Show Path Bar | Finder | Pressed | `ShowPathbar` became 1 | No | Finder |
| Safari, File > New Tab | TextEdit | Pressed | Safari's tab elements went from 0 to 2 | No | TextEdit |
| TextEdit, File > New | Safari | Pressed | TextEdit's standard windows went from 1 to 2 | No | Safari |
| Safari, File > New Window | TextEdit | Pressed | A new Safari window | No | TextEdit |

Each press returned `kAXErrorSuccess` in 2 ms or less. No press showed a menu.
Safari and TextEdit stayed in the background. Finder came to the front after
New Finder Window, as it did after Command-N in
[the keystroke probe](keystroke-route-vm.md). That activation is Finder's own
reaction.

**While an app is in the background, it disables many items.** The run counted
the enabled items under each top-level menu, with the bar item, in both
states.

| App | Menu | Background | In front |
| --- | --- | --- | --- |
| Safari | View | 4 | 51 |
| Safari | Window | 8 | 36 |
| Finder | File | 6 | 17 |
| Finder | View | 4 | 35 |
| TextEdit | Edit | 12 | 40 |
| TextEdit | Format | 10 | 50 |
| Zed | View | 2 | 23 |
| Zed | Help | 3 | 12 |
| Zotero | Window | 8 | 28 |
| Obsidian | Window | 13 | 33 |

The transcript lists every menu. The items that stay enabled act on the app,
such as New Tab, New and New Window. The items that are disabled act on a
window, a document or a selection. AppKit enables an item through the key
window, and an app in the background has no key window. Zotero and Obsidian
keep their own menus enabled. They lose only the window items of the Window
menu, which macOS adds.

So a press in the background acts on an enabled item. But Koine refuses a
disabled item, so it cannot press a window item of Safari, Finder, TextEdit or
Zed in the background. The probe never pressed a disabled item.

### A held item when the app changes the menu

TextEdit had opened `front.txt`, `alpha.txt` and `beta.txt`. The holding probe
held the five items of File > Open Recent. Then TextEdit opened `gamma.txt`.

| Index | Held title | Title of the held element afterwards | `CFEqual` to the fresh item at |
| --- | --- | --- | --- |
| 0 | beta.txt | gamma.txt | 0 |
| 1 | alpha.txt | beta.txt | 1 |
| 2 | front.txt | alpha.txt | 2 |
| 3 | (separator) | front.txt | 3 |
| 4 | Clear Menu | (separator) | 4 |

Each held element still resolved, with no error. It answered with the title
of the item now at its index, and `CFEqual` called it equal to the fresh
element at that index. A full read of the menu bar and a second check gave the
same result. An exploration in another clone of the same image gave the same
result too.

So a held menu element names a position in a menu, not an item. `CFEqual` does
not show that the app replaced the item. The title shows it. An entry replaced
by another of the same title would pass both checks.

### Two items of one title

The probe opened a second Safari window. The Window menu then listed two items
titled "Start Page", at indices 28 and 29. Index 29 had the mark "✓".

- **The two held elements were distinct under `CFEqual`.** Each was equal to
  the fresh element at its own index.
- **Each press acted on its own window.** Safari was in front, with window
  103 focused. The press on index 29 left window 103 focused. The press on
  index 28 focused window 38.

### About This Mac

With TextEdit in front, the probe pressed `#0>About This Mac` through Safari.
The item gave its identifier `_aboutThisMacRequested:`. The press returned
`kAXErrorSuccess`.

- **The window of System Information opened.** It was the one new window at
  layer 0, and its process was
  `/System/Applications/Utilities/System Information.app`. OCR found "macOS"
  twice on the screen.
- **System Information came to the front.** Before the press, TextEdit was in
  front. The witness on Safari saw no menu, and the front app changed to System
  Information. That activation is the reaction of the system.

The capture [about-this-mac.png](app-menus-vm/run-20261129T011829/about-this-mac.png)
shows the window. No permission dialog appeared at any of the four checks.

## What the run establishes

- Koine can read the whole menu bar of these six apps through public
  Accessibility, without opening a menu, activating the app or sending a key.
  The apps use AppKit, Zed's own toolkit, the engine of Firefox and Electron.
- A read took 79 ms to 3.9 s in this run. A read of Safari in the background
  was the slowest. In run 2 it did not finish within 5 s.
- No top-level menu of these apps waits for opening. Some submenus are empty
  to Accessibility, and a read cannot tell why.
- Koine can recognise the Apple menu by the identifiers of its items.
- `AXPress` acts on an enabled item while its app is in the background, and it
  adds no activation. An app can still activate itself as its reaction.
- Window items of AppKit apps and Zed are disabled in the background.
- A held element follows its position. Only the comparison of title and
  shortcut catches a replaced item.
- Two items of one title are distinct elements, and each press acts on its
  own item.
- Neither a read nor a press raised a permission dialog for a process that
  holds Accessibility consent.

## What the run does not establish

- **Another macOS release.** The launcher image runs macOS 27.0.1. A later
  release needs a new run of this task.
- **Chromium and Qt apps.** Dia and Telegram need accounts that the VM does
  not have.
- **Whether a submenu with no items fills on opening.** The run opened no
  submenu. The on-screen title of Import From Device suggests it, but the run
  did not read that submenu open.
- **A press on a disabled item.** The probe refuses it, as Koine will.
- **A press on an alternate.** The run pressed no alternate.
- **How Koine behaves.** The probe reads and presses as Koine may, but it is
  not Koine.
- **The height of a separator.** The probe did not read the size of items.

## Earlier runs

A first run stopped before its first read. The script used an associative
array, which `/bin/bash` 3.2 on the host does not have. Its transcript was not
kept. The repository keeps the transcripts of the four later runs before the
cited one.

- [app-menus-20261128T220809.log](app-menus-vm/app-menus-20261128T220809.log)
  stopped after the first read. The read of Safari in the background returned
  `kAXErrorCannotComplete` after the 5 s messaging timeout. The probe gave no
  tree, and the script then failed on the empty answer. An exploration clone
  read Safari five times, with and without the witness. Each read finished in
  97 ms to 211 ms. Since then, the run records such an error and reads again.
- [app-menus-20261128T221619.log](app-menus-vm/app-menus-20261128T221619.log)
  passed every step up to About This Mac. Then the window witness refused its
  `stack` command, which needs a process identifier. A later check showed that
  four of its quiet witnesses had ended at their 90 s limit before their reads.
- [app-menus-20261128T233138.log](app-menus-vm/app-menus-20261128T233138.log)
  failed at the first control. Its capture shows the File menu open, but the
  witness had ended at its 90 s limit before the click. The witness now watches
  for up to 900 s and reports what ended the watch. The run fails when a
  witness did not watch the whole of its action.
- [app-menus-20261129T002419.log](app-menus-vm/app-menus-20261129T002419.log)
  stopped when the agent reported twelve false timeouts while the witness
  started. Since then, one guest command runs the witness and the probe for
  each action.
