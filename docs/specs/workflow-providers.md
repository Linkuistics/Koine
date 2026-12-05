# Workflow providers

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

This is the designed extension for the
[agreed workflows](../requirements/modaliser-workflows.md), pending implementation
and acceptance. It does not claim that Koine 0.1.0 serves the new providers or
operations. The [Machine contract](machine.md) owns the shared transport,
authorization, errors, binary interface and existing desktop surface. This spec
owns workflow-provider responsibilities and the cumulative authority trace.
The [provider authority decision](../adr/provider-authority-follows-effects.md)
records the alternatives and costs.

Start with the [provider composition view](../design/architecture/index.html#diagram-workflow-providers),
then [independent target capture](../design/architecture/index.html#diagram-workflow-targets)
and [complete effect authorization](../design/architecture/index.html#diagram-workflow-authority).
These are design views, not runtime acceptance evidence.

## Provider responsibilities

| Identifier / GraphQL prefix | Owned information and state | Public obligation |
| --- | --- | --- |
| `desktop` / `Desktop` | Process/window references and observation; window/display geometry; pointer position; system-media access | List and manipulate desktop resources under desktop authority. Retain existing reference withdrawal and public Accessibility limits. |
| `workspace` / `Workspace` | Special locations, named native application/settings catalogues; native open/launch/reveal adapters | Read native knowledge without launching or raw filesystem search; explicitly act under workspace and focus authority. No installation, shell execution or automatic setup in reads. |
| `input` / `Input` | Captured application targets; synthesized application input; owned modifier holds; bounded Space-switch requests | Address application input to the captured target without reclaiming focus. Space switching is a separate system operation requiring desktop control too. Own input-interaction state and its cleanup. |
| `menus` / `Menus` | Captured application/context targets; menu snapshots and selections; opened-menu interactions | Inspect without opening; open explicitly; validate selections without substituting titles, positions or paths. Own menu cleanup. |
| `iterm` / `Iterm` | iTerm instances, windows/tabs/panes, integration readiness and setup | Address the selected native resource, expose list/label state and provide explicit bounded setup. |
| `herdr` / `Herdr` | herdr instance and containing scopes, worktrees, agents and host association | Address the intended instance through its iTerm context; preserve containing scope, detach/stop and copy-mode/scrollback distinctions. |

All six use the same native loader and host-supplied framework. The five new
first-party providers ship as separately loadable bundles in Koine's sealed
provider root, with the existing hardened runtime and explicit approval plus
the catalogue's release signing-identifier check. No provider is
linked directly into the host. SDL types remain provider-owned; no provider
imports another provider's GraphQL types. A read/control pair appears in the
capability catalogue while its contribution is admitted, including a startup-failed
provider whose schema remains published. Installation does not
grant a client those capabilities.

The Machine contract's
[first-party selection policy](machine.md#first-party-provider-selection) reserves
all six identity/prefix pairs before discovery; the
[selection ADR](../adr/first-party-provider-selection.md) records the trade-offs.
Enabled shipped slots can select
an explicitly approved newer compatible per-user copy, retaining their canonical
position. A reserved-only identity cannot be enabled by installing a bundle.
Missing/rejected owners stay reserved. Tied highest release groups are visibly
refused before considering lower copies; late rejection never retries another
version. Candidate-specific staging keeps root/quarantine provenance intact, and
new first-party updates require `first-party-selection-v1` for old-host pre-load
refusal. Production catalogues exclude selection fixtures by signing identifier;
test catalogues admit their distinct fixture identifiers. The
[selection view](../design/architecture/index.html#diagram-provider-selection)
shows precedence; its linked failure view distinguishes rejection from startup
failure. Selection support is designed and pending acceptance, not a Koine 0.1.0
capability.

The Machine core owns composition, grant checks and error paths. Providers own
native observation, resource validity and the truth of their declared effects.
Private native helpers may share source mechanics, with provider-unique Swift
module and Objective-C runtime class names, or use one host-owned shared framework
image under its compatibility contract. Independently updated identities cannot
each embed a version of the same module. Helpers confer no authority and must
not create a second loader, service, permission owner or public test seam.
The held-interactions design settles the lifecycle, the inactivity bound and
the crash recovery of a hold in the [app input spec](app-input.md#holds).
Context menus reuse that lifecycle. A declared client presentation waits for
an issue. The baseline cleanup obligations already apply.

## Targets and authority

Apply one decision procedure to every provider. An effect is Koine-selected when
Koine requests it through a native primitive's documented semantics, a parameter,
or a preparation, fallback or cleanup call. Include it in the field's static
authority set even when the OS performs the effect or a particular invocation
does not exhibit it. Otherwise an application's own response is a reaction,
which Koine does not sandbox. An arbitrary menu item may open or focus a window;
a delivered application shortcut may do the same. Neither permits Koine to add
a focus/activation call. A native open/launch request includes activation, so
workspace declares desktop control. The same test applies to an iTerm or herdr
primitive; observation that an app activated does not alone classify the cause.
The [requirements](../requirements/modaliser-workflows.md#requirement-separately-grant-input-menu-invocation-and-window-focus)
record the accepted reaction limit.

Space switching is an intentionally system-directed effect, not a reaction of
a captured application. Its bounded input operation requires `input:control`
AND `desktop:control` and accepts only the configured Space destinations/chords,
not arbitrary session-level input. The native evidence must establish how the
configured shortcut is checked without changing settings, how an unavailable or
remapped binding is refused before posting, and what a check-to-delivery race can
deliver to the foreground app. If this cannot be bounded, return to design and
raise any new native limit with Antony before shipping; do not silently turn it
into generic untargeted delivery. Application-target capture below is a separate
contract and does not pretend to address a Space-switch event.
An input-only field must not route the same chords through system-shortcut
dispatch as an alternate path. If its native delivery mechanism cannot preserve
that separation, refuse that path or use the declared two-capability operation;
do not replace independently grantable application input with it.

An input or menu caller captures the process incarnation at interaction start.
The receiving provider accepts that external identity in its own input type,
using the existing exact PID/start-instant semantics, resolves it under its own
read authority, and returns its own opaque reference. It does not require
desktop read or control. Independent provider-local references are not equal
identities across providers and are not convertible URI strings.

<!-- tc: on -->

**Protected UI targets.** Input, menus and every preparation or fallback that
drives UI must refuse Koine's own process. They refuse it before they issue a
target, and again before an effect. A grant with `koine:manage` does not open
this route. Every other app is a target under the capabilities, system
consent and security UI included. Antony ruled this in the design of app
input, and each disclosure states that reach.

Input that goes to the session, and not to one process, also checks the front
app against this rule. These new operations report a refusal as an outcome
of their receipt, because a provider error carries no reason. They do no UI
work, and they show no OS consent prompt. The
[app input spec](app-input.md#protected-targets) states how input recognises
Koine. This rule denies the direct route to the approval, grant creation,
grant revocation and Quit controls of Koine.

The rule does not turn native application control into isolation from
malicious software of the same user. It does not prevent every retargeting
race of the platform. It does not limit the privileged actions of an
application itself. A mechanism that cannot enforce the direct refusal of
Koine's own process is not an acceptable input or menus implementation.

The rule does not cancel the admitted exception for the release of modifiers
that Koine holds after the front app changes. A refusal of a new UI action
must not leave a hold in place.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

A subsequent input mutation takes an input reference and requires
`input:control`; a menu mutation takes a menus reference and requires
`menus:control`. Mutation receipts use control-authorized output types so a
caller holding a previously obtained reference can act with control alone.
Obtaining fresh choices normally also needs that provider's read grant.
Read does not imply control, and control does not imply read. Initial lookup
of an absent captured process can return ordinary null; use of a stale issued
reference is an `unavailable` execution error.

Window-specific menu/context targets are obtained through menus' own discovery
or explicit target capture. A point or focused element is tied to the captured
process and validated; current foreground, a moved pointer or an equal title
cannot silently replace the selection. A client cannot import a desktop window
reference by stripping its authority, wrapping it in a string input or changing
its URI prefix. These rules show how an action on an application or its
window-bound UI can use menu authority without desktop control. They do not
promise an arbitrary desktop window reference can be transferred to menus.

The Machine contract's foreign-reference checks still apply when an API really
accepts another provider's reference. In particular, a control field taking a
desktop reference requires desktop control; ordinary input and menu operations
must not use that shape. No internal call from another plugin creates a grant.

Effects determine the complete static requirement set. A workspace launch/open/
reveal field requires `workspace:control` and `desktop:control` unconditionally,
even if a particular invocation happens not to activate anything. This avoids
runtime-dependent authority. Koine issues no separate activation or focus in an
input-only or menu-only operation. If focus preparation is wanted, the client invokes
an explicit desktop operation with its own grant requirement. A combined field
may be offered only with the declared conjunction; it cannot replace the
independently grantable paths.

For tool actions, selecting a tab, pane or herdr Space through the tool's native
protocol is tool control. If that primitive's documented semantics or Koine's
parameters/calls select activation or desktop-window focus, the field additionally
requires desktop control. Application-defined reactions use the same rule as
input and menus above. If the mechanism
delivers keystrokes or invokes an application menu, it additionally requires
input or menus control. The downstream native evidence fixes that effect set
before registration; a provider cannot choose a more privileged fallback after
dispatch. The conservative set covers every supported execution path of that
field. Neither a confirmation dialog nor possession of a target replaces it.

The operation that admits an interaction also declares the authority of every
possible cleanup mechanism. An Escape fallback needs input control at admission;
a native menu dismissal needs menu control. Cleanup after revocation is permitted
only to terminate that admitted interaction's owned effects, within its captured
target and consent limits. It cannot select a new fallback requiring authority
not admitted initially. Only the already agreed release of Koine-owned modifiers
may reach a newly active app. Menu-only paths therefore need native menu cleanup;
a combined input/menu alternative cannot replace them.

The herdr design may establish a bounded association from an iTerm session to a
herdr instance. It must define discovery authority, evidence, lifetime,
revalidation and failure classification; preserve equal-label and nested
instance distinctions; and state the geometry transformation and unknown case.
If the public field takes an iTerm reference, the existing owner read/control
check applies. If it takes an external identity, herdr must independently
validate it and declare any additional read authority needed for host data.
No universal cross-provider identity, atomic snapshot, shared native-object
registry or ref-remainder decoding is authorized by this association.

## Authority allocation

This table allocates **every Koine-requested effect**, including hidden
preparation and fallback calls under the boundary above. It is the
policy input to each concrete operation added to the trace below. Read fields
use their owner's read authority, with any additional read requirements.

| Effect or observation | Owner and required capabilities | Boundary / client responsibility |
| --- | --- | --- |
| Windows, stacking/visibility, display and window geometry | `desktop:read` | Client derives choices, labels and occlusion policy; unknown geometry is explicit. |
| Window focus; window geometry and restore; move between displays; display focus | `desktop:control` | No application keystroke, pointer-button or menu fallback under this grant. Display focus must not click a control or blank desktop as an implicit fallback; a combined operation would need a separately declared input requirement and cannot replace focus-only access. Label policy is client-owned. |
| Control-digit Space switching | `input:control` AND `desktop:control` | A bounded operation for the system, not for an app. Before it posts, Koine checks that the shortcut is on and uses Control and the digit, and that the desktop exists. It refuses while Koine is the front app. The [app input spec](app-input.md#limits-of-space-switching) states the remaining race. Input 1.0.0 serves the Space switch in this tree. |
| Pointer position, the pointer nudge and other pointer movement with no button held | `desktop:read` for the position. `desktop:control` for the nudge and the movement. | The client draws the reveal ring. Koine refuses a nudge while a pointer button is held, because a move then would be a drag, which needs input authority. The nudge receipt carries no position. |
| Synthesized pointer-button down/up/click/drag, including a context-menu fallback | `input:control`, plus the exposing provider's control and any other selected effects | Application input whatever the public field's name. Capture and revalidate the intended process/context; apply protected-target refusal. Menu-only paths cannot be replaced by right-click synthesis. This allocation does not add a general pointer-button API to the baseline. |
| System media keys: play/pause, next, previous, volume up, volume down and mute, posted as system-defined media-key events | `desktop:control` | macOS routes play/pause, next and previous to the Now Playing app, and volume up, volume down and mute to the system output. A media key is not an application key chord. A chord alternative needs input authority, and it does not satisfy the system route. A receipt says only that Koine posted the key. |
| Native special-location and catalogue inspection | `workspace:read`; the native contract fixes the three query roots and all reachable fields | Supplies native knowledge, not client filesystem access or raw traversal. Preserve source AND binary authority evidence and existing action guards. No child backend or arbitrary process control is selected. |
| Background System Settings preparation | `workspace:control` | Prepare uses activates=false and returns only process readiness, with no catalogue data, activation or consent request. |
| Conditional Automation consent | Explicit human action in Koine’s local explaining UI; private local-console seam, no GraphQL/bearer route | Exact-event preflight qualifies need; OS consent covers the Koine-host/System Settings pair. Closed UI outcomes retain pending ownership after the wait and offer manual denial guidance. |
| Selected System Settings pane/anchor reveal | `workspace:control` AND `desktop:control` | No-prompt exact misc/mvis then fixed-bundle openApplication(activates=true), with no implicit preparation/setup/custom URL. Exit between validation and submission can relaunch; callback incarnation mismatch fails ambiguously. Control receipt carries no catalogue metadata. |
| Launch/activate; file/folder/default-app/named-app opening; URL opening; reveal in Finder | `workspace:control` AND `desktop:control` | Activation is requested. Optional action process identity is a control receipt; installed paths/identifiers/default-handler metadata remain read data. Handler reactions can execute documents or follow redirects. No search, grant or prerequisite check implicitly launches or opens. |
| Clipboard writes: path or bundle identifier | Client-owned | Read the value under workspace read; client performs its own pasteboard write. No Koine clipboard mutation is required. |
| Application keystrokes | `input:control` | Target capture uses `input:read`. A chord goes into the event stream of the captured target, whether or not the target is the front app. Koine adds no focus or menu call, and it never posts an app chord at the HID event tap. Koine refuses only itself as a target, with the outcome `PROTECTED_TARGET`. Input 1.0.0 serves the capture and the chord in this tree. |
| Held-modifier start, step, renew, confirm and cancel | `input:control` | Input 1.1.0 serves five operations for Koine 0.9.0, as the [app input spec](app-input.md#holds) states. L and G pass. Every chord of a hold goes into the event stream of the captured target. On the process route, the press and the release of the held modifiers go there too. On the session route, Koine posts them at the HID event tap, and the target must be the front app. Koine owns the admitted hold and its cleanup. This tree ends a hold on a change of the front app, at the inactivity bound, on an ended target and at an orderly stop. It also ends a hold on a revocation, which framework minor 2 reports. The client owns the walk: its keys, its overlay and its labels. |
| Menu hierarchy/state/shortcuts; captured context target state | `menus:read` | Passive inspection cannot open a menu or report unpopulated contents as an empty complete list. Menus 1.0.0 captures a target and reads the app menu bar and the Apple menu, each in a read of its own. The read of the app menu bar never lists the Apple menu. Koine reports a submenu that Accessibility lists with no items as `UNKNOWN`. This tree serves the reads for Koine 0.8.0, as the [app menus spec](app-menus.md#reads) designs them. The [VM run](../verification/app-menus-acceptance-vm.md#reads) accepts the reads of six apps and of the Apple menu, each passive and in agreement with an independent reader. |
| Explicit context-menu/submenu opening, menu invocation, explicit finish/cancel | `menus:control` | Menu-only operation paths use native menu operations without application keystroke delivery or focus reclamation. Menus 1.0.0 presses one listed item of the app menu bar with `AXPress`, with no keystroke and no activation or focus call. It presses the held element only while its menu lists it and the item is enabled with the same title and shortcut. The other titles and shortcuts of that menu must also be unchanged. It refuses an item of the Apple menu, by the read that listed it or by its live place, with the outcome `APPLE_MENU_ITEM`. This tree serves the press for Koine 0.8.0, as the [app menus spec](app-menus.md#pressing-an-item-of-the-app) designs it. The [VM run](../verification/app-menus-acceptance-vm.md#presses) accepts presses in Safari, Finder and TextEdit, two of them in the background. It accepts the refusals of a disabled item, an item with a submenu and a replaced entry. Opening belongs to context menus. |
| Pressing an item of the Apple menu | `menus:control` AND `desktop:control` | A bounded operation whose items act on the whole Mac, such as Sleep, Restart and Shut Down. Menus 1.0.0 serves it as an operation of its own, under the same check as an item of an app. It refuses an item of the app menu bar with the outcome `APP_MENU_ITEM`. A menus grant alone presses the items of apps only. This tree serves it for Koine 0.8.0, as the [app menus spec](app-menus.md#pressing-an-item-of-the-apple-menu) designs it. The [VM run](../verification/app-menus-acceptance-vm.md#refusals) accepts About This Mac with both grants, and its refusal under `menus:control` alone. |
| Cleanup on revocation, inactivity, foreground loss and orderly shutdown | Owner of the already admitted input/menu interaction; every cleanup mechanism's capability included at its admission | This is termination of owned effects, not a new grant or client action. No new privileged fallback; only Koine-owned modifier releases may reach the new foreground app; no focus reclaim or Escape/cancel there. Unconfirmed cleanup remains unconfirmed. For a hold, Koine sends the cancel chord into the target alone, and then the release. On the session route, the release goes to the HID event tap, so a newly active app can receive it. The inactivity bound is 10 seconds. Framework minor 2 reports a revocation to the provider, as the [machine contract](machine.md#grant-bound-lifetimes) states. |
| iTerm state/labels and prerequisite discovery | `iterm:read` | Readiness does not install or configure. Client owns label placement and presentation. |
| iTerm panes/tabs, selection, movement, split, zoom, copy mode, rename/close/reorder | `iterm:control`, plus effect-dependent static additions described above | Native tool selection is distinct from desktop-window focus. Effect additions are fixed per field, not per call. |
| iTerm prerequisite setup | `iterm:control`, plus static additions for focus/input/menu effects if any | Explicit, bounded integration configuration, never arbitrary shell execution. Re-check prerequisites on action. |
| herdr context, panes/tabs/Spaces/worktrees/agents and geometry | `herdr:read`; also `iterm:read` when the field consumes host state | Preserve containing scope, current/focused/switchable and unknown values; clients order and navigate. |
| herdr pane/tab/Space commands, copy mode, scrollback, worktree creation/non-forcing removal/open/focus, agent selection/cycling, detach/stop | `herdr:control`, plus the same static effect additions | Client confirms removal; Koine still refuses forcing. Tool scope must not be inferred from equal labels. |
| herdr prerequisite discovery / explicit setup if required | `herdr:read` / `herdr:control`, plus any static effect additions | No implicit setup in reads; preserve integration and stale-target distinctions. |
| Google query/suggestions/typed-query fallback | Client-owned, then workspace and desktop control for URL opening | No Google proxy in Koine. |
| Client settings reload/relaunch | Client-owned | Opening the config directory in Zed uses workspace and desktop control. |

Existing desktop grants acquire the new desktop geometry/pointer/media surface
when implemented. They acquire neither workspace search/open nor input/menu
authority. The native grant UI and GraphQL descriptions must state this
provider-wide granularity. No capability implies another and requests cannot
combine several credentials.

Launch and open owns workspace control disclosure before workspace ships: any
registered installed application can be launched, and a default or named
document handler can execute scripts or follow location documents to other
schemes/targets. Refusing executable selectors and some payload metadata is not
a content sandbox. Both workspace and desktop control remain required.
App and file search owns the additional native catalogue disclosure before
version 1.2.0/schema 1.1.0 ships: workspace read publishes Koine-account location
values and app/settings metadata, including fixed application information/name files
and direct localization names, without client filesystem access; workspace control
permits background settings preparation alone; settings reveal also needs desktop
control and requests activation. Existing launch/open disclosure stays complete.
Core’s native UI and management catalogue must implement the corrected text before
advertising workspace-native-disclosures-v1; prior hosts refuse native providers
before load under the [host-feature decision](../adr/native-workspace-requires-disclosure-capable-host.md).
OS consent is explained and initiated only in Koine’s local UI.
Application population admission stages all bounded observations and shares
once-per-ID registration comparisons; global count/call/copy/deadline exhaustion
publishes FAILED/null items rather than an arbitrary source-order prefix. Native
agent/background declarations and associated running policies support client
filtering without provider suppression. G10/N5/V11 in the finite acceptance
contract own the actual P1024 useful population, budget accounting and independent
serviceability; review and native qualification remain pending.
Diagnostic saturation omits bounded guidance, not choices; source summaries still
retain omitted failure precedence. Settings confirmation timeout preserves only
uncontradicted complete-first-map positives as PARTIAL/TIME_LIMIT/UNKNOWN; an
incomplete first sweep or count/call/copy overflow remains FAILED/null. Lazy reveal
pre-check absence is unestablished, with no effect; V12 tests a retained selection
in a fresh unvisited incarnation. K213/k214 refuted the old strings-only/64 KiB/L/input construction. Selected
reader semantics now include platform/plain strings/loctables, 128 KiB files,
independent inventories and individual affected-fact refusal. Scoped 20 MiB
controlled raw gross and explicit-operation admission preserve no refund and
provider-owned real publication, with runtime internals excluded and no peak
guarantee. The candidate supplies no useful finite fit; the k215 consumption
hold and mandatory whole review/earned integration remain before k7. The approved
root-type/fixed-file/direct-localization scope remains the construction boundary. It keeps >=1,024-root INDEXED_ITEM and the independent action limit.
The [native-image decision](../adr/workspace-native-images-preserve-action-authority.md)
requires a routing-only principal guard and production adapters private to their
own images, including a principal-injection failing control; a clean action
image alone does not prove the action route safe.
Window layout owns disclosure of desktop's expanded provider-wide authority in
the native grant UI and GraphQL descriptions before its first new operation
ships; pointer and media extends that disclosure before its additions ship.
App input must disclose that controlling a terminal can type and execute commands
with the user's authority. Menu bar must disclose access to arbitrary exposed
application menu actions, including destructive ones and application reactions.
These grants are not restricted to the configured shortcut catalogue. Acceptance
checks the create/approve UI, existing-grant display after upgrade, and field
descriptions, without silently revoking or reauthorizing existing grants.

## Operation-to-capability trace

Each row below is an allocated requirement, **not an implemented operation**.
The owning increment replaces the operation cell with exact public coordinates,
complete static requirements (including reference-owner requirements), and
links to its three-seam evidence. Split a row when different mechanisms have
different grants. Keep client responsibilities and unresolved acceptance
visible. API design must resolve a conditional tool effect before implementation;
the phrase “plus effects” is not a completed trace.

V1 [native discovery](workspace-search.md) defines three workspace:read queries
for special locations, applications and modern System Settings on macOS 26+.
Clients own raw filesystem search, permissions, filtering, ordering, budgets,
MRU and clipboard. Location values grant no client access. The
[ownership decision](../adr/raw-filesystem-search-belongs-to-clients.md) and
[settings source decision](../adr/settings-discovery-uses-app-supplied-objects.md)
govern the selected Foundation, indexed/running/registration and app-supplied
settings sources. COMPLETE source observations are no exhaustive disk inventory.

Explicit background preparation requires workspace:control and publishes no
catalogue data. Conditional Automation consent is only an explicit human action
in Koine’s local explaining UI, with no GraphQL/bearer route. Selected pane/anchor reveal
requires workspace:control AND desktop:control. No read implicitly prepares,
sets up or acts. Source and actual binary boundaries preserve the four-action
no-listing/no-spawn/no-scripting guard. [Finite G/N/V acceptance](../verification/native-discovery-acceptance.md)
including useful identities/metadata, dialog/hydration, true native-return
ownership and independent listener/store/action outcomes remains pending.
Old raw-search payloads, find/worker scheduling and custom-walk accounts are
comparison input; their captures are no native discovery pass.

<!-- tc: on -->

The selected-action rows below use the [v1 long-location boundary](workspace-launch-and-open.md#long-location-action-boundary). The same `workspace:control` AND `desktop:control` operations resolve every selected location themselves. They refuse an extant location that is too long for the application hand-off of macOS, and they report `failed`. That refusal adds no capability, grant, consent or operation. Long-path application support is deferred past v1. The [route evaluation](../verification/long-action-route.md#v1-decision) records the evidence.

Action-only and native-discovery subjects stay distinct. So do the retained 1.0.0, repair 1.0.1 and future native discovery profiles. 

The signed application packages workspace release/schema 1.0.2. It adds the first cut of native discovery, `Query.workspaceSpecialLocations` and `Query.workspaceApplications`, to the repaired actions. The application holds it to its own [profile](../design/profiles/core-desktop-workspace-discovery-extension-host.json). 

The action-only repair 1.0.1 keeps its [profile](../design/profiles/core-desktop-workspace-repair-extension-host.json) ([record](../verification/action-repair-release.md)). The retained 1.0.0 profile is independent evidence. New native profiles pin workspace 1.2.0/schema 1.1.0 and update 1.3.0/schema 1.1.0, independently of action-only update 1.1.0/schema 1.0.1. No historical raw-search or action-only capture accepts any of them.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

| Inventory row | Operation allocation / client step | Increment; acceptance |
| --- | --- | --- |
| Desktop windows | `Query.desktopWindows` and every field of `DesktopWindowStacking`, `DesktopWindow` and `DesktopRect` need `desktop:read`. So does `Query.desktopWindowOnTop(ref:, point:)`. `Mutation.desktopSetWindowFrame(ref:, frame:)` needs `desktop:control`, and so does its hidden toggle of `AXEnhancedUserInterface`. Selection uses the existing `Mutation.desktopFocusWindow(ref:)` under `desktop:control`. The client computes every layout and keeps every frame for restore. `Mutation.inputSwitchSpace(number:)` switches Spaces, and it and every field of `InputSpaceSwitchReceipt` need `input:control` and `desktop:control`. | Desktop 1.0.1 for Koine 0.5.0 serves `desktopWindows` with order and visibility, `DesktopWindow.frame`, `desktopWindowOnTop` and `desktopSetWindowFrame`, as the [desktop contract](machine.md#window-layout) states. L, G, [N](../verification/desktop-window-layout-compatibility.md) and [V](../verification/desktop-window-layout-vm.md) pass. Input 1.0.0 for Koine 0.7.0 serves Space switching, as the [app input spec](app-input.md#space-switching) states. L and G pass. The [VM run](../verification/app-input-vm.md) accepts the switch, and its refusal with the shortcut off. |
| Displays | `Query.desktopDisplays` and every field of `DesktopDisplay` need `desktop:read`. `Mutation.desktopFocusDisplay(ref:)` needs `desktop:control` alone. It raises the front window, activates its application and moves the pointer, and it never clicks. The client computes the proportional move to another display from two visible frames. It sets the result with `desktopSetWindowFrame`. Display labels belong to the client. | Desktop 1.0.1 for Koine 0.5.0 serves `desktopDisplays` and `desktopFocusDisplay`, as the [desktop contract](machine.md#window-layout) states. L, G, [N](../verification/desktop-window-layout-compatibility.md) and [V](../verification/desktop-window-layout-vm.md) pass. Acceptance runs on one display. The move to another display, the repeated resize across displays and display focus on an empty display wait for a two-display check. Pending. |
| Named application launchers | `Mutation.workspaceLaunchApplication(application:)`; `workspace:control` AND `desktop:control` for all twelve applications, including VS Code. Unconstrained launch allows running-copy reuse; an installation constraint does not. | [Launch/open acceptance](workspace-launch-and-open.md#acceptance), including activation with another app frontmost and bounded acknowledgment. Served by the bundled workspace provider; L, G and N are established for this root, and V (activation, cold and warm, the twelve launchers, and the Gatekeeper timeout) is accepted in [launchers-vm.md](../verification/launchers-vm.md). |
| Application native catalogue | `Query.workspaceApplications` and every field of `WorkspaceApplicationsResult`, `WorkspaceApplicationChoice`, `WorkspaceDiscoveryCoverage`, `WorkspaceDiscoveryDiagnostic` and `WorkspaceDiscoveryPermissionHint`. Each needs `workspace:read` and nothing else. The client owns name filtering, the chooser, ranking, recent use, the action menu and the clipboard. | Served in Koine 0.4.0, workspace 1.0.2. The root lists the applications of the Spotlight index with path, name, bundle identifier and source `INDEXED_APPS`. It tells an empty, a failed and a late answer apart from a complete one. L: [ApplicationCatalogueTests](../../Tests/WorkspaceProviderLogicTests/ApplicationCatalogueTests.swift). G: [WorkspaceApplicationCatalogueTests](../../Tests/KoineServerTests/WorkspaceApplicationCatalogueTests.swift). Details are in [the search spec](workspace-search.md#application-catalogue-served-in-koine-040). The query sets no search scope, because the indexed local computer scope filled in too slowly in a VM. N: the signed bundle loads in the new host, and the released 0.3.0 host refuses it, in [the compatibility record](../verification/workspace-compatibility.md). V: the signed bundle passes in [the discovery VM record](../verification/discovery-vm.md). The running and registration supplements, the bundle reader, populous usefulness (G10/N5/V11) and explicit metadata (G11/N8/V13) belong to later cuts. See the [current requirements](../requirements/modaliser-workflows.md#ownership-and-existing-constraints). |
| Special locations | `Query.workspaceSpecialLocations(requests:)` and every field of `WorkspaceSpecialLocationsResult`, `WorkspaceSpecialLocation`, `WorkspaceDiscoveryCoverage`, `WorkspaceDiscoveryDiagnostic` and `WorkspaceDiscoveryPermissionHint`. Each needs `workspace:read` and nothing else. The root grants no listing and no access. | Served in Koine 0.4.0, workspace 1.0.2. The ten default pairs give Foundation values with unknown contents and honest diagnostics. L: [SpecialLocationsTests](../../Tests/WorkspaceProviderLogicTests/SpecialLocationsTests.swift). G: [WorkspaceSpecialLocationsTests](../../Tests/KoineServerTests/WorkspaceSpecialLocationsTests.swift). Details are in [the search spec](workspace-search.md#served-in-koine-040). N: [the compatibility record](../verification/workspace-compatibility.md). V: [the discovery VM record](../verification/discovery-vm.md), where each of the ten pairs has a value and no permission dialog appears. |
| System Settings native catalogue | Query.workspaceSettings and all reachable fields; workspace:read; already-running fixed target only. | Two bounded pALL/ID-contained-anchor sweeps; stable replies certify no lazy health. Positive choices PARTIAL/observations UNKNOWN, empty panes UNKNOWN/null and empty anchors null. Every exposed pane/anchor and ordinary-area witness remains required; G4/N4/N5/V12 cold/warm qualification pending. |
| Settings background preparation | Mutation.workspacePrepareSettings and all reachable fields; workspace:control only; no catalogue data or requested activation. | Stopped-target background launch, already-running no-reactivation, process readiness/late outcomes and foreground witnesses pending. |
| Explicit settings Automation setup | Koine local explaining UI and private local-console seam only; no GraphQL coordinate or bearer authority. | Conditional exact READ/REVEAL preflight, target-wide OS grant, unchanged posture first, closed outcomes, manual denial remedy and late-answer ownership pending. |
| Selected settings reveal | Mutation.workspaceRevealSetting(selection:) and all reachable fields; workspace:control AND desktop:control. | Re-resolve exact pane/anchor; no-prompt misc/mvis plus fixed-bundle activation, including exit/relaunch race; no implicit preparation/setup/arbitrary URL. Native visible-destination and authority acceptance pending. |
| Application catalogue — selected actions | `Mutation.workspaceLaunchApplication(application:)` and `Mutation.workspaceOpenPath(path:, application:)` with the identifier AND the path of a catalogue choice. `Mutation.workspaceRevealPath(path:)` for its location. Every receipt needs `workspace:control` AND `desktop:control`. | The existing [v1 action limit](workspace-launch-and-open.md#long-location-action-boundary) binds. In Koine 0.4.0 a choice gives its identifier and path as the index reports them, and the action resolves both again. A choice with a null identifier cannot be launched by identifier. V: [the discovery VM record](../verification/discovery-vm.md) launches Notes with the identifier and path that the catalogue gave. The L1500 long-location evidence (G11/N8/V13) and the exact copy identity of a choice belong to later cuts. Retained action-only binaries and receipts are not native discovery evidence. The app-reveal notice stays live. |
| Raw filesystem search | Client-owned traversal, filename matching, ordering, limits and OS permissions; no Koine search coordinate. | Client work. Koine's special-location/catalogue and explicit-action acceptance remains separate. Former raw home/order/work omissions are not Koine catalogue requirements. |
| Client-found files — selected actions | Mutation.workspaceOpenPath(path:, application:) for default or explicit Zed; Mutation.workspaceRevealPath(path:); every receipt needs workspace:control AND desktop:control. | Existing [v1 limit](workspace-launch-and-open.md#long-location-action-boundary), resolution and type refusal bind. No Koine raw-search read is implicit. Protected default opening remains a separate decision. |
| Web search | Client query/suggestions/typed-query fallback; `Mutation.workspaceOpenURL(url:)`, `workspace:control` AND `desktop:control` | [Launch/open acceptance](workspace-launch-and-open.md#acceptance). Served by the bundled workspace provider; L, G, N and V are established for this root ([evidence](workspace-launch-and-open.md#evidence-so-far), [VM acceptance](../verification/open-url-vm.md)), except Dia's page load, which stays pending an account decision. Client responsibilities, recorded: query entry, the search engine and its template, suggestions and the typed-query fallback (the one open, chosen before the request) are the client's; Koine makes no search request and has no Google proxy (its network calls over the VM run include no `connect`). The [contract-only client](../../clients/contract-only/README.md) does all of it from the documented contract ([findings](../verification/open-url-contract-client-findings.md)). |
| Media | `Mutation.desktopPostMediaKey(key:)` needs `desktop:control` alone, for each of the six keys of `DesktopMediaKey`: play/pause, next, previous, volume up, volume down and mute. So does every field of `DesktopMediaKeyReceipt`. macOS sends play/pause, next and previous to the Now Playing app, and volume up, volume down and mute change the system output. The client binds the keys. | Desktop 1.0.2 for Koine 0.6.0, as the [desktop contract](machine.md#pointer-and-media) states. This tree serves the six keys. With no Now Playing app, play/pause makes macOS open Music, and next and previous do nothing ([Music check](../verification/media-key-music-launch.md)). L tests cover the key number and the down and up states of each key, the consent checks and the order of the steps. G tests cover the authority and the descriptions. No G test asks for a key with a control grant. The [compatibility pairs](../verification/desktop-pointer-media-compatibility.md) prove that the released 0.4.1 and 0.5.0 hosts refuse desktop 1.0.2 before load. The [VM run](../verification/desktop-pointer-media-vm.md) accepts the six keys on the signed bundle while Music plays in the background and TextEdit stays in front. Music honours key 19 for next and key 20 for previous. |
| Pointer | `Query.desktopPointer` and every field of `DesktopPointer` and `DesktopPoint` need `desktop:read`. `Mutation.desktopNudgePointer` needs `desktop:control` alone, and so does every field of `DesktopPointerNudgeReceipt`. The nudge refuses while a pointer button is held. The client draws the ring, and it finds the display under the pointer from the display frames. | Desktop 1.0.2 for Koine 0.6.0, as the [desktop contract](machine.md#pointer-and-media) states. This tree serves the position read and the nudge. L tests cover the nudge path, the refusal while a button is held, the consent checks and the conversion into screen coordinates. G tests cover the authority, the descriptions and the position read. No G test calls the nudge with a control grant. The [compatibility pairs](../verification/desktop-pointer-media-compatibility.md) prove that the released 0.4.1 and 0.5.0 hosts refuse desktop 1.0.2 before load. The [VM run](../verification/desktop-pointer-media-vm.md) accepts the position read within one point of a witness. It accepts the nudge as two mouse-moved events that leave the pointer where it was. No witness in the VM can see a hidden pointer appear again. |
| Client settings | `Mutation.workspaceOpenPath(path:, application:)` selects installed Zed; `workspace:control` AND `desktop:control`; client reload/relaunch | [Launch/open acceptance](workspace-launch-and-open.md#acceptance). Served by the bundled workspace provider; L, G, N and V are established for this root ([evidence](workspace-launch-and-open.md#evidence-so-far)); the configuration directory opened in installed Zed in a prepared VM ([open-path-vm.md](../verification/open-path-vm.md#opening-in-the-default-handler-and-in-zed)). Reload and relaunch stay client-owned. |
| Safari | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0, as the [app input spec](app-input.md) designs it. This tree serves the capture and the chord, and L and G pass. The [VM run](../verification/app-input-vm.md) accepts all five rows, and a chord to Safari in the background. The [compatibility pairs](../verification/app-input-compatibility.md) prove that the released 0.6.0 refuses input 1.0.0 before load. |
| Dia | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. The recent-tab walk starts with one `Mutation.inputStartHold(target:, modifiers:, opening:, cancel:, route:)` on the `SESSION` route. It holds Control, sends Tab and names Escape. `Mutation.inputStepHold`, `inputRenewHold`, `inputConfirmHold` and `inputCancelHold` follow under `input:control`, and so does every field of `InputHoldReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [scheduled check on Antony's Mac](../verification/app-input-host.md) proves the route for Chromium with one chord, New Tab, but no row. The rows wait with issue #7, because a fresh VM stops at Dia's work-email gate. Input 1.1.0 for Koine 0.9.0 designs the walk. The [hold probe](../verification/hold-probe.md) found that Dia reads the session keyboard state for its list, so the walk takes the session route. This tree serves the five hold operations on both routes, and L and G pass. The [compatibility pairs](../verification/held-interactions-compatibility.md) pass: the released 0.8.0 host refuses input 1.1.0 before load. The [VM run](../verification/held-interactions-vm.md) accepts the walk in Zed on both routes, with each end that Koine chooses. The notarised 0.9.0 bundle passed it too. The [scheduled test on Antony's Mac](../verification/held-interactions-host.md) accepts the walk in Dia on the session route. One walk switched the tab, and one walk left it unchanged. In Dia, an end at a change of the front app can switch the tab, as issue #46 records. |
| Finder | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [VM run](../verification/app-input-vm.md) accepts all 16 rows. |
| Mail | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The rows need an account, so they belong to the account-dependent item of the roadmap. Pending. |
| Slack | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The rows need an account, so they belong to the account-dependent item of the roadmap. Pending. |
| Zed | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [VM run](../verification/app-input-vm.md) accepts the command palette. [Issue #35](https://github.com/Linkuistics/Koine/issues/35) holds the other rows. |
| Signal | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The rows need an account, so they belong to the account-dependent item of the roadmap. Pending. |
| Messages | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The rows need an account, so they belong to the account-dependent item of the roadmap. Pending. |
| Telegram | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [scheduled check on Antony's Mac](../verification/app-input-host.md) proves the route for Qt with one chord, Search in Chat, but no row. The rows need an account, so they belong to the account-dependent item of the roadmap. |
| Obsidian | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [VM run](../verification/app-input-vm.md) accepts the new note. [Issue #35](https://github.com/Linkuistics/Koine/issues/35) holds the other rows. |
| Zotero | `Query.inputFrontTarget` or `Query.inputTarget(process:)` captures the app under `input:read`. Each row is one `Mutation.inputSendKeystroke(target:, key:, modifiers:)` under `input:control`, and so is every field of `InputKeystrokeReceipt`. | Input 1.0.0 for Koine 0.7.0. This tree serves the capture and the chord, and L and G pass. The [VM run](../verification/app-input-vm.md) accepts the advanced search. [Issue #35](https://github.com/Linkuistics/Koine/issues/35) holds the quick search row. |
| iTerm | iTerm read/control; record every static addition from native effects; full tab/pane label state | iTerm. Pending. |
| Terminal context | herdr read plus host-read requirements fixed by the association design; client chain navigation | herdr. Pending. |
| herdr panes | herdr read/control plus declared effects; copy mode and editor scrollback remain distinct | herdr. Pending. |
| herdr tabs and Spaces | herdr read/control plus declared effects; scoped selection and reordering | herdr. Pending. |
| herdr worktrees | herdr read/control plus declared effects; client removal confirmation | herdr. Pending. |
| herdr agents and lifetime | herdr read/control plus declared effects; client status ordering; distinguish detach/stop | herdr. Pending. |
| Integration setup | Owning tool's read/control, plus declared effects; no automatic setup | iTerm; herdr if needed. Pending. |
| Application menu bar (additional requirement) | `Query.menusFrontTarget` or `Query.menusTarget(process:)` captures the app under `menus:read`. `Query.menusAppMenuBar(target:)` and `Query.menusAppleMenu(target:)` read the app menu bar and the Apple menu under `menus:read`, and so does every field of `MenusTarget`, `MenusAppMenuBar`, `MenusAppleMenu`, `MenusMenu`, `MenusItem` and `MenusShortcut`. `Mutation.menusPressItem(item:)` presses an item of the app under `menus:control`, and so does every field of `MenusItemPressReceipt`. `Mutation.menusPressAppleMenuItem(item:)` and every field of `MenusAppleMenuPressReceipt` need `menus:control` AND `desktop:control`. The client owns the filtering and the search of the items. | Menus 1.0.0 for Koine 0.8.0, as the [app menus spec](app-menus.md) designs it. This tree serves target capture, both reads and both presses, and L and G tests cover them. No G test presses an item. The [compatibility pairs](../verification/app-menus-compatibility.md) prove that the released 0.7.0 refuses menus 1.0.0 before load. The [VM run](../verification/app-menus-acceptance-vm.md) accepts the reads, the presses and the refusals on the signed bundle, and the notarised 0.8.0 bundle passed it again. Issue [#39](https://github.com/Linkuistics/Koine/issues/39) holds a read that one slow element fails. Issue [#40](https://github.com/Linkuistics/Koine/issues/40) holds a title that follows the front state. Opened submenus belong to context menus. |
| Context menus (additional requirement) | Menus read/control; both point and focused-element capture; same lifecycle | Context menus. Pending. |
| List and label state (cross-cutting requirement) | Desktop: window frames, order and visibility from `Query.desktopWindows`, the answer of `Query.desktopWindowOnTop` and display frames from `Query.desktopDisplays`, all under `desktop:read`. A frame, an order or a visibility that Koine cannot establish is unknown, never invented. iTerm and herdr reads as applicable. The client places, draws and orders labels, and it asks about cover before it draws its own labels. | Desktop 1.0.1 for Koine 0.5.0 serves window frames, order, visibility, the point answer and display frames. L, G, [N](../verification/desktop-window-layout-compatibility.md) and [V](../verification/desktop-window-layout-vm.md) pass. iTerm and herdr follow in their own increments. Pending. |
| Interruption and cleanup (cross-cutting requirement) | Input 1.1.0 ends a hold as a cancel in four cases. They are a change of the front app, the 10-second inactivity bound, a revocation and an orderly quit. It reports `TARGET_ENDED` when the target quits, and `UNCONFIRMED` for a cleanup that it could not post. Framework minor 2 with `grant-bound-lifetimes-v1` reports each revocation to the provider. The recovery after a crash is Escape in the target app, then a press and release of each held modifier. | Input 1.1.0 serves it for Koine 0.9.0, as the [app input spec](app-input.md#how-koine-ends-a-hold) states. The [compatibility pairs](../verification/held-interactions-compatibility.md) pass. The released 0.8.0 host supplies framework minor 1, so it refuses input 1.1.0 before load. The [VM run](../verification/held-interactions-vm.md) accepts the four ends in Zed on both routes, and the notarised 0.9.0 bundle passed it too. Each end leaves the tab unchanged and both keyboard states without Control. Issue #42 holds a run that crashes Koine during a hold, and issue #47 holds the ends that the VM run leaves untested. Context menus reuse the lifecycle. |
| Grant disclosure (cross-cutting requirement) | Native grant creation, approval and existing-grant views, plus GraphQL descriptions. They disclose provider-wide effects and application reactions. For window layout, `KoineManagement.capabilityDisclosures` and the Settings window state the wider `desktop:read` and `desktop:control` reach. The new desktop root fields state it in their descriptions. For pointer and media, the same catalogue and the Settings window also state the pointer position and the nudge. They state the media keys that reach the Now Playing app, the change of volume and mute, and that play/pause can open Music. | Launch and open for action-only workspace is accepted in [workspace-disclosure-vm.md](../verification/workspace-disclosure-vm.md). App-and-file-search implements the revised core native disclosures and `workspace-native-disclosures-v1` before the native release, with prior-host refusal. Its native acceptance is pending. The core serves the [desktop disclosures](machine.md#capability-disclosures) and advertises `desktop-disclosures-v1`, which desktop 1.0.1 requires. A G test proves that a host without the feature refuses the bundle before load. The [compatibility pairs](../verification/desktop-window-layout-compatibility.md) prove that the released 0.4.1 host refuses it. The [VM run](../verification/desktop-window-layout-vm.md) accepts the desktop disclosures in all three views and after a restart. Pointer and media extend that disclosure in Koine 0.6.0. The core serves the [desktop disclosures](machine.md#capability-disclosures) of 0.6.0 and advertises `desktop-disclosures-v2` beside `desktop-disclosures-v1`. Desktop 1.0.2 requires `desktop-disclosures-v2` alone, so the released 0.5.0 host refuses it before load. G tests cover the served text and the descriptions, and they prove that a host without `desktop-disclosures-v2` refuses the bundle before load. The [compatibility pairs](../verification/desktop-pointer-media-compatibility.md) prove that the released 0.5.0 host refuses it. The [VM run](../verification/desktop-pointer-media-vm.md) accepts the disclosures of 0.6.0 in all three views and after a restart. App input adds the `input:read` and `input:control` disclosures in Koine 0.7.0, as the [machine contract](machine.md#capability-disclosures) states them. Input needs no host feature, because every earlier host keeps the input slot reserved-only. The core serves both texts in this tree. G tests cover the served text and the descriptions. The [VM run](../verification/app-input-vm.md) accepts the input disclosures in all three views and after a restart. The app menu bar adds the `menus:read` and `menus:control` disclosures in Koine 0.8.0. It also adds the Apple menu press to the `desktop:control` disclosure, as the [machine contract](machine.md#capability-disclosures) states them. Menus needs no host feature, because every earlier host keeps the menus slot reserved-only, and no earlier grant holds a menus capability. The core serves both texts and the addition in this tree. G tests cover the served text and the descriptions. The [VM run](../verification/app-menus-acceptance-vm.md#disclosures) accepts the menus disclosures and the addition in all three views and after a restart. Held interactions widen the `input:control` disclosure in Koine 0.9.0, and the host advertises `input-disclosures-v1` with it, as the [machine contract](machine.md#capability-disclosures) states. Input 1.1.0 requires that feature, so the released 0.8.0 host refuses it before load. The core serves the text of 0.9.0 and advertises the feature in this tree. G tests cover the served text and the descriptions, and they prove that a host without `input-disclosures-v1` refuses the bundle before load. |

The standalone acceptance client demonstrates Koine's part and identifies every
client step. Account-dependent results require dedicated VM accounts and data;
missing accounts remain pending live work. Unavailable integration reporting
does not satisfy a required working integration. VS Code screen operations,
Zellij, Neovim, status-item menus and Dock menus are outside this baseline.

## Dependency results and failure classification

New operations that can encounter a missing application, handler or integration
use provider-prefixed schema objects expressing **available** versus
**dependency unavailable**, with a machine-readable reason and human guidance.
The unavailable branch has no successful value; the available branch carries
the operation's result. Exact field names and closed reason enums belong to the
owning increment and must be in its SDL. Ordinary objects, enums and nullable
members suffice; the framework need not add unions or interfaces.

For a list, available with an empty list is success. Dependency unavailable has
no list; it must not be encoded as the same empty list. If submenus need opening,
their explicit population state is neither dependency absence nor an empty
complete list. Unknown state/geometry is similarly represented explicitly.

Native discovery must identify its declared sources and distinguish availability
from completeness. An empty incomplete catalogue is not a complete inventory.
Observed missing named consent retains the permission/os-permission error with
Koine as owner. A policy refusal to risk a prompt instead leaves consent unknown,
as the [diagnostic decision](../adr/prompt-risk-is-search-data.md) explains.
Authorization, lifecycle and publication errors remain separate.

The [native discovery contract](workspace-search.md#coverage-and-frozen-publication)
defines AVAILABLE/PARTIAL/UNKNOWN/BLOCKED/UNAVAILABLE/FAILED, source provenance,
nullable frozen items and no-progress failure → block → unavailable → unknown
precedence. Independent publication/lifecycle errors keep their paths. Missing
indexes or app-side API readiness are prerequisites, not observed missing OS
consent. The old raw per-root payload remains comparison only.

| Situation | Observable contract |
| --- | --- |
| Application not installed, no suitable opener, prerequisite missing or unsupported integration version | Typed dependency-unavailable result with a documented reason, no successful value and no action attempted. |
| Issued target removed/replaced, wrong resource kind or stale captured context | Existing `unavailable` error, with its normal path and null propagation. |
| Successful search/list with nothing matching | Available result with an empty list and no execution error. |
| Missing or revoked client authority | Existing `permission` / `capability`; check before resolving readiness or disclosing resources. |
| Missing native consent | Existing `permission` / `os-permission`; not a missing dependency and not an empty result. |
| Unexpected native/protocol failure, timeout, or dependency lost after effects may have started | Existing `failed`; no assertion that nothing happened and no automatic replay. |
| Provider absent from the served schema | Client detects missing coordinates through introspection; sending them is GraphQL validation failure. An unknown reference authority remains `unknown-provider`. Managers can inspect loader diagnostics. |

The action path checks prerequisites itself after authority admission; a prior
readiness query can become stale. A dependency result on a mutation promises
that **that action** did not begin its domain effects. It says nothing about
earlier root actions in the same operation. Where the provider cannot establish
that promise, return `failed` rather than a reassuring unavailable result.
If target withdrawal and dependency absence overlap, locally established
withdrawal is reported as stale; otherwise a missing prerequisite can be
reported without claiming the old target remains valid. Permission checks still
precede disclosure. Existing desktop error behavior does not change.

All readiness/search/inspection reads must avoid OS consent prompts, not just
Accessibility reads. Where checking or traversing a scope would itself prompt,
do not attempt it: report consent status or coverage as unknown/blocked and
direct the user to Koine's explicit setup guidance. New operations follow the
Machine contract's extension-only consent diagnostics. Their concrete consent
inventory, target application/scope and consent-acquisition path must be settled
by their evidence/design owner. This policy approves no new entitlement or
consent; any signing-posture change is still raised with Antony first.

The [protected-path probe](../verification/protected-path-metadata.md#handler-lookup-limit)
found a concrete limit for workspace: tested first-use metadata and registered-app
inspection was prompt-free on Desktop, Documents and Downloads, but file-URL
default-handler lookup for documents prompted. Native discovery must keep
handler metadata unknown/blocked wherever no prompt-free route has been established,
and must not call that lookup to discover whether consent is needed. Protected
default opening remains pending; this result authorizes no new consent or
content-type-only substitution. The metadata result does not establish prompt-free
directory traversal or content search. Removable/network volumes were unavailable.

The [earlier search comparison](../verification/search-discovery.md) measured
ordinary directory and application inspection, prompting protected enumeration,
and no useful index-health signal. Its observations retain their original bounds.
The [current agreement](workspace-search.md) gives raw filesystem search to
clients and native locations/catalogues to Koine. Previous tool-backed
measurements prove no catalogue permission equivalence. The native contract and finite signed macOS 26+ acceptance qualify each exact
source/target. K201 permits only conditional explicit Automation setup needed by
useful exact events; k204 fixes initiation in Koine’s local explaining UI alone,
with target-wide consent scope. No read requests it and no unrelated consent is selected.

## Compatibility and delivery

Keep `koine-desktop/1`. New provider schemas and optional fields are additive;
existing fields, input meaning, nullability and error kinds keep their meaning.
New required behavior in the native framework is governed by
[additional capability requirements](machine.md#additional-capability-requirements).
Provider schemas remain independent of the framework version: loading a binary
does not establish its GraphQL compatibility.

Each increment maintains its provider SDL design artifact and example client
operations, and extends the repeatable conformance task to assemble the core
and **exact active provider set** in canonical composition order. Compare the
complete served SDL/digest, not just the desktop subset. Preserve a core +
desktop conformance profile for old binaries and explicit absent/rejected
provider profiles. A disabled provider's omission must not silently shrink an
acceptance profile that requires it. Clients use introspection and schemaDigest
to discover additions; they do not infer availability from a release version.
Profiles pin expected candidate versions as well as the active identity set:
identical SDL/digests do not prove which binary was selected. Per-user replacements
occupy shipped positions; other per-user providers follow. Keep old-host profiles
separate from extension-host profiles with additive candidate diagnostics.

<!-- tc: on -->

Framework minor 1 implements the framework feature itself, with
`additional-capabilities-v1`. Koine enforces it at whole-mutation preflight, at
dispatch admission and at read publication, with the missing-owner cascade. The
public seam establishes it over in-test contributions, and independently built
binaries establish it too (`AdditionalCapabilityTests`,
[binary-compatibility.md](../verification/binary-compatibility.md)). No shipped
provider declared an additional requirement until the workspace provider of the
launch-and-open increment, its first consumer. `workspaceLaunchApplication` and
every field that it reaches require `workspace:control` with an additional
`desktop:control`. The existing native seam composes and loads them
(`WorkspaceCompositionTests`, `WorkspaceProviderTests`).

The planning of launch-and-open included that vertical dependency. This design
adds no implementation leaves.

Framework minor 2 implements the support for grant-bound lifetimes, with the
feature `grant-bound-lifetimes-v1`, as the
[machine contract](machine.md#grant-bound-lifetimes) states. Input 1.1.0 is its
first consumer. `GrantBoundLifetimeTests` and `RevocationOrderingTests`
establish it at the public seam, with the fixture provider. The
[compatibility record](../verification/binary-compatibility.md#framework-minor-2-grant-bound-lifetimes)
establishes it in independently built binaries.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

Launch-and-open also implements the Machine contract's
[selection acceptance cases](machine.md#selection-acceptance), including independent
signed desktop/workspace updates, old-host refusal, approval, reserved collisions,
multiple candidates, visible tie fallback, candidate-specific staging, no late
fallback, missing-owner cascades, startup failure, native-name publication and
exact-candidate conformance. That table assigns each case N/G/V seams, requires
fresh native host processes and marker controls, and explains purpose-built
sealed-host fixtures. Every case is pending until its assigned evidence is
recorded; earlier single-bundle compatibility evidence does not close it.

## Test seams

Reuse the three agreed seams. The GraphQL engine's native-provider composition
point selects controlled test providers for authorization/order tests; the real
provider binaries and real applications establish native behavior. These are
existing enabling points, not a new public testing API or mocks of desktop apps.
Workspace also substitutes its private native adapter inside provider-local
tests to exercise its real classification and completion logic. These supporting
checks do not replace the three product seams: a composition fake cannot prove
workspace's native-result mapping, and a substituted adapter cannot prove an OS
outcome or independently built native compatibility.

<!-- tc: on -->

| Seam | Required evidence for this architecture |
| --- | --- |
| Public GraphQL | A read-only or focus-only grant cannot send keys or invoke menus. Input-only and menu-only control paths work without desktop control, with their own references and receipts. Workspace-only control cannot launch, open or reveal. When any declared additional capability is missing, Koine denies the entire selected mutation before all actions. Aliases, fragments, input objects, defaults and skipped fields keep the rule. Revocation before dispatch refuses the next action. Read publication checks all read requirements again. |
| Public GraphQL | These results stay distinct: an unavailable dependency, a stale target, a complete empty result, incomplete or unknown discovery coverage and both permission classes. That includes a prerequisite that vanishes between readiness and action. Existing desktop classifications do not change. Protected readiness does not leak through a denied grant. |
| Public GraphQL and isolated VMs | Input and menu grants cannot drive the approval, creation, revocation or Quit controls of Koine. That includes previously obtained targets and session-directed paths. Every other app is a target under the capabilities, consent and security prompts included. Space switching needs both input control and desktop control. Disabled and remapped bindings exercise the refusal and the stated race limit. A display-focus or menu-only grant never acquires a pointer-button fallback. <!-- tc: depart synonym-rotation because "display" here names a monitor, a noun, and not the action "show" --> |
| Native binary interface | Old compiled registrations keep their old behaviour on the new framework. An old host refuses a provider that requires additional-capabilities-v1 before it loads. The checks of the new host enforce the actual extra requirements of that provider. Compare independently built binaries and signed supported pairs. Test unavailable capability owners and a disagreement between registration and manifest. **Established for the framework feature**, with a fixture provider, on independently built unsigned hosts. The released host refuses the fixture before load. The new host enforces its set, and it refuses an undeclared use and a disagreement between manifest and descriptor. An old provider and the released desktop provider run unchanged on the new host. **Pending**: the extra requirements of the workspace provider itself, and every signed pair. |
| Native call-path inspection and isolated TestAnyware macOS VMs | Enumerate each primitive, parameter, preparation, fallback and cleanup path against the authority trace. To distinguish extra activation calls of Koine from app reactions, use targets whose invoked operation does not itself change focus. Record both the observations and the inspected calls. A focus change in a VM alone proves neither the presence nor the absence of a hidden call. Workspace activation requires both grants. Real menu-only and application-input-only paths keep independent grants. Record the permissions, the app and tool versions, the limits and the pending account cases. |
| Native discovery source and native-binary call-path inspection | Inspect the actual catalogue and location mechanisms under workspace:read. Meanwhile, keep the independently controlled action paths that spawn nothing and list nothing. The native contract allocates effects, cleanup and exact controls across the boundary. Only private discovery admits the exception of k212 for fixed files and direct localisation. That exception has no general listing route, and no reader route through actions or a shared lookup. Before completion, k127, k7 and k30 keep their duties of concrete construction and actual acceptance. No child is selected. Simply allowing forbidden imports is not enough. <!-- tc: depart synonym-rotation because "fixed files" uses "fixed" as an adjective for a known file, not the action "repair" --> |
| Isolated TestAnyware macOS VMs | Every read stays free of prompts, also the first access to protected roots and the Automation readiness. Cleanup after revocation or inactivity uses only mechanisms admitted at the outset. The grant UI and the descriptions disclose three reaches before each surface ships. They are the app and document reach of workspace, the expanded desktop control, and the broad reach of input and menus. |

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

The module boundary keeps caller obligations to target capture, capability
selection and one operation/result contract. It separates discovery from
effects and client presentation from provider state. Its costs are independent
target lookups, six bundles, the additional-capability framework feature and the
host selection feature. A native
operation whose effect set cannot be fixed before dispatch, or a requirement to
transfer a held target across providers, would disprove the sufficiency of this
design and must return to design before implementation. The accepted platform
races are unchanged; diagrams and source inspection are not native guarantees.

## Grouped refinement and retained hold

The [grouped inventory/key refinement](../verification/application-metadata-grouped-storage.md) replaces complete retained key
partitions with independent linked-slab owners, while preserving the selected
reader semantics, scoped gates, every saved association and the full wire. Its
controlled local/source/two-walk enclosure still exceeds 20 MiB before other
terms; it establishes no useful fit or native pass. Earlier independent-block
numbers remain reproducible comparison. The amended private design boundary is complete; whole-producer review and the
advertisement/consumption holds remain. The [selected qualification order](../adr/application-metadata-qualification-precedes-analytic-fit.md) selects ordering only.
Private construction requires the complete [eligibility conjunction](application-metadata-private-qualification.md#eligibility-and-existing-qualification-sequence);
that predicate, rather than an abbreviated ordering summary, governs builds. Advertisement/downstream consumption remain held until full useful
native operands, actual complete selected responses, required witnesses and
independent serviceability qualify. Failed/refused/unknown required useful cases
and unavailable subjects keep those holds and affected acceptance work live.
Existing whole-producer review, all native G/N/V, actual full operands/response,
useful breadth and independent authority/action/Settings/disclosure/compatibility
duties remain. No repeated strict/scoped selection or new capture leaf follows.
