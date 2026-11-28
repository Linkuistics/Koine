# plan-k1

## Goal

Agree with Antony the happy-path scope of the menu bar and its test seams. The
menu bar is the next item of the roadmap in GitHub issue 11. Then write the
root brief and cut the leaves after this one.

## Context

- The roadmap is GitHub issue 11. Four items shipped. App and file search
  shipped in Koine 0.4.0, and window layout in Koine 0.5.0. Pointer and media
  shipped in Koine 0.6.0, and app input in Koine 0.7.0. The next open checkbox
  is "Menu bar: discovery and validated invocation through Accessibility".
- Two later items of the roadmap own the rest of the menu requirements. Held
  interactions owns the lifecycle that cleans up an interaction. Context menus
  owns target selection, explicit opening and the opened-menu interaction, and
  it reuses that lifecycle. The trace row of the menu bar gives opened
  submenus to context menus.
- Modaliser 4.4.2 has no menu facility to port. Its Accessibility library finds
  elements by role and clicks them with the pointer. It reads no menu bar.
- Each app row in Antony's configuration sends the keyboard shortcut of a menu
  item with `send-keystroke`. The one direct use of a menu is in the iTerm
  library. Its `rename-tab!` clicks Window > Tab > Edit Tab Title through System
  Events. That row belongs to the iTerm item.
- No sibling project in `~/Development/KeyboardDrivenUI` reads a menu bar
  through Accessibility.
- The requirements are in `docs/requirements/modaliser-workflows.md`. The
  section "Application-menu requirements" applies, and so do the menu cases of
  "Test seams and acceptance". The section "Requirement: separately grant
  input, menu invocation and window focus" applies too.
- `docs/specs/workflow-providers.md` designs the `menus` provider. Inspection
  needs `menus:read`, and invocation needs `menus:control`. Inspection cannot
  open a menu, and it cannot report unfilled contents as an empty complete
  list. Invocation uses native menu operations, with no keystroke and no focus
  call. Menus refuses the Koine process.
- The same spec requires a disclosure before the surface ships. The grant
  views and the field descriptions disclose access to any exposed menu action.
  That access includes destructive actions and the reactions of apps.
- `docs/adr/provider-authority-follows-effects.md` fixes the provider boundary.
  Menus validates each selection itself, and it never retargets by title.
- `docs/adr/desktop-window-identity-is-a-held-element.md` is the precedent for
  identity by a held Accessibility element. The provider compares elements by
  `CFEqual`, and it never matches a title.
- The sealed catalogue `App/ProviderCatalogue.json` reserves `menus` and names
  no bundle for it. So this grove ships the first menus provider bundle. The
  application is 0.7.0.
- The macOS SDK headers name the Accessibility tree of a menu bar. A menu bar
  holds menu bar items, each menu bar item holds a menu, and a menu holds menu
  items. A menu item carries a mark, a shortcut key, its modifiers and a glyph.
  An Option-key alternate links to its primary item.

## Done when

- Antony agreed to the happy-path scope of the menu bar and to its test seams.
- The running log below records each decision that settled.
- The root brief holds the settled scope, and the leaves after this one exist.

## Notes

## Decisions (running log)

**Roadmap item and scope.** This grove delivers the menu bar, the next open
checkbox of the roadmap in issue 11, as Koine 0.8.0. It ships the first menus
provider. On 2026-11-28, Antony accepted the proposed scope with one change:

<!-- tc: off because these are the human's words, quoted verbatim -->

> accept. We should not model the apple menu as simply being the first item of
> the app's menu bar - it should be separate.

<!-- tc: on -->

The accepted scope has these parts:

- Modaliser has no menu mechanism to port. So Koine uses public Accessibility,
  as the roadmap item says, and no private call.
- Under menus read, a client names the front app or a process that it
  captured, as input does. Koine refuses its own process.
- Koine lists the menus and items of the app in their order. Each item gives
  its title and whether it is a separator. It also gives whether the item is
  enabled and whether it is ticked, its keyboard shortcut and whether a submenu
  follows.
