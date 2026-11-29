# Koine.gh-issue-11 — brief

## Goal

This grove ships the app menu bar, the next item of the roadmap in GitHub issue
11, as Koine 0.8.0 through the Homebrew cask. It ships the first menus
provider of Koine. A client with menus read reads the menu bar of an app. It
also reads the Apple menu, which Koine models apart from the menus of the app.
A client with menus control presses one item that it read. A press on an Apple
menu item also needs desktop control.

Antony settled this scope in `plan-k1`. Its running log holds each decision in
his words, and this brief holds the result.

## Done when

- **Target.** Under menus read, a client names the front app or a process
  incarnation that it captured, as input does. Koine refuses its own process
  before it issues a target, and again before a press.
- **App menus.** Under menus read, Koine lists the menus and items of the app
  in their order, without the Apple menu. Each item gives its title and whether
  it is a separator. It also gives whether it is enabled and whether it is
  ticked, its keyboard shortcut and whether a submenu follows.
- **Unknown submenus.** Koine reports a submenu that Accessibility lists with
  no items as not yet known, never as empty.
- **Apple menu.** Under menus read, Koine lists the Apple menu in a read of its
  own. The Apple menu is never the first menu of an app in the model.
- **Passive reads.** A read never opens a menu, activates the app or sends a
  key.
- **Press.** Under menus control, Koine presses one listed app item without a
  submenu, through Accessibility. Koine presses only while it still holds the
  same Accessibility element, and only while the item is enabled with the same
  title and shortcut. Otherwise it refuses and presses nothing. It never
  chooses another item by title, position or path.
- **Apple menu press.** A press on an Apple menu item is an operation of its
  own, and it needs menus control and desktop control. The press on app items
  needs menus control alone.
- **Background.** Koine presses an item whether or not the app is in front. It
  adds no activation or focus call.
- **Receipts.** A receipt says only that Koine pressed the item.
- **Consent.** Koine needs only the Accessibility consent that it holds. No
  new permission dialog appears.
- **Disclosure.** Before the release, the Settings window and the field
  descriptions disclose the reach of menus read and menus control. Menus
  control reaches any exposed item of an app, destructive items and the
  reactions of apps included. Menus read reaches the Recent Items submenu of
  the Apple menu, which can name recent apps and documents.
- **Disclosure of the Apple menu.** The disclosures of menus control and
  desktop control state that the two grants together press the items of the
  Apple menu. Those items include Sleep, Lock Screen, Log Out, Restart and
  Shut Down. Acceptance covers a new grant request, an existing grant after a
  restart and the field descriptions.
- The agreed test seams (Pointers) pass.
- **Docs** describe the current state. They cover the design schema, the menus
  contract, the authority and trace rows, the requirements rows and the
  glossary. They also cover the decision record on provider authority, the
  README and the client guide.
- **Koine 0.8.0 is released.** It is notarised, its release checks pass on the
  notarised build, and it is tagged. The GitHub release is published, the cask
  is bumped, and the Homebrew check passes. The menu bar checkbox in issue 11
  is ticked.
- **Issues are filed.** Each case that acceptance defers is an issue, and so is
  each review finding that does not break the happy path.

## Decomposition

The leaves are flat siblings under the root, because they share this brief's
one scope. Their positions encode their dependencies.

1. `menu-probe` (impl): the VM probe of menu reads and presses through
   Accessibility. It uses a small signed instrument and a Taskfile task. It
   reads the menu bars of six apps without opening a menu. It counts the
   submenus that stay unknown until they open. It presses items of an app in
   the background. It records what happens to a replaced Open Recent element.
   It goes first, because its result can change the core of the design.
2. `menu-bar` (design): the design of the menus provider from the probe's
   evidence. It writes the schema, the contract text, the authority and trace
   rows and the disclosure texts. It also writes the glossary terms and the
   version numbers. It adds the grants of the Apple menu to the decision
   record on provider authority. It decides whether its design needs an
   adversarial review. It needs 1.
3. `menu-bar` (review-design): the adversarial review of the design, which
   `menu-bar-k3` cut. Its findings go to an integration step only if they
   warrant one. It needs 2.
4. `menus-read` (impl): the first menus provider bundle, with target capture,
   the two reads and the disclosures. It adds their L and G tests. It needs 3.
5. `menus-press` (impl): the two press operations, and their L and G tests. It
   needs 4, because both leaves change the menus schema.
