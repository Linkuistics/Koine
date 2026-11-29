# App menu bar: VM acceptance

This record is the V seam of the app menu bar. Koine 0.8.0 bundles menus
release 1.0.0. A client with `menus:read` reads the app menu bar of an app,
and it reads the Apple menu in a read of its own. A client with
`menus:control` presses one item that a read listed. A press on an item of the
Apple menu also needs `desktop:control`. The run accepts the happy path of
these operations on the signed bundle, in one clean VM.

The notarised 0.8.0 bundle passed the same run again, as the
[release checks](#release-checks-on-the-notarised-bundle) state.

**The accepted run passed every step.** Koine read the app menu bars of
Safari, Finder, TextEdit, Zed, Zotero and Obsidian in the background. The
independent Accessibility reader agreed with each read, item by item. The
menu witness saw no menu open and no change of the front app during any read
or press. The Apple menu appeared only in its own read, and the reader agreed
with that read too.

**The presses acted, and the refusals pressed nothing.** Under `menus:control`
alone, Koine pressed Safari New Tab with TextEdit in front, and TextEdit New
with Safari in front. Each app acted and stayed in the background. Finder's
path bar item acted with Finder in front. Each of two Safari windows of one
title took the focus from its own Window entry.

Koine refused a disabled item, an item with a submenu and a replaced Open
Recent entry, and none of them had an effect. With `menus:control` alone, the
press of About This Mac refused. With `desktop:control` too, it opened the
window of System Information. No permission dialog appeared.

**The disclosures hold.** The create-grant view, the request view and the
grant list showed the served `menus:read` and `menus:control` texts. They also
showed the Apple menu sentences of the `desktop:control` text. After a
restart, the grants were unchanged, and the grant list showed the same texts.
The served descriptions of the reads and the presses state their reach.

The transcript is
[app-menus-acceptance-20261129T185924.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T185924.log).
The compatibility record is [app-menus-compatibility.md](app-menus-compatibility.md).

## Procedure

```sh
task app:vm-verify-app-menus        # scripts/vm-verify-app-menus.sh
```

The task starts a clone of the prepared launcher image
(`task launchers:prepare`). That image holds Zed, Zotero and Obsidian past
their first runs. The task installs the signed `Koine.app` in the clone. It
reads and presses no menu on the host, and it never starts the application
there. Its name is apart from `task app:vm-verify-menu-bar`, which checks the
menu bar item of Koine itself.

Koine never witnesses its own reads and presses. Each witness is a tool that
shares no code with Koine:

- `Fixtures/AppMenuProbe` is an independent Accessibility reader. It walks the
  menu bar of an app with its own code, and it performs no action. The probe
  of `menu-probe-k2` is the same tool.
- `Fixtures/MenuWitness` watches one app during each Koine read and press. It
  reports a menu that opens, from the notifications of the app and from the
  windows at the menu level. It also reports each change of the front app.
- `Fixtures/WindowIdentityProbe` names the front app and its focused window,
  and it lists the windows of an app.
- The TestAnyware agent's accessibility snapshot counts Safari's tabs.
- `defaults read com.apple.finder ShowPathbar` reads Finder's path bar
  setting.
- OCR of the guest screen reads the menu bar and the window of About This Mac.

`scripts/vm-verify-app-menus-check.py` compares each read of Koine with the
tree of the probe. It projects the tree onto the fields of a Koine item by
the rules of [the menus contract](../specs/app-menus.md#items). The script
writes those rules again from the contract, and it shares no code with
Koine. It compares the menus, their order, their titles and enabled states,
and each item in order. For an item, it compares the depth, the title, the
separator, the enabled state, the tick, the shortcut and the submenu state. A
menu can change between the two reads, so a disagreement reads both once more.

The guest client `scripts/vm-verify-app-menus-client.py` knows only the
endpoint descriptor, a protected credential file and
`docs/design/menus-operations.graphql`. It sends each operation with the text
of that file, unchanged.

`scripts/vm-app-menus-accept-guest.sh` runs each Koine read and press in one
guest command. It starts the witness, waits until the witness watches, and
records the start and the end of the call. Then it waits a settle time and
stops the witness. The settle time is 1 s after a read and 3 s after a press.
The run fails when the witness did not watch from before the call until after
it. The guest script takes a guard directory, so a press never runs twice when
the agent repeats a command.

The run makes three grants. The reading grant holds `koine:manage` and
`menus:read`. The controlling grant holds `menus:control` alone, and it makes
every press of an app item. The approved grant request holds `menus:read`,
`menus:control` and `desktop:control`, and it makes the one press of About
This Mac.

The run never presses Sleep, Lock Screen, Log Out, Restart or Shut Down.

## Run of 29 November 2026

The run used macOS 27.0.1 (26A434) in the guest, on a clone of the image
`koine-launchers-prepared`. The apps were Safari 27.0.1, Finder, TextEdit
1.21, Zed 1.30.2, Zotero 10.0.6 and Obsidian 1.14.5. The bundle was the
signed `Koine.app` with CDHash `7bbba2732fdb2af66e708f1681eab46582cf8af7`,
Developer ID Application, Team ID TA43A4RUP3. It had the same CDHash after
the run.

The folder [run-20261129T185924](app-menus-acceptance-vm/run-20261129T185924)
holds the captures of the run. Its `answers.tar.gz` holds each answer of
Koine, each tree of the probe and each report of the witness.

### Disclosures

| Step | Result |
| --- | --- |
| Served disclosures | Koine served the two disclosures of each of desktop, input, menus and workspace. |
| Descriptions | The descriptions of `menusAppMenuBar`, `menusAppleMenu`, `menusPressItem` and `menusPressAppleMenuItem` stated their reach, such as "So a press can run a destructive item, such as Quit or Empty Trash". |
| Create-grant view | The `menus:read`, `menus:control` and `desktop:control` texts were the served texts, with each required phrase ([capture](app-menus-acceptance-vm/run-20261129T185924/create-grant.png)). |
| Request view | A request for `menus:read`, `menus:control` and `desktop:control` showed the three served texts ([capture](app-menus-acceptance-vm/run-20261129T185924/request-view.png)). |
| Grant list | Each grant showed the text of each menus capability that it holds. The approved grant also showed the `desktop:control` text ([capture](app-menus-acceptance-vm/run-20261129T185924/grant-list.png)). |
| Restart | The grants were unchanged, and the grant list showed the same texts ([capture](app-menus-acceptance-vm/run-20261129T185924/after-restart.png)). |

### Reads

Target capture named each app that the window witness named, with the same
pid in the reference. The captured Safari process, given as its pid and start
instant, resolved to the same target. Each read below ran with TextEdit in
front, except the read of TextEdit, with Finder in front.

| Read | Call | Menus | Items | Unknown submenus | Reader |
| --- | --- | --- | --- | --- | --- |
| Safari | 4,219 ms | 8 | 306 | History > Recently Closed | Agreed |
| Finder | 375 ms | 7 | 204 | None | Agreed |
| Zed | 1,746 ms | 9 | 187 | None | Agreed |
| Zotero | 477 ms | 7 | 264 | None | Agreed |
| Obsidian | 256 ms | 8 | 170 | None | Agreed |
| TextEdit | 462 ms | 7 | 228 | File > Import From Device | Agreed |
| Apple menu, through Safari | 329 ms | None | 50 | None | Agreed |

"Call" is the time of the client call in the guest, from the start of the
client to its answer. It includes the start of Python and the HTTP request, so
it is longer than the walk of Koine.
"Menus" counts the menus of the app without the Apple menu. No read of an app
menu bar listed a menu titled "Apple" or an item titled About This Mac. The
first item of the Apple menu was About This Mac.

The two unknown submenus are the two that the probe found. TextEdit gives its
submenu the title `<<Import From Device - unlocalized>>`.

The witness controls passed. A click on TextEdit's File menu gave a new menu
window and AXMenuOpened ([capture](app-menus-acceptance-vm/run-20261129T185924/control-menu.png)).
Safari coming to the front gave a change of the front app.

### Presses

| Press | Front app | Outcome | Witness |
| --- | --- | --- | --- |
| Safari, File > New Tab | TextEdit | `PRESSED` | Safari's tab elements went from 0 to 2. TextEdit stayed in front. |
| TextEdit, File > New | Safari | `PRESSED` | TextEdit's standard windows went from 1 to 2. Safari stayed in front. |
| Finder, View > Show Path Bar | Finder | `PRESSED` | ShowPathbar went from absent to 1. |
| Safari, File > New Window | TextEdit | `PRESSED` | A second Safari window, titled "Start Page". |
| Safari, the Window entry that was not ticked | Safari | `PRESSED` | The focus moved from window 148 to window 89. |
| Safari, the ticked Window entry | Safari | `PRESSED` | The focus moved back to window 148. |
| TextEdit, File > Open Recent > gamma.txt, from a fresh read | TextEdit | `PRESSED` | The window of gamma.txt opened. |
| About This Mac, with `menus:control` and `desktop:control` | TextEdit | `PRESSED` | One new window at layer 0, of `/System/Applications/Utilities/System Information.app`. System Information came to the front, and OCR found "macOS" twice. |

Each press returned in less than 180 ms of client time. The presses of the
app items used the controlling grant, which holds `menus:control` alone.

Before each press, Koine follows `AXParent` from the menu of the item up to
its menu bar item, to test the live place of the item. The probe recorded
`AXParent` on items and menu bar items, but not on a menu. Each `PRESSED`
outcome passed that test, in a menu, a submenu and the Apple menu. So these
apps give `AXParent` on a menu.

The Window menu listed the two Safari windows as two entries titled "Start
Page", and the second was ticked. The press on the first entry focused the
other window, and the press on the second entry focused its own window again.
So each entry acted on its own window of the same title.

System Information came to the front after About This Mac, as in the probe.
That activation is the reaction of the system.

### Refusals

| Press | Front app | Outcome | Witness |
| --- | --- | --- | --- |
| Finder, View > Hide Path Bar, disabled | TextEdit | `DISABLED` | ShowPathbar stayed absent, and TextEdit stayed in front. |
| The same reference, with Finder in front | Finder | `CHANGED` | The client read again. The fresh read titled the item "Show Path Bar", and its press acted, as the table of presses shows. |
| TextEdit, File > Open Recent | TextEdit | `HAS_SUBMENU` | The witness saw no menu window and no AXMenuOpened. |
| TextEdit, Open Recent > beta.txt, after gamma.txt took its place | TextEdit | `CHANGED` | The window of gamma.txt stayed closed. |
| About This Mac, with `menus:control` alone, through the press of the Apple menu | TextEdit | HTTP 403, `permission`, `capability` | `requiredCapabilities` was `["menus:control", "desktop:control"]`. No new window appeared. |
| About This Mac, through the press of app items | TextEdit | `APPLE_MENU_ITEM` | No new window appeared. |

Finder titled its path bar item by the front state. With ShowPathbar absent,
Finder listed "Hide Path Bar" in the background and "Show Path Bar" in front.
So the reference from the background read gave `CHANGED` in front, as the
check of the title requires. That is the case that the contract describes for
a client that focuses an app before it presses a disabled item.

The refusal of the item with a submenu is the native witness of
`HAS_SUBMENU`. No G test can hold such an item.

Before the refusal of the replaced entry, TextEdit had opened `alpha.txt`
and `beta.txt`. The read listed `beta.txt` first in Open Recent. Then TextEdit
opened `gamma.txt`, and Command-W closed its window. The press of the old
reference gave `CHANGED`, and the window list stayed `beta.txt`, `alpha.txt`,
`front.txt` and "Untitled". The fresh press of `gamma.txt` that followed is
the control. It opened that window, so the witness would have seen a wrong
press.

### Dialogs

OCR found "Help" in the menu bar, and no consent dialog showed, at three
checks: before the reads, after the reads and after the presses. The captures
are in the run folder.

## Conformance of the signed application

`task conformance:vm` holds the same signed bundle to the profile
`core-desktop-input-menus-workspace-extension-host`, in a clean VM of its own.
Its run on 29 November 2026 passed, in
[conformance-20261129T200049.log](app-menus-acceptance-vm/conformance-20261129T200049.log).
The bundle served the design `desktop-input-menus-workspace-schema-extension-host.graphql`
exactly, with digest `73381709413c`. Its four candidates matched the pin.

Every control turned red. Five controls hold menus on its own. Four remove a
root: the front target, the read of the app menu bar and each press. The fifth
removes one press outcome.

Two controls were stale, because both assumed that
no host serves menus. The field-order control now lets the menus fields stay
between input's and workspace's. The profile control now names `iterm` as the
provider that no host serves.

## Earlier runs

The repository keeps the transcripts of four earlier runs of this task. Each
stopped at a fault of the script. In none of them did a read disagree with
the reader. No read or press opened a menu or changed the front app, and
every press acted.

- [app-menus-acceptance-20261129T163312.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T163312.log)
  passed the disclosures, the six app reads and the two presses in the
  background. The comparison of the Apple menu read a shortcut, which the
  `AppleMenu` operation does not ask for. The run then stopped, because
  Finder listed "Hide Path Bar" where the script looked for "Show Path Bar".
- [app-menus-acceptance-20261129T171204.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T171204.log)
  passed every step up to the press of the path bar item in front. That press
  gave `CHANGED`, as the contract requires, and the script then looked for the
  old title in the fresh read.
- [app-menus-acceptance-20261129T174639.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T174639.log)
  stopped at the first read. Koine failed the read of Safari in the background
  after 2,120 ms with "The app did not answer in time. Read again." One element
  did not answer within its timeout of 2 s. The contract lists this limit, and
  run 2 of the probe saw the same slowness in Safari. The script now reads
  again after 10 s, as a client does, and it reports each such failure. The
  accepted run had none.
- [app-menus-acceptance-20261129T175757.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T175757.log)
  passed every step up to About This Mac. Koine refused the press under
  `menus:control` alone with HTTP 403, as the
  [machine contract](../specs/machine.md) states for a capability refusal. The
  client did not keep the body of an HTTP error. It now keeps it, and the
  check requires the status 403.

## Release checks on the notarised bundle

Koine 0.8.0 shipped as the notarised bundle with CDHash
`9194a47a08c8b33b58f983db10aebcacc5e486d5`. Apple accepted submission
`25bed2f6-9006-497c-89c7-c073d956dd9d`, and the ticket is stapled. The zip of
the GitHub release has the SHA-256
`4efbce2d33343fc3ced1eb5ce34fa8c85668ad07c81c5c0cedb841a200638bf3`. The six
release checks ran on that bundle on 2026-11-29. The app menus check ran in a
clone of the launcher image, with macOS 27.0.1 (26A434). The other five ran in
clones of macOS 27.2.1 (26B131).

| Check | Result |
|---|---|
| `task app:vm-verify-app-menus` | Every step of the accepted run passed again ([app-menus-acceptance-20261129T203007.log](app-menus-acceptance-vm/app-menus-acceptance-20261129T203007.log)). The six app reads and the Apple menu read agreed with the reader, and all 23 witnessed calls were passive. Eight presses acted, and each refusal pressed nothing. |
| `task app:vm-verify-release` | Passed (`release-20261129T203026.log`). |
| `task app:vm-verify-grant-workflows` | Passed (`grant-workflows-20261129T203640.log`). |
| `task app:vm-verify-notarized` | Passed (`notarized-20261129T204225.log`). The bundled desktop 1.0.2, input 1.0.0, menus 1.0.0 and workspace 1.0.2 were `ACTIVE` under quarantine. |
| `task app:vm-verify-disclosure` | Passed (`disclosure-20261129T204534.log`). Koine served eight disclosures, the two menus disclosures among them. |
| `task app:vm-verify-menu-bar` | Passed (`menu-bar-20261129T204910.log`). This check is about the menu bar item of Koine itself. |

In the app menus check, the first read of Safari in the background failed
after 4,115 ms with "The app did not answer in time. Read again." The walk
reached its deadline of 4 s. The read again succeeded after 1,075 ms, and the
run recorded the failure, as the script allows. Finder again listed a
disabled "Hide Path Bar" in the background and "Show Path Bar" in front.

Every check passed on the first attempt. After each run, the bundle had the
same CDHash. The transcripts other than the app menus transcript stay in
`.build/vm-verify` on the host that ran them.

## What this does not claim

- **Another macOS release.** The guest ran macOS 27.0.1. The recognition of
  the Apple menu rests on its place and its identifiers in that release.
- **Chromium and Qt apps.** Dia and Telegram need accounts that the VM does
  not have.
- **Every item.** The run pressed eight items in three apps and the Apple
  menu. It pressed no Option-key alternate and no destructive item.
- **A full effect.** Each witness reads one sign of the press, such as a tab
  count or a window. A receipt says only that Koine pressed the item.
- **A slow app.** A read that does not finish in time fails, and the client
  reads again. The run met one such read of Safari before the accepted run,
  and the release check met another. The contract limits each call to 2 s and
  the walk to 4 s. Issue
  [#39](https://github.com/Linkuistics/Koine/issues/39) holds this limit.
- **A title that follows the front state.** Finder titles its path bar item by
  the front state, so a reference from a background read gives `CHANGED` in
  front. Issue [#40](https://github.com/Linkuistics/Koine/issues/40) holds this
  case.
- **The race.** The run did not change a menu in the instant between the
  check and the press.
- **A menu that looks the same.** The run did not make an app move its items
  so that every title and shortcut stayed the same.
- **A press on a system action.** The run never pressed Sleep, Lock Screen,
  Log Out, Restart or Shut Down.