- A read never opens a menu, activates the app or sends a key.
- Under menus control, Koine presses one listed item without a submenu. First
  Koine validates the item. Koine must still hold the same Accessibility
  element, and the item must be enabled, with the same title and shortcut.
  Otherwise Koine refuses, and the client reads again. Koine never chooses
  another item by title, position or path.
- Koine presses an item whether or not the app is in front, and it never
  activates the app. What the app does next is the app's own reaction.
- A receipt says only that Koine pressed the item.
- Koine needs only the Accessibility consent that it already holds. A new
  permission dialog is a stop, because consent posture is Antony's decision.
- Before the release, the Settings window and the field descriptions state the
  reach of the menus grants. That reach includes the system actions of the
  Apple menu.
- Koine reports a submenu that the app fills only on opening as not yet known,
  never as empty. Opening waits for the context menus item, which reuses the
  lifecycle of held interactions.
- The probe counts the submenus of the test apps that stay unknown until they
  open. If a top-level menu stays unknown, the probe session asks Antony
  whether opening comes into 0.8.0.
- These are out of scope: opening a menu, context menus, status-item menus and
  Dock menus. Filtering and search of menu items stay with the client.

**The Apple menu is separate.** Antony's change above settles how Koine models
the Apple menu. Koine includes it, but not as the first menu of an app's menu
bar. Accessibility lists it there, but its items act on the whole Mac: Sleep,
Lock Screen, Log Out, Restart and Shut Down. Koine lists the menus of the app
without the Apple menu, and it gives the Apple menu a model of its own. The
glossary records the term **Apple menu**, Antony's name for this entity.

**Grants of the Apple menu.** On 2026-11-28, Antony accepted the recommended
grants with the words "I accept your recommendations". The rule has these
parts:

- A read of the Apple menu needs menus read, as any menu does.
- A press on an Apple menu item needs menus control and desktop control, as
  Space switching needs input control and desktop control. Both aim at an
  effect of the system, not at the reaction of an app.
- Koine fixes the grants of each operation before it runs. So the Apple menu
  gets its own press operation. The press operation for app items keeps menus
  control alone, and a menus grant alone presses app items only.
- The menus read disclosure states that the Recent Items submenu of the Apple
  menu can name recent apps and documents.
- The disclosures of menus control and desktop control state that the two
  grants together press the items of the Apple menu. Those items include
  Sleep, Lock Screen, Log Out, Restart and Shut Down.

The session rejected two options. With menus control alone, any menus grant
could put the Mac to sleep or shut it down. Ownership by desktop would give
every existing desktop grant those actions on upgrade. It would also need a new
desktop release with its own menu reader.

The session asked Antony to state this rule in his own words, because it
changes the authority model. His reply gave no restatement. It proposed a
later capability model instead, and the next entry records that proposal.

**A later capability model.** On 2026-11-28, Antony proposed that a capability
become a code fragment that Koine signs and evaluates for each GraphQL
operation and query. He placed it outside this grove:

<!-- tc: off because these are the human's words, quoted verbatim -->

> This is not work for now, but maybe a GH issue should capture it?

<!-- tc: on -->

The session drafted the issue, and Antony approved it with the answer "file".
[Issue #38](https://github.com/Linkuistics/Koine/issues/38) holds the idea, his
words and the open questions. This grove keeps the current capability model.

**Test seams and plan.** On 2026-11-28, Antony agreed to the test seams and to
the plan of six leaves with the answer "yes". The root brief records the agreed
seams under its pointers. The six leaves follow this one in the order of the
plan.

The seams reuse Koine's four existing seams: L, G, N and V. The menus provider
gets its own logic test target, as desktop, workspace and input have. A G test
calls a press operation only where Koine refuses before it presses. No G test
presses an item of a real app or an Apple menu item. The VM run never presses
Sleep, Lock Screen, Log Out, Restart or Shut Down. The plan holds no test on
Antony's Mac, because every test app runs in a VM without an account.