6. `menu-bar-acceptance` (impl): the N check and the VM run. It needs 4, 5 and
   any review.
7. `release-0-8-0` (impl): it sets the version, notarises the build and runs
   the release checks on the notarised build. Then it publishes the release
   and files the issues. Antony approves each public step. It needs 6.

## Pointers

- Glossary: **Process incarnation**, **Public Accessibility boundary**,
  **Capability**, **Grant**, **Additional capability requirement**,
  **Shipped provider slot**, **Protected target**, **Front app**,
  **Settings window** and **Apple menu** (`CONTEXT.md`).
- Requirements: `docs/requirements/modaliser-workflows.md`. The section
  "Application-menu requirements" applies, and so do the menu cases of "Test
  seams and acceptance". The section "Requirement: separately grant input,
  menu invocation and window focus" applies too.
- Specs: `docs/specs/workflow-providers.md` designs the menus provider. It
  owns the "Authority allocation", the "Operation-to-capability trace" and the
  "Test seams". Its authority rows for this grove are the menu hierarchy row
  and the menu invocation row. Its trace rows are "Application menu bar" and
  "Grant disclosure".
- `docs/specs/app-menus.md` is the menus contract that `menu-bar-k3` wrote.
  `docs/design/menus-schema.graphql` and `docs/design/menus-operations.graphql`
  are its design, and `task design:app-menus-check` checks them.
- `docs/specs/app-input.md` is the nearest precedent. It shows target capture,
  the protected target, the versions and the test seams of a new provider.
- `docs/specs/machine.md` is the machine contract. Its section "Reserved
  identities" says that a reserved-only catalogue entry cannot load from
  either root. So the released 0.7.0 host refuses a menus bundle before load.
- Decision records that bind: `provider-authority-follows-effects`,
  `desktop-automation-uses-public-accessibility`,
  `desktop-window-identity-is-a-held-element`,
  `desktop-capture-preserves-the-process-incarnation`,
  `first-party-provider-selection` and `bearer-grants-and-live-revocation`.
  The first fixes the provider boundary, and it requires the disclosure before
  menus ship. The third is the precedent for identity by a held Accessibility
  element, compared by `CFEqual`.
- The macOS SDK headers of HIServices name the Accessibility tree of a menu
  bar: `AXMenuBar`, `AXMenuBarItem`, `AXMenu` and `AXMenuItem`. The item
  attributes include `AXMenuItemCmdChar`, `AXMenuItemCmdVirtualKey`,
  `AXMenuItemCmdGlyph`, `AXMenuItemCmdModifiers`, `AXMenuItemMarkChar` and
  `AXMenuItemPrimaryUIElement`. The press is the action `AXPress`.
- Koine precedents: the commit of `input-keystrokes-k4` first bundled input.
  It shows each file that a new provider bundle touches. `Fixtures/KeystrokeProbe`
  and `Fixtures/KeyWitness` with `task fixture:keystroke-route-vm` are a
  signed probe and its witness in a VM. `task design:app-input-check` and
  `task app:vm-verify-app-input` are the patterns for the new tasks.
- Modaliser has no menu facility. Its iTerm library clicks Window > Tab > Edit
  Tab Title through System Events in `rename-tab!`. The iTerm item can later
  use a menus press for that row.
