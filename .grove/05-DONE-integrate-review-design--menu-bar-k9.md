# menu-bar-k9

**Integrates:** menu-bar-k8

## Goal

Triage the findings of `menu-bar-k8` against the menus design and its agreed
acceptance. Apply the valid design repairs before `menus-read-k4` starts.

## Context

- Read the findings from the commit that retires `menu-bar-k8`.
- The reviewed producer is `menu-bar-k3`. Its spec, design schema and example
  operations remain the artifact under review.
- The root brief and the recorded human decisions govern scope. The review
  contains both findings and reasons that other named doubts hold.

## Done when

- Each finding has a source-based classification and a recorded disposition.
- Valid repairs meet the existing acceptance or support a precise, necessary
  handoff within the integration procedure.
- Accepted trade-offs are visible. Optional work does not widen this grove.
- The affected design artifacts and their citations agree after any repair.
- `menus-read-k4` has a coherent contract to implement, or required human input
  remains explicit with this leaf live.

## Notes

This leaf immediately follows its review and shares the root brief. Its position
keeps implementation from changing the reviewed artifact before triage.
The review performed inspection only. It makes no claim that runtime acceptance passes.

## Decisions (running log)

**Source and method.** The findings come from commit `59483948`, which retires
`menu-bar-k8`. The graph index did not connect in this session, so the triage
reads the sources directly. Each entry below names the lines that it checked.

**F1: a real issue, repaired.** The check digits are an unkeyed SHA-256 digest
of the title and the shortcut (`docs/specs/app-menus.md`, "Item references").
So a client that holds a token can compute the check digits of a replacement
that no read listed, and every press check passes. The probe answers
`serve-recent-hold.json` and `serve-recent-check-1.json` show that premise:
the held element at index 0 changed from `beta.txt` to `gamma.txt`.

The root brief says that Koine presses one listed item. The `menus:control`
disclosure says that Koine presses only an item that a client read. A built
reference breaks both statements. It does not widen a grant, because
`menus:control` discloses every exposed item, and the saved origin keeps the
Apple menu apart. The repair keys the check digits with a secret of the
provider run, so a built or edited reference gets `CHANGED`.

**F3: a real issue, repaired.** The app read drops position 0 and admits every
later menu. Only the Apple read tests the identifier of About This Mac. The
app press trusts the class that the read saved, and it checks only that the
menu still lists the element. So an Apple menu at position 1 would put Sleep
and Shut Down under `menus:control` alone.

No probe app had such a menu bar. In all 19 retained trees, About This Mac is
at position 0 and depth 0. No app menu holds an identifier of the Apple menu. A control run included position 0, and it reported every Apple item. So
the clean result is evidence. But the contract called the rule fail-safe
without a condition, and the rule guards the extra desktop grant.

The repair uses two signals, the place and the content. The app read reports a
new status, `MISPLACED_APPLE_MENU`, when a later menu holds the identifier of
About This Mac. Each press follows the live parents of the item to the menu
bar, and it tests both signals again. `menus:control` alone then reaches the
Apple menu only if macOS moves it and also changes its identifiers.

**F4: a real issue, repaired.** A call that starts 3.9 s into the walk has a
timeout of 2 s, so it can end at 5.9 s. That is past the 4 s stop and the
engine's 5 s answer. The engine cancels cooperatively and does not stop native
code (`Sources/KoineCore/RequestPolicy.swift:25`, `Engine.swift:285`). The
machine contract requires bounded OS calls and cooperative cancellation of
provider-native work.

The repair sets one deadline, 4 s after the provider starts. Before each call,
the provider sets the timeout to 2 s or to the time left, whichever is less.
No call starts after the deadline or after cancellation, and no timeout is 0.
The SDK header says that 0 gives the element the global timeout. A press uses
the same deadline, and it never starts `AXPress` after it.

**The immediate Log Out alternate: found in this triage, repaired.** The trees
hold "Log Out Admin" with the identifier `_logOutNowRequested:`. It is the
Option-key alternate of "Log Out Admin…", and it acts without the dialog, as
the Restart and Shut Down alternates do. The contract, the schema and both
control disclosures name only Restart and Shut Down. The review found no
disclosure finding, so it did not see this item. The repair names Log Out too.

**F2: a real conflict, open for Antony.** The requirement forbids a press on a
different item that matches the old title or ordinal
(`docs/requirements/modaliser-workflows.md:364`). It says that duplicate
titles do not establish identity. The authority decision says that menus
refuses when it cannot identify the selected target. The contract instead
presses a replacement with the same title and shortcut, and the public
Accessibility decision accepts that limit.

Antony agreed to the check "same element, enabled, same title and shortcut"
in `plan-k1`. The probe then showed that a held element names a place, not an
item. No log records his acceptance of the gap that this fact opens. So the
change to an agreed guarantee is his decision. The finding does not block the
VM case, because `beta.txt` and `gamma.txt` differ in title.

The session asks him to choose between two options. Option A extends the check
to every title and shortcut of the menu that lists the item. Any insertion,
removal or change in that menu then refuses with `CHANGED`. Option B keeps the
item check. Both options state the remaining native limit in the requirement.
The session recommends option A.

**F2: settled, option A (Antony, 29 November 2026).** Antony answered with one
letter:

<!-- tc: off because this is the human's answer, quoted verbatim -->

> A

<!-- tc: on -->

The session asked him to restate the rule in his own words. His reply gave no
restatement. The rule that he chose has these parts:

- The check digits cover every title and shortcut of the menu that lists the
  item, in order, as well as the item.
- Any insertion, removal or change of a title or shortcut in that menu refuses
  the press with `CHANGED`. The client reads again.
- The requirement names the remaining native limit. A menu whose titles and
  shortcuts all stay the same, in order, passes the check, even when two items
  of one title trade places.

**Option A applied, and the handoff.** The contract, the schema descriptions,
the `menus:control` disclosure and the views state the check of the whole
menu. The requirement scenario names the native limit, and the two decision
records agree with it. `menus-read-k4` and `menus-press-k5` now name the new
obligations that each one owns. The design check rejects fifteen changed
copies of the schema, and the views render again. No finding was deferred, so
no issue is due from this triage.
