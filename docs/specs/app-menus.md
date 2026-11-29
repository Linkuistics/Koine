# App menus

**This design delivers the app menu bar in Koine 0.8.0. This tree serves
target capture, both reads and both presses.**

The menus provider is release 1.0.0 with schema 1.0.0, the first
menus provider. It captures a target app, and it reads the app menu bar and
the Apple menu of that app, in front or in the background. It also presses one
item that a read listed. The design is in the
[menus design](../design/menus-schema.graphql), with
[example operations](../design/menus-operations.graphql), and
`task design:app-menus-check` checks both.

The [machine contract](machine.md) owns the transport, the grants, the errors
and the capability disclosures. The
[workflow providers spec](workflow-providers.md#authority-allocation) allocates
the authority of every workflow effect. This spec owns the menus surface. The
[app menus views](../design/app-menus/index.html#discussion) draw its model,
its press and its authority.

## Problem

A Koine client needs the menus of an app as data, and it needs to press one
item of them. A command palette lists every item of the front app and lets
its user search them. An LLM agent finds an action by its title and runs it,
as a person does with the menu. Each app row of Antony's Modaliser
configuration sends the keyboard shortcut of a menu item. Modaliser reads no
menu bar, so Koine has no mechanism to port.

The [menu probe](../verification/app-menus-vm.md) found three facts that the
design must meet. A held menu element names a place in a menu, not an item,
so the app can put another item there. An app in the background disables many
items that act on a window or a document. Accessibility also lists the Apple
menu as the first menu of every app, but its items act on the whole Mac.

## Solution

A client captures a target under `menus:read`. Then it reads the app menu bar
of that target, or the Apple menu in a read of its own. A read walks the
Accessibility tree of the menu bar and returns every item at once. It never
opens a menu, brings the app to the front or sends a key.

The client presses an item under `menus:control`, with the reference that the
read gave. Koine holds the Accessibility element of each listed item. Before a
press, it reads that element and the other items of its menu again, and it
compares them with the read. It presses only while the menu still lists the
element and the item is enabled with the same title and shortcut. Each other
title and shortcut of that menu must also be unchanged. Then it performs the
Accessibility press action, with no keystroke and no activation call.

A press on an item of the Apple menu is a separate operation. It needs
`menus:control` and `desktop:control`, because those items act on the whole
Mac. Each press tests the live menu bar again, so an item of the Apple menu
never passes the press of app items. Each refusal that presses nothing is an outcome of the receipt, as in
[app input](app-input.md#solution). A provider error carries a kind and a
message, and no reason that a client can read.

## Targets

### Target capture

A menus target names one process incarnation. Two reads return one, and each
needs `menus:read`:

- `menusFrontTarget` returns the front app. It is null when macOS reports no
  front app.
- `menusTarget(process:)` returns the process incarnation that the client
  captured, as `{ pid, startedAt }`. An absent process, a live process
  identifier with another start instant, or a process that is not an app is
  ordinary null.

A target gives the name and the bundle identifier of the app, its protection,
and a reference. Capture works as in [app input](app-input.md#target-capture),
with the same name, the same test for an app and the same front app. The
reference is a menus reference, `koine://menus/target/<pid>/<start>`. The
start is the start instant in whole microseconds since the Unix epoch. A
menus reference is not an input reference or a desktop reference, and no
reference converts to another.

### The protected target

Koine refuses one protected target, Koine itself. It recognises Koine by the
process identifier of the Koine process, and by the bundle identifier of
Koine. A protected target has no reference. A read through a menus reference
that names Koine reports the status `PROTECTED_TARGET`, and it reads nothing.
So no read holds an item of Koine. A press still refuses a reference that
names the Koine process, before it looks for a held element.

Koine refuses itself, because a press in its Settings window could approve the
grant request of the client that sends it. Then `menus:control` would give
every capability. Every other app is a target under the capabilities, System
Settings included, as Antony ruled for app input.

## Reads

### The app menu bar

`menusAppMenuBar(target:)` reads the menus of the app in menu bar order,
without the Apple menu. Each menu gives its title, whether the app enables it,
and its items. The items of a menu form one flat list, which holds every item
of the menu and of its submenus. Each item comes before the items of its
submenu, and it gives its depth. Depth 0 is an item of the menu itself, depth
1 is an item of its submenu, and so on.

So a client rebuilds the tree in one pass, at any depth. A nested type would
make a client spell the depth of its query. A bookmark folder can nest deeper
than any query that a client writes. The machine contract also limits
a query to depth 16. In the probe, the deepest item was three levels below the
menu bar.

The client owns the filtering, the search and the presentation of the items.
Koine adds no ranking, and it adds no item that the app does not list.

### The Apple menu

`menusAppleMenu(target:)` reads the Apple menu in a read of its own. Its items
act on the whole Mac. They include About This Mac, System Settings, Recent
Items, Force Quit, Sleep, Restart, Shut Down, Lock Screen and Log Out. Its
list of items has the form of the list of a menu.

Koine reads the Apple menu through the menu bar of the target that the client
names. In the probe, Accessibility listed the same 21 items in each of six
apps. A press through Safari in the background opened About This Mac. So a
client can name any app as the target, in front or in the background. The
Recent Items submenu lists recent apps and documents without opening.

### How Koine recognises the Apple menu

Accessibility lists the Apple menu as the first menu bar item of every app.
Its bar item has the process of the app as its owner, and no identifier. So
neither the owner nor the identifier of the bar item tells the Apple menu
apart. Its items do. Each item has a selector name of the system as its
identifier, and the first item has `_aboutThisMacRequested:`.

Koine uses two signals, the place and the content:

- **The place.** The first menu bar item is the place of the Apple menu. The
  read of the app menu bar never lists that menu, whatever it holds.
- **The content.** A menu that holds an item with the identifier
  `_aboutThisMacRequested:`, at any depth, is the Apple menu.

The read of the Apple menu lists the first menu only when its content names
it. Otherwise the status is `NO_APPLE_MENU`, and the read lists nothing. The
read of the app menu bar reports the status `MISPLACED_APPLE_MENU` when a
later menu holds that identifier, and it lists nothing. Each press tests both
signals again on the live menu bar, as "The check before a press" states.

So `menus:control` alone reaches an item of the Apple menu only when both
signals fail together. A macOS release would have to move the Apple menu from
the first place and also change its identifiers. In the probe, six apps on
macOS 27.0.1 put About This Mac in the first menu, at depth 0. No menu of an
app held an identifier of the Apple menu. A new macOS release needs a new run
of the probe.

The place signal costs one menu. An app whose first menu is not the Apple menu
loses that menu from both reads. No app in the probe had such a menu bar.

### Items

Each item gives these fields, from one Accessibility call for each item:

| Field | Meaning | Accessibility source |
| --- | --- | --- |
| `title` | The title of the item. Empty when the item gives none. | `AXTitle` |
| `separator` | Whether the item is a separator. | An item with no title that is disabled, with no shortcut and no submenu |
| `enabled` | Whether the app enables the item now. | `AXEnabled` |
| `ticked` | Whether the item shows a mark before its title. | A value of `AXMenuItemMarkChar` |
| `shortcut` | The keyboard shortcut. Null when the item gives no key. | `AXMenuItemCmdChar`, `AXMenuItemCmdVirtualKey`, `AXMenuItemCmdGlyph` and `AXMenuItemCmdModifiers` |
| `submenu` | Whether the item has a submenu, and whether Koine knows its items. | The `AXMenu` child of the item |
| `ref` | The item reference for a press. Null for a separator. | The held element |

A title is what the item gives Accessibility, and it can differ from the
screen. TextEdit gave the title `<<Import From Device - unlocalized>>` to an
item that its open File menu showed as "Insert from iPhone or iPad". Item
titles can name open windows, recent documents and visited web pages. The
`menus:read` disclosure states that reach.

Accessibility marks no separator. In the probe, each separator was an item
with no title, no subrole and enabled false. Finder's row of tag colours also
had no title, but it was enabled. So Koine reports a separator only for an
item that has no title, is disabled, and has no shortcut and no submenu. A
disabled item with no title reads as a separator, and a press could not act on
it.

`ticked` is true when the item gives a mark. The probe saw only the mark ✓,
and an item with no mark gave no value. Koine reports no other state of the
mark.

Accessibility lists an Option-key alternate as an ordinary sibling, after its
primary item. The alternate has the key of its primary item and other
modifiers. No attribute marks an alternate, because each item named itself as
its primary element. So Koine lists an alternate as an ordinary item. Safari's
File menu lists "Close Window" twice, with different modifiers, and the two
are two items with two references.

### Shortcuts

The app gives the key of a shortcut in one of three forms: a character, a
virtual key code, or a glyph with both. Koine reports each part that the app
gives, and null for each part that it does not give. A client maps a key code
or a glyph to a symbol itself. The glyph numbers are in the glyph table of the
macOS Accessibility header.

The modifiers follow the mask of `AXMenuItemCmdModifiers`. The SDK header
names four bits: Shift, Option, Control, and a bit that means no Command. So a
mask of 0 means Command alone. The probe also saw bit 16, which the header
does not name. It was on the shortcuts that use the Globe key, such as Enter
Full Screen and the tiling items of the Window menu. Koine reports it as
`FUNCTION`.

| Mask bit | Value | Modifier |
| --- | --- | --- |
| 0 | 1 | `SHIFT` |
| 1 | 2 | `OPTION` |
| 2 | 4 | `CONTROL` |
| 3 | 8 | No `COMMAND`. When the bit is clear, the list holds `COMMAND`. |
| 4 | 16 | `FUNCTION` |

A mask with any other bit gives null modifiers, because Koine cannot name
that modifier. A key with no mask also gives null modifiers, because Koine
cannot tell which modifiers the menu shows. An item without a key gives no
shortcut, whatever its mask. In
the probe, such items gave the masks 0 and 8.

### Unknown submenus

An item with a submenu has the state `LISTED` or `UNKNOWN`, and an item with
no submenu has the state `NONE`. Accessibility can list a submenu with no
items. Then Koine cannot tell an empty submenu from one that the app fills
only when it opens. So Koine reports the state `UNKNOWN`, never `LISTED` with
no items.

The probe found two such submenus in six apps. Safari's History > Recently
Closed was empty, because the run closed no tab. TextEdit fills its File >
Import From Device on opening, as the open menu showed. No top-level menu
waited for opening.

A read did not fill either submenu, and Open Recent listed its entries without
opening. So no read counts as opening, and Koine opens no submenu. Opening
belongs to the context menus item of the roadmap.

### An app without a menu bar

An app can give Accessibility no menu bar. Then the read reports the status
`NO_MENU_BAR`, and its list is null. A list is never empty for that reason. An
empty list of menus means that the menu bar holds the Apple menu alone.

### Reading

The provider reads in this order:

1. Without Accessibility consent, it reports `os-permission` and reads
   nothing.
2. A malformed or wrong-kind reference raises `unavailable`.
3. When the reference names the Koine process, the status is
   `PROTECTED_TARGET`, and it reads nothing.
4. It resolves the target. An ended process, a process with another start
   instant, or a process that is not an app raises `unavailable`. An app with
   the bundle identifier of Koine gives `PROTECTED_TARGET`.
5. It reads the `AXMenuBar` attribute of the app. When the app gives none, the
   status is `NO_MENU_BAR`.
6. It walks each menu bar item that the read covers, the `AXMenu` under it,
   and each item and submenu in turn. It reads the fields, the identifier and
   the children of each item with one `AXUIElementCopyMultipleAttributeValues`
   call. For an item with children, it reads the role of each child, and then
   the children of the `AXMenu` child. It performs no action.
7. At a read of the app menu bar, a later menu that holds the identifier of
   About This Mac gives `MISPLACED_APPLE_MENU`. The read then holds nothing.
8. It holds the element of each listed item, and the status is `READ`.

The read of the Apple menu covers the first menu bar item alone. The read of
the app menu bar covers every other menu bar item.

A walk visits each element once, so its time grows with the size of the
menus. In the probe, a read took between 79 ms and 3.9 s, and the read of
Safari in the background was the slowest. The engine answers each request
after 5 s, and it gives a provider no deadline. Then it cancels the request,
but a call that is in native code continues. So the provider bounds its own
walk with one deadline:

- The deadline is 4 s after the provider starts the read.
- Before each Accessibility call, the provider sets the messaging timeout of
  the element. The timeout is 2 s, or the time left before the deadline when
  that is less.
- The provider starts no call after the deadline, or after the engine cancels
  the request. It never sets a timeout of 0, because 0 gives the element the
  global timeout of the process.
- When the deadline passes, when the engine cancels the request, or when a
  call fails, the read fails.

So a call can end after the deadline only by the time that macOS takes to
return from its timeout. The deadline starts when the provider starts the
read, after the engine admits the request. The admission and the answer share
the last second of the 5 s of the engine.

A failed read reports `failed`, and it returns no partial tree. So a list of
menus is complete or absent, and the client reads again.

### Limits of a read

- **A read is a snapshot.** An app changes its menus with its state, and a
  read reports them as they were. The enabled state of an item changes when
  the app comes to the front.
- **An unknown submenu can be empty.** Koine cannot tell it from a submenu
  that the app fills when it opens.
- **A slow app fails the read.** A read fails when an element does not answer
  within its timeout, or when the walk reaches its deadline 4 s after it
  starts.
- **The first menu is never a menu of the app.** An app whose first menu is
  not the Apple menu loses that menu from both reads.
- **An Apple menu in another place stops the read.** When a later menu holds
  the identifier of About This Mac, the read of the app menu bar lists
  nothing.
- **Koine infers a separator.** A disabled item with no title, no shortcut and
  no submenu reads as a separator.
- **A title comes from Accessibility.** It can differ from the title on the
  screen.

## Presses

### Item references

An item reference names the Accessibility element that the provider holds for
one listed item. Its form is
`koine://menus/item/<pid>/<start>/<session>/<token>/<check>`:

- `<pid>` and `<start>` name the process incarnation.
- `<session>` names the run of the provider that holds the element, as 16
  hexadecimal digits. A reference from another run names nothing.
- `<token>` names the held element in that run, as a decimal number from 1.
- `<check>` is the first 16 hexadecimal digits of an HMAC-SHA256. It covers
  the other parts of the reference, and the title and the shortcut that the
  read gave. It also covers the titles and the shortcuts of every item of
  the menu that lists the element, in their order. A shortcut counts as its
  character, its key code, its glyph and its raw mask.
- The key of the HMAC is a random secret of 32 bytes. The provider makes a new
  key when its run starts. It never serves the key, and it never writes it to
  disk.

The provider compares each listed element with the elements that it holds for
that process, by `CFEqual`. So one element keeps one token across reads. Two
reads give it the same reference while the titles and the shortcuts of its
menu stay the same.
Two items of one title are two elements. In the probe, the two "Start Page"
items of Safari's Window menu were distinct under `CFEqual`, and each press
acted on its own window.

The provider also holds the menu that lists each element, and the read that
found it. After a read of the app menu bar, it keeps only the elements of the
app menu bar that this read listed for that process. A read of the Apple menu
does the same for the elements of the Apple menu.

A read that lists nothing,
such as one with the status `MISPLACED_APPLE_MENU`, leaves no element of that
read for the process. A separator gets no reference, so the provider holds no
separator. At each read, the provider checks whether each process with held
elements still runs, and it drops the elements of each process that ended. So
the held elements stay within the menus that the apps list now.

### Why a reference carries check digits

A held element follows its place, not its item. In the probe, TextEdit
replaced its Open Recent entries. Each held element then answered with the
title of the entry now at its place, and `CFEqual` called it equal to the
fresh element there. So the element alone cannot show that the app replaced
the item. The check digits bind each reference to the item and to its menu,
as its read saw them.

The check of the whole menu is conservative, as the requirements permit. When
TextEdit opened `gamma.txt`, its Open Recent menu grew from 5 items to 6, and
every entry moved down one place. So the check refuses each old reference into
that menu, even when an entry keeps its title. A press also refuses after an
unrelated change in the same menu, and the client reads again. Antony chose
this rule on 29 November 2026.

The key makes the check digits a proof that a read of this run issued them.
A client that builds a reference, or edits one, cannot compute check digits
that pass. So a press acts only on the values that a read listed for that
element and its menu. A reference that fails the check gets the outcome
`CHANGED`, and Koine presses nothing.

The design rejected six other identities:

- **A path of titles.** Titles repeat in one menu. Safari's File menu lists
  "Close Window" twice and "Save As…" twice, and each pair differs only in
  its modifiers. The requirements also forbid a choice by title, position or
  path.
- **The `AXIdentifier` attribute.** Many items have none, and Zed and Obsidian
  give none to their menu bar items.
- **The held element alone.** It passes the replaced Open Recent entry.
- **The title and the shortcut of the item alone.** They pass a replacement
  with the same title and shortcut. When the first of two Safari windows
  titled "Start Page" closes, the entry of the second moves into its place.
  Then a check of the item alone presses the second window.
- **A digest with no key.** A client that holds a token can compute the check
  digits of a replacement that no read listed. Then every check passes.
- **The values of each read, held by the provider.** A fresh token for each
  read would need a rule that drops old reads, and a client would see its
  references expire.

The reference is opaque by contract. So a later release can change this
scheme without a change to a client.

### The check before a press

Koine presses an item only when all of these hold:

- The reference names an element that the provider holds, and the process
  incarnation is live.
- The menu that listed the element still lists it, under `CFEqual`.
- The live place of the element matches the press. An app item is under a
  later menu bar item. No menu above it is the Apple menu by its content. An
  Apple menu item is under the first menu bar item, and that menu is the Apple
  menu by its content.
- The check digits of the reference match a fresh read. That read gives the
  title and the shortcut of the element and of each item of its menu.
- The item has no submenu.
- The app enables the item.

Any other result refuses, and Koine presses nothing. Koine never chooses
another item by title, position or path.

### Pressing an item of the app

`menusPressItem(item:)` presses one item of the app menu bar under
`menus:control`. The provider acts in this order:

1. Without Accessibility consent, it reports `os-permission`.
2. A malformed or wrong-kind reference raises `unavailable`.
3. When the reference names the Koine process, the outcome is
   `PROTECTED_TARGET`. This check comes before the search for a held element.
   So the refusal holds for any reference that a client builds.
4. It resolves the reference to a held element. A reference that names no
   held element raises `unavailable`. One from another run of the provider
   names no held element.
5. When the item came from a read of the Apple menu, the outcome is
   `APPLE_MENU_ITEM`.
6. When the process incarnation ended, it raises `unavailable`.
7. It lists the items of the menu that listed the element. When that list does
   not hold the element, it raises `unavailable`.
8. It follows `AXParent` from that menu up to its menu bar item. It finds the
   place of that item among the children of the live `AXMenuBar`. It reads
   the identifiers of the items of each menu on the way. The first menu bar item gives
   `APPLE_MENU_ITEM`. So does a menu on the way that holds the identifier of
   About This Mac. When Koine cannot follow the way, it raises `unavailable`.
   A way of more than 32 menus counts as a way that Koine cannot follow.
9. It reads the title, the shortcut, the enabled state and the submenu of the
   element in one call. It reads the title and the shortcut of each other
   item of that menu, with one call for each item. When the check digits of
   the reference do not match these values, the outcome is `CHANGED`.
   Otherwise, a submenu gives `HAS_SUBMENU`, and a disabled item gives
   `DISABLED`.
10. It performs `AXPress` on the element, and the outcome is `PRESSED`.

Steps 1 to 9 press nothing. When Accessibility reports an error at step 10,
the result is `failed`, because the app can have acted.

A press uses the deadline and the timeouts of a read, from the moment that it
starts. It starts `AXPress` only before the deadline, and only when the engine
did not cancel the request. Otherwise the result is `failed`, and Koine
pressed nothing.

A changed item needs a fresh read, so `CHANGED` comes before `DISABLED`. A
disabled item keeps its reference.

Antony decided on 29 November 2026 that Koine refuses a disabled item and adds
no activation. A client that needs a
window item of an app in the background focuses a window of that app first,
with `desktopFocusWindow` under `desktop:control`. Then it presses the same
reference again, in a later request. When the focus changes a title or a
shortcut in that menu, such as the title of Edit > Undo, that press gives
`CHANGED`. Then the client reads again and presses the new reference.

### Pressing an item of the Apple menu

`menusPressAppleMenuItem(item:)` presses one item of the Apple menu under
`menus:control` and `desktop:control`. It acts in the same order, with changes
at steps 5 and 8. At step 5, an item from a read of the app menu bar gives
`APP_MENU_ITEM`. At step 8, the element must be under the first menu bar item,
and that menu must hold the identifier of About This Mac. Otherwise the
outcome is `APP_MENU_ITEM`.

The Apple menu press is an operation of its own, because Koine fixes the
grants of each operation before it runs. A menus grant alone presses the items
of apps only. Space switching needs input control and desktop control for the
same reason. Both aim at an effect of the system, not at the reaction of an
app. The [provider authority decision](../adr/provider-authority-follows-effects.md)
records this rule and the options that it rejects.

The items include Sleep, Restart, Shut Down, Lock Screen and Log Out.
"Restart…", "Shut Down…" and "Log Out" with the name of the user ask before
they act. But each has an Option-key alternate without the ellipsis, which
acts at once. The trees of the probe hold their identifiers:
`_restartNowRequested:`, `_shutDownNowRequested:` and `_logOutNowRequested:`.
No test or acceptance run of Koine 0.8.0 presses any of these items. About This
Mac is the press that proves the operation.

### What a press reaches

`AXPress` asks the app to act as if the user chose the item. In the
[probe](../verification/app-menus-vm.md#presses-in-the-background), presses
on Safari's New Tab, TextEdit's New and Finder's New Finder Window acted while
another app was in front. Each press returned in 2 ms or less, and no press
showed a menu. Safari and TextEdit stayed in the background. Finder came to
the front after New Finder Window, as it does after Command-N.

That activation is Finder's own reaction. Koine never brings the app to the
front, and it never focuses a window first. A press posts no event and sends
no keystroke. The reaction of an app to a press is not a Koine effect. The
app can open or focus a window, or come to the front. About This Mac opened
System Information and brought it to the front, which is the reaction of the
system.

An app in the background disables many items. In the probe, Safari, Finder,
TextEdit and Zed disabled the items that act on a window, a document or a
selection. AppKit enables such an item through the key window, and an app in
the background has no key window. Zotero and Obsidian kept their own menus
enabled. They lost only the window items of the Window menu, which macOS adds.

### Limits of a press

- **A menu that looks the same.** The app can move its items so that every
  title and shortcut of the menu stays the same, in its order. Two items of
  one title can trade places, for example. Then the check passes, and Koine
  presses the item now at the place of the held element.
- **A change elsewhere in the menu refuses.** A press refuses when any title
  or shortcut of its menu changed since the read, also for an unrelated item.
  The client reads again.
- **The race.** The app can change the menu between the check and the press.
  Then the press acts on the item at that place.
- **A disabled item.** An app in the background disables many window and
  document items. A client focuses a window of the app first.
- **Alternates.** The probe pressed no Option-key alternate, so it did not
  establish what `AXPress` on an alternate does.
- **A reused process identifier.** Accessibility names a process by its
  identifier alone. So a held element can address a new process with the same
  identifier, as the
  [public Accessibility decision](../adr/desktop-automation-uses-public-accessibility.md)
  accepts.
- **The receipt says only that Koine pressed the item.** It does not say what
  the app did.
- **No reference survives a restart.** A reference from another run of the
  provider raises `unavailable`, and the client reads again.

## Authority, consent and failures

| Field | Capability |
| --- | --- |
| `menusFrontTarget`, `menusTarget` and every field of `MenusTarget` | `menus:read` |
| `menusAppMenuBar`, `menusAppleMenu` and every field of `MenusAppMenuBar`, `MenusAppleMenu`, `MenusMenu`, `MenusItem` and `MenusShortcut` | `menus:read` |
| `menusPressItem` and every field of `MenusItemPressReceipt` | `menus:control` |
| `menusPressAppleMenuItem` and every field of `MenusAppleMenuPressReceipt` | `menus:control` and the additional requirement `desktop:control` |

Read does not imply control, and control does not imply read. A client that
holds an item reference can press it with `menus:control` alone. A capability
error on `menusPressAppleMenuItem` carries `requiredCapabilities` as
`["menus:control", "desktop:control"]`. Menus declares no other additional
requirement.

The [additional capability rules](machine.md#additional-capability-requirements)
make the desktop provider an owner of the menus contribution. If the desktop
provider is not admitted, the missing-owner cascade removes the whole menus
contribution, the reads included. Input has the same dependency on desktop.

Both reads and both presses use the Accessibility consent of Koine. Each
checks `AXIsProcessTrusted` before any other step, and no step asks for
consent. `AXPress` posts no event, so a press needs no posting access. The
error names `accessibility`. Target capture needs no consent, as in app input.
In the probe, neither a read nor a press raised a permission dialog.

| Condition | Result |
| --- | --- |
| A capture or a read without `menus:read`, a press without `menus:control`, or an Apple menu press without both control capabilities | `permission`, `capability`. Koine refuses before any effect. |
| No Accessibility consent at a read or a press | `permission`, `os-permission`, `accessibility`. Koine read or pressed nothing. |
| A malformed, wrong-kind or stale target reference, or a process that is not an app, at a read | `unavailable`. Koine read nothing. |
| A target that is Koine, at a read | The status `PROTECTED_TARGET`, with no error and no list. |
| An app that gives no menu bar | The status `NO_MENU_BAR`, with no error and no list. |
| A first menu without the identifier of About This Mac, at a read of the Apple menu | The status `NO_APPLE_MENU`, with no error and no list. |
| A later menu that holds the identifier of About This Mac, at a read of the app menu bar | The status `MISPLACED_APPLE_MENU`, with no error and no list. |
| An element that does not answer, a failed Accessibility call, a cancelled request, or a walk that reaches its deadline | `failed`, with no partial list. |
| An item reference that is malformed, of the wrong kind, from another run or for no held element. An ended process, or an item that its menu no longer lists. | `unavailable`. Koine pressed nothing. |
| An item in Koine | The outcome `PROTECTED_TARGET`, with no error. Koine pressed nothing. |
| An item of the other press operation, by the read that listed it or by its live place | The outcome `APPLE_MENU_ITEM` or `APP_MENU_ITEM`, with no error. Koine pressed nothing. |
| A changed title or shortcut in the menu of the item, check digits that a read did not issue, a submenu, or a disabled item | The outcome `CHANGED`, `HAS_SUBMENU` or `DISABLED`, with no error. Koine pressed nothing. |
| A check that does not finish before the deadline, or a cancelled request, at a press | `failed`. Koine pressed nothing. |
| An Accessibility error at the press itself | `failed`. Koine cannot say whether the app acted. |
| No front app, or an absent or non-app captured process, at a capture | Null, with no error. |

The [provider authority decision](../adr/provider-authority-follows-effects.md)
allocates the reads and the press of app items to menus. It allocates the
press of the Apple menu to menus and desktop together. The
[public Accessibility decision](../adr/desktop-automation-uses-public-accessibility.md)
covers the held elements and the limits that Koine accepts.

## Versions and composition

- The application is 0.8.0. The menus provider is release 1.0.0 with schema
  1.0.0, bundle `Menus.koineprovider` and signing identifier
  `dev.antony.Koine.provider.menus`. The sealed catalogue enables the menus
  slot with them.
- The manifest names framework major 1 with minimum minor 1, and the required
  feature `additional-capabilities-v1`.
- Menus requires no disclosure feature of the host. Every released host keeps
  the menus slot reserved-only, so it refuses a menus bundle before load with
  the reason `reserved-only`. A grant request with an unknown capability
  fails, so no earlier grant holds a menus capability.
- The addition to the `desktop:control` disclosure names a press that needs
  `menus:control` in the same grant. So no earlier grant gets that reach
  either. A later menus release that widens the reach adds a disclosure
  feature, as the
  [host-feature decision](../adr/native-workspace-requires-disclosure-capable-host.md)
  requires.
- Desktop and workspace stay at release 1.0.2 with schema 1.0.2. Input stays
  at release 1.0.0 with schema 1.0.0. The core advertises no new host feature.
- In canonical order, menus composes between the input and workspace
  providers. The signed application serves the conformance profile
  `core-desktop-input-menus-workspace-extension-host`. Its design is the
  composed schema `desktop-input-menus-workspace-schema-extension-host.graphql`,
  which the implementation adds beside the other composed designs.

The `menus:read` and `menus:control` disclosures, and the addition to the
`desktop:control` disclosure, are in the machine contract, under
[capability disclosures](machine.md#capability-disclosures).

## Test seams

The seams are the ones that Antony agreed for this grove:

- **L.** A test target `MenusProviderLogicTests` feeds plain values to the
  pure menus logic, and nothing reaches Accessibility. It covers the fields of
  an item, the shortcut mask, the separator and the unknown submenu. It covers
  the split of the Apple menu from the menus of the app, and an Apple menu in
  a later place. It covers the check digits, the refusal after a change
  elsewhere in the menu, and the refusal of check digits that a client built. It also covers the decision to press or refuse after a
  fresh read, the refusal of a submenu and the refusal of Koine. It covers an
  item whose live place moved under the other menu, and the deadline of each
  call.
- **G.** `KoineServerTests` load the real menus bundle and query it over
  loopback. A menus read grant cannot press. Input and desktop grants cannot
  read or press menus. Menus control alone cannot press an Apple menu item,
  and desktop control alone cannot either. A denied or revoked grant refuses.
  The tests also cover the descriptions and the served disclosures.
- **G safety.** A G test calls a press only where Koine refuses before it
  presses. A stale item, the Koine process, a reference of another kind and a
  missing grant are such cases. No G test presses an item of a real app or an
  item of the Apple menu.
- **The refusal of a submenu.** A G test cannot hold an item with a submenu.
  Only a read of a real app holds an item, and no G test reads one. So the L
  tests and the V refusals cover this refusal. Antony chose this change to the
  agreed seams on 29 November 2026.
- **N.** The compatibility tasks run the signed menus bundle against the new
  host and the released 0.7.0 host. The new host loads it, and the 0.7.0 host
  refuses it before load.
- **V.** One TestAnyware VM run through a new Taskfile task, with independent
  witnesses. It checks the menus disclosures in the Settings window, for a new
  grant request and for an existing grant after a restart. It reads the menu
  bars of Safari, Finder, TextEdit, Zed, Zotero and Obsidian. An independent
  Accessibility reader agrees with each read. No read opens a menu or changes
  the front app, and the Apple menu appears only in its own read.
- **V presses.** Koine presses chosen items in Safari, Finder and TextEdit, and
  a witness sees each effect. One press goes to an app in the background, with
  TextEdit in front.
- **V refusals.** Koine refuses a replaced Open Recent entry in TextEdit, a
  disabled item and an item with a submenu. A press on the second of two Safari windows of one title acts
  on the second window. With both grants, a press on About This Mac opens its
  window, and with menus control alone the same press refuses.

Every test app runs in a VM without an account, so the plan holds no check on
Antony's Mac.

## Out of scope

- Opening a menu or a submenu, and context menus. They belong to the context
  menus item of the roadmap, which reuses the lifecycle of held interactions.
- Status-item menus and Dock menus.
- The filtering, search and ranking of items, which stay with the client.
- Menu-item icons.
- A press on a disabled item, and an activation that Koine adds before a
  press. Antony decided against both.
- A press by title, position or path.
- A new capability model. Issue #38 holds that idea.