- **Test seams, agreed with Antony:**
  - *L*: a new target `MenusProviderLogicTests` feeds plain values to the pure
    menus logic, and nothing reaches Accessibility. It covers the fields of an
    item: title, separator, enabled, ticked, and the shortcut key with its
    modifiers. It covers the split of the Apple menu from the menus of the app,
    and an empty submenu reported as not yet known. It also covers the decision
    to press or refuse after a fresh read. It covers the refusals of an item
    with a submenu and of the Koine process.
  - *G*: `KoineServerTests` load the real menus bundle and query it over
    loopback. A menus read grant cannot press. Input and desktop grants cannot
    read or press menus. Menus control alone cannot press an Apple menu item,
    and desktop control alone cannot either. A denied or revoked grant refuses.
    The tests also cover the descriptions and the served disclosures.
  - *G safety*: a G test calls a press operation only where Koine refuses
    before it presses. A stale item, the Koine process, an item with a submenu
    and a missing grant are such cases. No G test presses an item of a real
    app, and no G test presses an Apple menu item.
  - *N*: the compatibility tasks run the signed menus bundle against the new
    host and the released 0.7.0 host. The new host loads it, and the 0.7.0
    host refuses it before load.
  - *V*: one TestAnyware VM run through a new Taskfile task, with independent
    witnesses. The Settings window states the menus disclosures for a new
    grant request, and for an existing grant after a restart. Koine reads the
    menu bars of Safari, Finder and TextEdit, and of Zed, Zotero and Obsidian.
    An independent Accessibility reader agrees with each read. No read opens a
    menu or changes the front app. The Apple menu appears only in its own read.
  - *V presses*: Koine presses chosen items in Safari, Finder and TextEdit,
    and a witness sees each effect. One press goes to an app in the
    background, with TextEdit in front. The action of each pressed item does
    not change focus, so a focus change would expose a hidden activation.
  - *V refusals*: Koine refuses a replaced Open Recent entry in TextEdit, and
    the replacement does not open. It refuses a disabled item. With two Safari
    windows of the same title, a press on the second entry of the Window menu
    acts on the second window. With both grants, a press on About This Mac
    opens its window. With menus control alone, the same press refuses. No
    permission dialog appears.
  - *No host check*: every test app runs in a VM without an account. If the
    probe finds a case that only Antony's Mac can show, the probe session asks
    him to schedule a check.

## Notes

- **The human's delivery rule**, from issue 11:

<!-- tc: off because this is the human's rule, quoted verbatim -->

  > Each item becomes its own small grove that ends in a shipped release:
  > happy path first, one VM acceptance of that path, then GitHub issues for
  > edge cases, coverage and hardening.

<!-- tc: on -->

- **Modaliser is the guide where it has a mechanism.** Antony ruled this in the
  window layout grove:

<!-- tc: off because these are the human's words, quoted verbatim -->

  > We will use the modaliser mechanisms where possible - even if this
  > involves private API.

<!-- tc: on -->

  For menus, Modaliser has no mechanism. So Koine uses public Accessibility,
  as the roadmap item says, and no private call.
- **The Apple menu is separate.** Antony's words in `plan-k1`:

<!-- tc: off because these are the human's words, quoted verbatim -->

  > We should not model the apple menu as simply being the first item of the
  > app's menu bar - it should be separate.

<!-- tc: on -->

- **Background reach is Antony's rule.** He ruled this in the design of app
  input:

<!-- tc: off because these are the human's words, quoted verbatim -->

  > I want everything available, covered by capabilities.

<!-- tc: on -->

  So Koine presses items of an app in the background, and every app except
  Koine is a target under the capabilities.
- **Term risk.** "Menu bar" also names the menu bar item of Koine itself. The
  task `app:vm-verify-menu-bar` and issues #16 to #21 concern that item. Name
  the new surface and its tasks apart from it, for example "app menu bar" and
  `app:vm-verify-app-menus`.
- **Opening waits.** Opening a menu or submenu waits for the context menus
  item, which reuses the lifecycle of held interactions. If a top-level menu
  of a test app stays unknown until it opens, the probe session asks Antony
  whether opening comes into 0.8.0.
- **A new permission dialog is a stop.** Koine needs its Accessibility consent
  only, and it holds that consent. A dialog that names Koine is a new consent
  posture, which is Antony's decision.
- **GUI work runs only in TestAnyware VMs.** That covers reading and pressing
  the menus of real apps and starting `Koine.app`. Builds, `swift test` and
  `codesign` on the host are fine.
- **No session presses a system action.** No probe or VM run presses Sleep,
  Lock Screen, Log Out, Restart or Shut Down. About This Mac is the press that
  proves the Apple menu operation.
- **A later capability model** is Antony's idea in issue #38. This grove keeps
  the current capability model.
- **Version numbers.** The application is 0.7.0. Desktop and workspace are
  1.0.2, with schema 1.0.2, and input is 1.0.0. The catalogue reserves menus
  with no bundle, so this grove enables that slot. The design leaf chooses the
  new numbers. It also decides whether menus requires a disclosure feature of
  the host.
- **Docs edits convert first.** An existing document follows the
  technical-communication rules before an edit. Convert the touched sections
  as their own commit, and put the other sections in `pending` regions.
- **Use the Taskfile.** Each new check gets a task beside the existing ones.
- **Out of scope:** opening menus and submenus, context menus, status-item
  menus and Dock menus. Filtering and search of menu items stay with the
  client. Menu icons, held interactions and a new capability model are out of
  scope too.
