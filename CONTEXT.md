# Koine language

Terms shared with ModalAnyware's glossary. ModalAnyware's documents say
"Machine server" where this project says Koine. Where the two glossaries
differ, this one governs and ModalAnyware's follows.

## Language

<!-- tc: pending because this glossary has hundreds of findings; an entry converts when an edit touches it -->

**Koine**: This project: the **Machine server**.
_Avoid_: MachineWare

**Machine abstraction**: The view of applications and the desktop as a lazy
graph of queryable state and executable commands, supplied by **providers**
and served by the **Machine server**.

**Machine package**: The independent Swift package containing the generic
mechanism and provider contracts behind the **Machine abstraction**. It is
the core of the **Machine server** and has no dependency on macOS, on a
concrete application or on any client. It uses the **provider framework** for
the native provider contract; the term does not prescribe the inherited
query/execute payload.

**Machine server**: The separate resident application that exposes the **Machine
abstraction** through a fully introspectable GraphQL API with a capability
model, hosts native **providers**, holds the OS permissions for their
operations. Its menu bar item, **settings window** and **providers** run in the same process.
No project includes the server; ModalAnyware is one of its
**clients**.

**Settings window**: Koine's one native window, opened from its menu bar item,
where the user completes setup, reviews client grant requests and manages
**grants**. Closing it leaves the **Machine server** running.
_Avoid_: management window, Koine's window

**Qualified recurrence**: A Settings selection whose qualified setup, input and
observations establish failure to return the one front/focused **Settings
window**, under the [ordering protocol](docs/verification/settings-activation/ORDERING-EVALUATION-PLAN.md#input-and-observation-qualification).
It excludes unavailable evidence and separately classified process loss; it
establishes no native cause.

**Focused evaluation**: The ordering protocol's two fresh-guest slots that each
exercise first launch and four Settings selections before complete acceptance.
Its [fixed set](docs/verification/settings-activation/ORDERING-EVALUATION-PLAN.md#fixed-sets-and-subject)
is a finite behavioral convention, not a reliability estimate.

**Ordinary acceptance**: The ordering protocol's separately declared three
complete fresh-guest scenarios, admitted only after **focused evaluation**
qualifies and using the same frozen candidate with diagnostics disabled.
The [acceptance duties](docs/verification/settings-activation/ORDERING-EVALUATION-PLAN.md#complete-ordinary-acceptance-and-preserved-duties)
cover every assertion and required evidence item, with claims limited to that sample.

<!-- tc: on -->

**Settings sequence caller**: The proposed process that declares the five evaluation slots
and performs each per-slot caller role. The slots are E01 and E02 of **focused evaluation**
and A01, A02 and A03 of **ordinary acceptance**.
It retains preflight and admission outcomes, and it blocks later slots after a failure.

<!-- tc: pending because the remaining glossary entries retain their existing conversion boundary -->

**Client**: A program that reaches the **Machine server** over its transport
with a capability of its own: ModalAnyware through its Machine client module,
a third-party application, a script or an LLM agent.

**Capability**: Authority granted by Koine to a **client** to use approved
Koine functionality. It governs the client's access to the **Machine
server**; the server holds the OS permissions needed for **provider**
operations.

**Grant**: A persistent authorization for a **client** to exercise a set of
Koine **capabilities**. A grant remains valid across restarts until explicitly
revoked.

**Bearer credential**: An opaque secret whose possession lets a **client**
exercise one **grant**. The client stores it in Keychain or a protected file;
Koine checks the live grant on every request. Copying the secret transfers its
authority, and explicit revocation ends that authority.

**Contract version**: The name of the public GraphQL contract a Koine serves
and a **client** targets, `koine-desktop/1`, separate from Koine's release
version and from provider framework versions. It changes only for an
incompatible contract change.

**Schema digest**: `Koine.schemaDigest`, an equality token over the complete
schema one Koine serves. A **client** records the digest it was generated
against and compares it, to learn when to introspect again; it moves for changes
that do not change the **contract version**, such as a description or an
installed provider.
_Avoid_: schema version

<!-- tc: on -->

**Provider**: A native Swift **Machine server** plugin. It contributes the
GraphQL schema of an application or of the desktop, and the implementation of
its state and commands. The desktop, input and workspace providers are bundled
with Koine. The **provider framework** lets Koine upgrade providers and the server
binaries independently, where the loading policy of the host admits the
provider identity. Only a selection-aware host, such as Koine 0.2.0, can
replace a shipped provider. Koine 0.1.0 refuses an external replacement of
desktop.

<!-- tc: pending because the remaining glossary entries retain their existing conversion boundary -->

**Provider candidate**: One discovered native bundle offered for a **provider**
identity, with its physical installation origin and verification outcome. Several
candidates can name the same provider; selection admits at most one.

**Shipped provider slot**: A **provider** identity and GraphQL namespace reserved
by Koine's sealed catalogue, with a canonical composition position. An enabled
slot can be filled by its bundled or approved per-user **provider candidate**.

**Provider framework**: The shared resilient Swift binary framework defining
the types and protocols used by native **providers** and the **Machine server**.
Its public Swift contract is the binary compatibility promise for independent
provider/server upgrades.

**Resource reference**: A URI string, `koine://<provider>/<remainder>`,
returned with provider state and passed unchanged into a later query or
mutation. The engine routes by the authority; the **provider** re-resolves the
remainder on every use and reports if the resource is unavailable, retaining
no queried state. A provider's root is a reference with an empty remainder.
Opaque by contract; represented by the GraphQL `Reference` scalar and an opaque
string wrapper in client bindings. The scheme follows the project's name.
_Avoid_: handle, id, key

**Snapshot**: State returned by one on-demand provider resolution, not
automatically cached or refreshed. The inherited `items/ref/fields` payload
does not prescribe the GraphQL wire shape.

**Process incarnation**: The particular OS process a **client** captures at
interaction start, named as `{ pid, startedAt }`: the PID and the kernel's start
instant. Its lifetime ends when that process ends; a restored logical application with a new process is a different
incarnation. A PID, application name, bundle identifier or Process Manager
serial number alone does not establish this identity.

<!-- tc: on -->

**Public Accessibility boundary**: The desktop transport uses macOS AX APIs for
listing, focus attempts, **window frames** and notifications. It also uses the
private window-number lookup, for the **window-server link** alone. Koine checks
the **process incarnation** before AX work, but that check does not bind the AX
destination. AX data and effects may reach another process or window during
reuse, and notifications may be stale or misattributed. Framework AX reception
has no hard bound from Koine before it acquires memory or Mach rights. Koine
still bounds its own state and work, and it enforces grants and consent.

**Screen coordinates**: The one coordinate space of **window frames**,
**display** frames and screen points. Its unit is the point, and its origin is
the top-left corner of the primary **display**, with x to the right and y
downward.
_Avoid_: AX coordinates, Cocoa coordinates, flipped coordinates

**Display**: One active screen that macOS composes into the desktop, named by a
**resource reference**. It has a frame, a **visible frame** and a primary flag.
_Avoid_: monitor, screen (alone)

**Visible frame**: The part of a **display** without the menu bar and the Dock,
in **screen coordinates**.
_Avoid_: usable area, work area

**Window frame**: The position and size of a window in **screen coordinates**,
as Accessibility reports them. It is unknown when Koine cannot read it.
_Avoid_: bounds, which names the window server's rectangle

**Window-server link**: The association of a held window element with one entry
of the window server's on-screen list. The private window-number lookup, or a
unique match by owner and bounds, makes it. It serves **window order** and
**visibility** alone, never identity.
_Avoid_: window ID, window number identity

**Window order**: The place of a window from the front, among the listed windows
whose order is known. It comes from the **window-server link** and is unknown
without one.
_Avoid_: z-index, stacking index

**Visibility**: Whether a window is on screen in the current Space: on screen,
off screen or unknown. A window on screen can still be covered.
_Avoid_: shown, visible (alone)

**On top at a point**: The state of a window at a point with no opaque window
in front. The bounds of its entry in the window server's list contain the
point. It is unknown without a **window-server link**.
_Avoid_: visible at, unobscured

**Display focus**: The desktop control operation on a **display**. It raises the
front listed window there, activates its application and moves the pointer to
the centre of the display. It never clicks.
_Avoid_: focus screen, switch display

**Pointer nudge**: The desktop control operation that moves the pointer one
point to the right and back, with two mouse-moved events. It makes a hidden
pointer visible again. It never clicks, and it posts nothing while a pointer
button is held. The client draws the highlight ring.
_Avoid_: jiggle, wiggle, reveal (alone)

**Media key**: A system-defined key event for play/pause, next, previous,
volume up, volume down or mute. Koine posts it down and then up, as the
matching key of an Apple keyboard sends it. It has no virtual key code, so it
is no keystroke.
_Avoid_: media keystroke, media key code

**Now Playing app**: The app that macOS sends the play/pause, next and previous
**media keys** to. It holds the Now Playing role of the system, and it is often
not the front app. No public macOS interface names it.
_Avoid_: player, front app, Now Playing target

**Front app**: The app that macOS reports as active. It receives the keyboard.
Koine reads it as `NSWorkspace` reports it.
_Avoid_: frontmost app, active app, focused app

**Session keyboard state**: The modifier state that macOS keeps for the whole
login session. Real key events carry it, and any app can read it. A hold on the
**process route** does not change it. A hold on the **session route** records
its held modifiers in it until the hold ends.
_Avoid_: global modifier state, keyboard state (alone)

**Input target**: One **process incarnation** that a **client** captured under
`input:read`, named by an input **resource reference**. It is always an app.
Koine sends a **chord** to it whether or not it is the **front app**. An input
target is not a desktop reference.
_Avoid_: target app, focus target

**Chord**: One key with its modifier keys, such as Command-L, sent as one
keystroke. The modifier keys go down before the key, and they go up after it in
the reverse order.
_Avoid_: shortcut (alone), hotkey, key combination

**Hold**: One or more modifier keys that Koine keeps down in one **input
target** across several client calls. It lasts until the client ends it, or
until Koine ends it as a cancel. A hold reference names it for its later calls.
_Avoid_: latch, sticky keys, held chord

**Process route**: The route of a **hold** that sends every event into the
event stream of the **input target** with `CGEventPostToPid`. It leaves the
**session keyboard state** unchanged, and the target can be in the background.
It serves an app that follows the modifier events in its own event stream, such
as Zed.
_Avoid_: route A (for a hold), private hold

**Session route**: The route of a **hold** that posts the press and the release
of each held modifier at the HID event tap. Every **chord** of the hold still
goes into the event stream of the target. The **session keyboard state** then
holds the modifiers, so every app sees them. It serves an app that reads that
state, such as Dia, and it needs the target as the **front app**.
_Avoid_: HID route, global hold

**Cancel chord**: The **chord** that a client names when it starts a **hold**.
Koine sends it to the target before the release, to end the hold without a
commit. For Dia, it is Escape.
_Avoid_: abort key, escape chord

**Inactivity bound**: The 10 seconds after the last Start, Step or Renew of a
**hold**. When it passes, Koine ends the hold as a cancel. It covers a client
that crashes or disconnects.
_Avoid_: timeout (alone), idle limit, inactivity limit

**Grant scope**: An opaque string for the **grant** that admitted a request.
From provider framework minor 2, the host puts it in each request. A provider records
it with an interaction, so that it can end the interaction when the host
reports that the grant ended. It is not the identifier of the grant, and it
confers no authority.
_Avoid_: grant ID (for the scope), grant token

**Unconfirmed cleanup**: The end of a **hold** when Koine could not post every
event of the end, or cannot know whether it did. A held modifier can still be
down. The recovery is Escape in the target app, then a press and release of each
held modifier.
_Avoid_: failed cancel, partial rollback

**Protected target**: The Koine process, the one app that input refuses.
Input sends it no **chord**, and a **Space switch** refuses while it is the
**front app**. Every other app is a target under the capabilities.
_Avoid_: blocked app, secure app

**Mission Control desktop**: A Space that Mission Control names "Desktop N",
numbered from 1. The Space of a full-screen app is not a Mission Control
desktop. The word "desktop" alone names the desktop **provider** in this
glossary.
_Avoid_: desktop (alone), workspace

**Space switch**: The input operation that posts Control and a digit at the HID
event tap, so that macOS switches to that **Mission Control desktop**. It needs
`input:control` and `desktop:control`, and it checks the shortcut setting and
the desktops first.
_Avoid_: desktop switch, Space change

**Apple menu**: The menu of macOS whose items act on the whole Mac, such as
Sleep and Shut Down. Accessibility lists it first in the menu bar of every
app, but Koine models it apart from the menus of the app.
_Avoid_: system menu, first menu

**App menu bar**: The menus of one app, such as File and Edit, in the order of
its menu bar and without the **Apple menu**. Each menu holds **menu items**.
The menu bar item of Koine is not an app menu bar.
_Avoid_: menu bar (alone), application menu

**Menus target**: One **process incarnation** that a **client** captured under
`menus:read`, named by a menus **resource reference**. It is always an app,
and never Koine. It is not an **input target** or a desktop reference.
_Avoid_: target app, menu target

**Menu item**: One entry of a menu in the **app menu bar** or the **Apple
menu**, with its title, its states and its keyboard shortcut. A separator is a
menu item too. Its reference names the element that Koine holds for it.
_Avoid_: command, action, menu entry

**Unknown submenu**: A submenu that Accessibility lists with no items. It can
be empty, or the app can fill it only when it opens, and Koine cannot tell
which. Koine never reports it as an empty complete list.
_Avoid_: empty submenu, lazy submenu

**Press**: The menus control operation on one **menu item** that a **client**
read. Koine performs the Accessibility press action on the held element, after
a fresh check of the item and its menu. It is the menu invocation of the
requirements.
_Avoid_: click, select, choose

<!-- tc: pending because the remaining glossary entries retain their existing conversion boundary -->

**Reference withdrawal**: Permanently making a reference unavailable after
its process incarnation ends, a platform closure report or another locally established failure.
A platform report can be mistaken; withdrawal does not certify physical closure.
References never revive or get reused, even after bounded reason records are
reclaimed. Recovery issues new references under the reference lifetime rules.

**Grant/dispatch admission**: Koine's serialized live-grant and revocation
boundary.

**Additional capability requirement**: A provider field's immutable requirement
for a provider read/control **capability**, checked together with its own
authority; it adds no authority to the caller's **grant**.

**Dependency availability**: Whether an operation's required application,
handler or integration is usable, distinct from whether a selected **resource
reference** is still valid or a successful query has any results.

**Host association**: A provider's bounded, revalidated relationship between a
tool instance and its containing terminal session, not a shared **resource
reference** or an atomic snapshot across **providers**.

**Special location**: An OS-known location supplied by the **Machine server** as
a starting point for a **client**'s own filesystem search. Its value grants no
filesystem access or OS consent and is not a listing of its contents.

**Native catalogue**: A named collection of native metadata observations supplied
by a **provider**, with explicit discovery availability and completeness. In v1
it supplies category-specific application and runtime System Settings choices;
**clients** own name filtering and ranking. Source observation completeness is
separate from category completeness and internal native health.

**Application population**: The complete bounded source observations staged by
one application **native catalogue** job, including raw repeated URL slots,
distinct spellings, identifier groups and per-copy choices. A population-wide
owned-budget/deadline overflow invalidates publication instead of returning an
arbitrary source-order sample. Qualification on a finite populous subject remains
distinct from all-disk completeness.

**Application presentation facts**: Explicit optional bundle agent/background
declarations and observed running activation policies associated with checked
copy identity. They support client filtering; they do not define a universal
user-facing-app predicate or justify discarding unknown/helper choices.

**Catalogue preparation**: An explicit control-authorized operation that launches
a stopped System Settings target in the background and publishes only process
readiness. It grants no read authority and never performs catalogue discovery,
activation, reveal or Automation setup.

**Settings selection**: Exact opaque pane ID and optional anchor name supplied
by the app's runtime scripting interface and re-resolved for explicit reveal.
It is neither a filesystem path, arbitrary URL, executable script nor a resource
reference; query observation does not pin a later target.

**Settings quiescence**: Equality of two complete, ID-associated pane/name/anchor
response maps separated by a bounded interval. It detects observed changes;
it is no certificate of lazy extension initialization or catalogue completeness.
Process RUNNING is separate. Current Settings reads keep observation completeness
UNKNOWN, positive choices PARTIAL and unestablished empty anchors null. Finite
cold/warm qualification proves only its declared subject's useful observations.
Confirmation timeout can retain uncontradicted complete-first-map positives with
TIME_LIMIT/UNKNOWN; no incomplete prefix becomes a complete map. Lazy
no-such-object also proves no absence at a selected reveal pre-check.

**Diagnostic saturation**: Exhaustion of a native catalogue's bounded detail
records, reported with DIAGNOSTIC_LIMIT. It omits guidance, never valid choices;
fixed source summaries retain the underlying coverage/error outcomes. It does
not by itself set resultsTruncated or certify completeness.

**Automation setup**: An explicit human action in Koine’s local explaining UI
through a private local-console seam, never a GraphQL/bearer operation. Its OS
authorization request is preflighted for a
fixed System Settings read or reveal event only where the qualified host posture
needs it. OS Automation consent covers the Koine-host/System Settings pair,
not one event; all trusted providers share that process permission.
It grants no Koine capability; a late OS answer can outlive the caller's wait.
Ordinary native reads, preparation and reveal never request it implicitly.

**Discovery coverage**: The stated availability and completeness of observations
from a **native catalogue**'s declared sources. A successful response or an empty
list alone does not establish an exhaustive inventory.

**Prompt risk**: A known possibility that an inspection would request OS consent,
causing Koine to decline it under its read policy. It establishes neither missing
consent nor a healthy empty discovery result.

**Observed location**: A filesystem location supplied as native metadata or found
by a **client**. It grants no access and pins no occupant; a later Koine action
resolves the location under its own contract. A representable value is no
actionability guarantee.

**Location resolution**: Koine's own component-by-component walk of a literal
absolute path from held, search-only directory handles, following links with
the kernel's semantics. It alone establishes that a location is absent, and it
yields the object's device and inode and its literal, link-expanded and resolved
spellings ([decision](docs/adr/filesystem-access-is-descriptor-relative.md)).
_Avoid_: realpath check, path inspection (for the whole-path calls it replaced)

**Application hand-off limit**: The `PATH_MAX` buffer size (1,024 bytes including
the NUL, so a pathname of at most 1,023 bytes) that bounds the whole pathnames
macOS opener, registration, type and handler services take; k134 measured the
exact boundary at submission. In v1 an action refuses an extant location whose
spelling is 1,024 bytes or more, not counting the NUL, with `failed`, before
asking any application
([boundary](docs/specs/workspace-launch-and-open.md#long-location-action-boundary)).
_Avoid_: overlength path, path too long (as an absence or input error)

**Application installation identity**: Established native bundle-directory
identity distinguishing application copies, including copies with the same bundle
identifier. It is neither a **process incarnation** nor a query-long pinned
identity; a later action revalidates its selected installation.

**Native application fact**: A checked native metadata or registration
observation. It does not certify internal platform health; failure or stale
service state can make it incorrect. Nil, malformed, incomplete or conflicting
observations do not establish negative facts. Known incorrect witnesses still
fail acceptance.

**Indexed application metadata**: The fixed path/type-tree/identifier/name tuple
from an actual item of the admitted application query. It can supply reported
facts at resolved bundle roots of at least 1,024 UTF-8 bytes, while lookup-only resolution
establishes a present directory's identity. It does not bind a cached index record
to that inode or prove current bundle contents; public metadataSource INDEXED_ITEM
retains UNKNOWN installation state and null bundle flags. Native long-source
qualification remains separate from disk construction and action refusal.

<!-- tc: on -->

**Explicit application metadata reader**: The ordinary BUNDLE_RESOURCE episode. It makes a checked root resource-type observation at 1,023 UTF-8 bytes or fewer. It then follows a closed plan of fixed files and direct localisations through held directories. It has no foreign Bundle or resource lookup and no reconstructed descendant whole-path call. Typed facts, provenance, native races and qualification limits remain explicit.

Its selected platform, plain information, strings and loctable semantics use regular files of 131,072 bytes. A refusal affects only the fact that it concerns. The useful finite certificate remains unestablished. The scoped conservative candidate exceeds its gate, and the full native operands and final wire stay conditional. The grouped linked-slab refinement still fails its controlled enclosure.

The [selected qualification order](docs/adr/application-metadata-qualification-precedes-analytic-fit.md) permits guarded private qualification before analytic useful fit. It requires complete design, whole-producer review and earned integration first. Advertisement and consumption remain held until four things qualify: full useful native operands, actual complete responses, required witnesses and independent serviceability. Required subjects that failed, were refused, are unknown or are missing keep the affected work live. A checked pathname and file plan alone is no useful-reader closure.

These holds cover this reader only. The index-backed catalogue of Koine 0.4.0 reads no bundle file, so no reader hold applies to it.

<!-- tc: pending because this glossary has hundreds of findings; an entry converts when an edit touches it -->

**Private application qualification**: The
[guarded construction](docs/specs/application-metadata-private-qualification.md)
composes source/reader/real-publication work with pre-call work, failure-envelope
and raw-cleanup reservations and true-return ownership. The design is complete
for whole review; implementation eligibility also requires whole-producer and
applicable downstream reviews/integrations and existing qualification placement.
Prerequisite design and qualification planning may use the reviewed design before
useful qualification; production advertisement and ordinary consumption remain
held until that qualification and independent obligations pass. A design bit or
pure control is no native evidence. Private eligibility also requires the reviewed
independent metadata-shape subject; cardinality alone cannot qualify usefulness. The
[canonical joint evidence boundary](docs/verification/application-population-metadata-shape.md)
owns the saved evidence inventory, reference/evidence decision and packet-integrity limits.
Its [complete reference-admission design](docs/verification/application-reference-evidence.md#whole-producer-obligation-comparison)
separates immutable issuance authority, independently accepted current corrections,
original evidence and verified derivatives. Actual contact/read/native-call proofs and
one-time provisioning remain unavailable; design closure supplies no finite subject.
The [review integration](docs/verification/application-reference-evidence.md#review-integration-and-required-decisions)
records Antony's accepted bounded contact evidence, closed pre-lookup rule and explicit
incomplete-evidence outcome, plus exact canonical status relocation. The
[obligation comparison](docs/verification/application-population-metadata-shape.md#line-by-line-original-obligation-comparison)
names those amendments; all other requirements remain. Full service/proxy/initial-right/
mapping coverage stays unknown, never no-contact proof. The bounded B1–B8 evidence and T1–T7/A1–A3 pre-lookup contracts separate
accepted unknown contact gaps from required native/identity/entry/control/freeze blockers.
The [chartered acceptance route](docs/verification/application-reference-evidence.md#chartered-independent-acceptance)
separates inspection-only review from Antony's own semantic acceptance/registration act,
using independently authored controls and an independent original-result executor. The
runner/producer/repairer cannot judge their own programme results; the distinct instrument
closer remains separate. K328 finds the k323 proposal incomplete; k330 decisions and complete k331/k332
replacement/review/every earned integration precede construction.
[Independent LIVE release](docs/verification/application-reference-evidence.md#independent-live-release-and-role-selection)
keeps provisioning/requalification disarmed through accepted audit and distinct instrument
close; only the commissioned supervisor originates one k245 LIVE invocation. Receipt/proof/
release possession and copied review/run/commit supply no role authority. The [enduring-input partition](docs/verification/application-reference-evidence.md#enduring-inputs-and-phase-specific-reports)
keeps changing observations in a separate unconsumed report; actual input changes still
disarm and requalify. The [practical admission design](docs/verification/application-reference-input-partition.md#coherent-k320-replacement)
is k320's historical proposal under actual k319, reviewed as defective by k321. The
[review integration](docs/verification/application-reference-input-partition.md#k321-integration-and-required-replacement)
records k322's historical publication/successor/composed-Safari/About/stream-holder
repair placement in k323. K328's current integration places k330/k331/k332 and every
earned integration before k269 construction planning. The
[historical k320 boundary](docs/verification/application-reference-input-partition.md#coherent-k320-replacement)
records the complete original-duty comparison and precise missing work. Independent
SCRATCH bootstrap/initializer-validator/close-publisher originals precede CP01 acceptance;
CP01-ROOT authorizes one initialization and CP02 accepts actual outputs. Every CP02–CP05
starts with independently anchored entry/engine/display/runtime/read continuity. Distinct
close uses its accepted close-only channel after CP03 and before CP04. An independent comparison/display tool with a short
inspectable bootstrap entry computes equality/audit/basis; Antony judges meaning in five
named own-terminal checkpoints outside agent harnesses. Original author/executor/producer/
repairer/runner exclusions, separate initializer/staged-final validator and distinct
instrument close remain. Final Q precedes CP03 acceptance/audit, distinct close precedes
CP04 eligible basis, and CP05 accepts exact entry then freshly appoints coexisting
supervisor/checker/acquirer through true return. Terminal metadata is cooperative context,
not human authentication. Durable disarm precedes changes/Q; records/images appoint nobody.
Finite System framework/version/helper/nested and Preboot cryptex productions retain
separate link/ancestor entries and the two exact checked held-root/immediate-prefix exceptions.
The [composed Safari rule](docs/verification/application-reference-evidence.md#composed-safari-walk-and-q01-specimens)
scopes each exception to its own operand, evaluates the admitted nested cryptex link,
then resumes the saved app suffix with two expansions against the shared 32 budget.
Every other outside step refuses. K328 finds k323 incomplete; k330 decisions and complete k331/k332 repair/review/every
earned integration remains before k269. Historical syntax proves no current link/TCC/presence
fact. Complete H/R exceptions with E default replace
individual fragments/report-driven refresh. Whole actual consumed-byte/original/basis/
read/phase/absence and retained original R duties remain; required missing actual identities
stay null with exact work before consumers. K295's required build/peer/terminal originals
remain Q/P work; source-child facts first belong to A. A required refusal stays incomplete,
never useful loss, finite-subject credit or private eligibility; both holds remain.

The [k328 integration and required replacement](docs/verification/application-reference-input-partition.md#k328-integration-and-required-replacement)
records every grounded finding against k323 at f4d399f3caa2. K330 records Antony's
approval of proven never-dispatched/no-provisioning bootstrap recovery and human-only
About host/session labels with explicit shared-OS/cooperative provenance limits.
Days/reboot/logout alone do not invalidate Q06 or force CP01; required changed-basis
requalification and every current per-invocation fact remain. No extra initialization,
attempt, checkpoint or observation authority follows. Complete k331, mandatory whole review
k332 and every earned integration precede k269. CP01 publisher wording and the glossary
are repaired; k333 specifies the pre-tool selection/holder/fd path and k337 the first
publisher-terminal original. K341 specifies the complete last-writer/terminal/trust publication design under k334;
the [hosted recovery design](docs/verification/application-reference-evidence.md#hosted-failed-tail-recovery)
places exact repeated-checkpoint dispositions and the finite carrier prefix. K336's
provenance/current-surface reconciliation, whole original-duty/failure-DAG concordance
and k348's bracketed inter-checkpoint entry are closed; k344 freezes the new whole
[checkpoint-recovery membership](docs/verification/reference-checkpoint-recovery-membership.json)
and closes k331. Mandatory whole review k332 and every earned integration precede k269;
no closure grants construction eligibility. The
[final-writer dependency boundary](docs/verification/application-reference-input-partition.md#final-transcript-writer-dependency-boundary)
identifies why a finite publication set cannot retain its own final writer's later
acknowledgment/return without an explicit stopping boundary. Antony accepted the
[finite publication terminal-evidence boundary](docs/verification/application-population-metadata-shape.md#finite-publication-terminal-evidence-boundary)
in k340: earlier writers retain durable originals through a designated final recorder;
an independently accepted nonpublishing outer receiver observes its final acknowledgment/
frames/EOF/reap using existing channel/wait mechanics. Those last terminal observations
have no further durable original, and the receiver's own return ends at the source/OS/
cooperative trust limit. Receiver loss can leave an unprovable tail despite complete-
looking files; later content equality proves no past terminal event. Unknown tail proves
neither completion nor no dispatch/provisioning and restores no authority. The [complete publication design](docs/verification/application-reference-evidence.md#complete-publication-and-terminal-join)
fixes exact earlier terminal originals, final recorder/receiver roles, repeatable trust
records and failure controls. Hosted recovery fixes every first consumer and unavailable
boundary; whole replacement/review remains required before use. Every other required
fact remains blocking; no accepted contact unknown or usable partial route follows. The
[integration-only documentary candidate](docs/verification/reference-practical-admission-integration-membership.json)
records k329's saved boundary and unresolved duties. K350's
[open-bracket membership](docs/verification/reference-open-bracket-selection-membership.json)
was frozen after it specified selection within an open bracket. Whole review k351 found four
defects; k352's integration repairs three and freezes the
[integration membership](docs/verification/reference-open-bracket-selection-integration-membership.json),
now the current documentary identity set. Batch association for pre-intent and disposition
writes is an owned gap of design k353 and whole review k354, both before k269. K350's, k344's
and k349's memberships and k323's are historical. No accepted
construction input, original, control, authority, qualification or finite subject follows.
Normative/actually consumed edits disarm and require affected requalification. K244/k242
stay live, pass unused and all useful/generated/supported-VM/native/private/product duties remain.

The application spec owns its transition protocol. Terminal guard evaluation is
pre-reserved; failed cleanup prevents successful publication. Instrumented receipts
qualify their image, with reviewed matched ordinary/disabled/enabled correspondence
and independent ordinary-image outcomes required for release.

**Reference Checkpoint Prelude**: The independently supplied read-only original trusted
directly by the inspected finite source/OS method before candidate tools. It selects
the current complete validated anchor through exact predecessor-bound reads, compares
the actual holder executable before launch and retains the selection/freeze inputs.
It creates no authority, acceptance or initialization. Between checkpoints its execution
is bracketed rather than directly trusted (**Reference inter-checkpoint entry**). Its actual originals, required
identity/read/runtime evidence and controls remain unacquired; k331's closed whole replacement
still needs k332 review/every earned integration before construction.

**Reference Stream Holder**: The independently authored and reviewed retained original
whose executing copy the **Reference Checkpoint Prelude** compares before launch. It
opens only the fixed no-follow original/copy plan, checks identities, supplies serial
read-only descriptor pairs to the short entry and retains originals through true return.
The [continuity contract](docs/verification/application-reference-evidence.md#holder-execution-and-closed-descriptor-handoff)
fixes fd roles, offsets, generations and closure. A held file comparison is no atomic
executing-image proof; required independent correspondence still blocks its consumer.

**Reference Bootstrap Publisher**: The separately accepted bootstrap-only publisher
of CP01's earlier direct trust acts and supplied originals, under ROOT's same-invocation
authorization. It makes no semantic acceptance decision and grants no LIVE, receipt,
close or appointment authority. Antony's trust registrar has no implied bootstrap capability.

**Reference Publication Validator**: The separately owned factual validator that
checks completed earlier bootstrap publication. It may also perform accepted ancestry
and staged/final receipt checks where the ownership exclusions hold; it cannot accept
its own results, produce the receipt or exercise human trust authority.

**Reference Launcher Recorder**: The accepted foreground launcher's separately accepted
transcript-only role for original received peer frames and directly observed terminal
facts. Its publisher-terminal original precedes separate factual validation; it grants
no bootstrap, receipt, human acceptance, close, eligibility or appointment authority.

**Reference launcher observation generation**: One predecessor-bound `launcher-events/n`
slot for exact earlier launcher observations and their original publication provenance.
A record alone supplies no finalized terminal chain, successful initialization or
never-dispatched proof; independent validation and every required later original remain
separate predecessors of use.

**Reference final transcript endpoint**: The selected finite evidence limit for each
completed publication invocation. All earlier writers' durable originals reach a final
recorder; its independent nonpublishing outer receiver observes the final terminal tail
under existing channel/wait mechanics without a further durable original. The receiver's
own return stops at the explicit source/OS/cooperative limit. Loss may leave an unprovable
tail, even with intact saved content. This boundary grants no completion, no-dispatch/
no-provisioning proof, restored authority or waiver of any other required evidence.

**Reference Final Recorder**: The separately accepted transcript-only parent of the
launcher recorder. It writes the exact publication-events intent and final record only
after earlier peer/launcher facts occur. Its later final frame/EOF/reap belongs solely
to the nonpublishing outer receiver's observations under the selected endpoint.

**Reference Outer Receiver**: The independently accepted nonpublishing foreground parent
of the final recorder. It observes that child's final frame/EOF/reap through existing
permitted channels/waits. Those observations and its own return have no further durable
original; later retained content proves no omitted terminal event or restored authority.

**Reference trust generation**: One predecessor-bound trust-events slot for exactly one
closed ready trust act or supplied factual original, including CP02 receipt acceptance
and current trust.continuity. Its frozen bytes, later writer acknowledgment and terminal
originals remain distinct. Direct failure-disposition acceptance is at the failed slot,
without requiring a prior trust event to accept itself.

**Reference anchor generation**: One immutable predecessor-bound `anchors/n` slot
for a proposed independent trust-original set and its CP01 binding. Use requires
completed publication, separate validation and acceptance; a partial/unaccepted tail
forbids fallback to an older anchor.

**Reference validation generation**: One immutable predecessor-bound `validation-events/n`
slot for exactly one permitted factual bootstrap-publication, staged-receipt or final-
receipt validation kind. It does not replace issuance or authorize initialization.

**Reference close generation**: One immutable predecessor-bound `closes/n` slot for
the distinct closer's acknowledged original-obligation close on the exact current
anchor/revision/disarm/CP03 basis, outside sealed revisions. An old close cannot answer
a new qualification or partial successor.

**Reference failure disposition**: Independently accepted immutable failed-tail
evidence preserving original extents, unknowns and unperformed work. It leaves DISARMED,
certifies no failed record's success and restores no permit. The
[hosted recovery contract](docs/verification/application-reference-evidence.md#hosted-failed-tail-recovery)
places its ready act before successor in an affected repeated checkpoint. Failed
disposition publication retains its exact unavailable boundary, without recursive repair.

**Reference recovery context**: A freshly source-trusted prelude's independent check of
an intact anchor while other exact failed tails block ordinary use. It permits only the
named hosted recovery comparison. Source/anchor/bootstrap-validation loss instead requires
repeated CP01 SOURCE/ARTIFACTS with newly ready independent originals; no old-anchor fallback.

**Reference inter-checkpoint entry**: The selected bracketed trust entry for the three
publications written outside CP01–CP05: disarm maintenance, distinct close and receipt
revalidation. The operator runs the source/OS method's mechanical identity checks without
a trust judgment, then the same prelude gate with an anchored writer. The outputs stay
provisional until the next checkpoint's source-rooted prelude verifies the root unchanged
across the bracket. Several batches may share one **Reference open bracket**. An
accidental wrong executable between checkpoints is caught only afterwards, at a liveness
cost; a deliberate forging same-UID run stays the cooperative limit. Neither yields
consumption, eligibility or LIVE. The
[entry contract](docs/verification/application-reference-evidence.md#inter-checkpoint-publication-entry)
owns its mechanics.

**Reference open bracket**: The inter-checkpoint batches written after the **bracket
base**, the latest checkpoint batch on the shared publication-events chain. Between
checkpoints each is `BRACKET_OPEN`: a structural status that admits it only as a chain
predecessor or a disarm basis, never as a trust input. The next checkpoint verifies them in
order; the first failure and every later batch form one cut with one host. The
[open-bracket rule](docs/verification/application-reference-evidence.md#selection-within-an-open-bracket)
owns the admission table, order and hosting.
_Avoid_: same-chain bracket, per-kind bracket

**Reference bracket record**: The fields of a checkpoint batch's publication.intent that
keep that visit's E1 source-root identities and the classification of every batch it
closed. It exists at every visit that writes anything; a visit that writes nothing leaves
the bracket open. cp01.source and trust.continuity hold copies, never the base.

**Reference carrier-recovery prefix**: The exact accepted finite ordering exception for
listed existing-slot dispositions before a damaged transcript carrier's intent. Actual
writer/comparison/terminal originals stay in bounded memory, then immediate carrier
successors retain them before external use. Its own publication loss stops; no new store,
recursive prefix, restored permit or waived earlier original follows.

**Reference ROOT purpose**: `INITIALIZE_ONCE` authorizes only the named one-time
initialization from independently established never-initialized state in the live ROOT
continuation, including fresh bootstrap recovery only on independent original proof of
no initializer dispatch and no permission-subject provisioning. `REANCHOR_ONLY` authorizes
a successor anchor and affected validation/qualification suffix without initialization;
existing, partial, uncertain, dispatched or consumed permission remains unavailable for
initialization without new explicit authority.

**Reference About provenance**: Host is the machine Antony identifies manually and
session is his label for an About observation's work context, with each label's exact
meaning and human source recorded. Compare permitted product/build originals with the
two named raw sysctl buffers and qualified configuration. Days/reboot/logout/label changes
alone do not invalidate Q06 or force CP01. These are human provenance, not independently
matchable terminal/login/boot identities or proof that host substitution is absent.
Actual changed required basis/authority/correspondence still disarms and repeats the
affected suffix; current direct-terminal/peer/image/channel facts remain required.

**Reference operation stage**: Q is earlier instrument qualification; P is fresh
invocation-specific validation before intent/consumption; A is evidence first obtained
inside the single authorized attempt. A successful target sample is no Q prerequisite.
Missing, failed or stale required Q/P evidence blocks its own stage.

**Reference evidence credit**: E credits the actual performed call with original
operands/results and image identity; M credits an independently checked logical-to-scratch
mapping; U records unavailable evidence. Credit is separate from Q/P/A stage and grants
no authority. M cannot replace a required actual-call fact, and accepted contact unknowns
cannot excuse a failed required control. These E/M/U values differ from the historical
statement inventory's enduring/historical/reporting classifications.

**Application explicit-work admission**: The application job's cumulative
20 MiB controlled raw requested/write gross and explicit-operation ledger under
the [accounting decision](docs/adr/application-metadata-accounting-covers-explicit-work.md).
Reuse/disposal refund nothing. Internal platform/Swift/compiler costs are excluded,
not known zero; unknown explicit operands are never excluded. Real public-value
publication remains provider-owned. This promises no total heap, hidden-copy gross,
runtime-attempt, RSS or peak bound and no useful finite fit by itself.

**Native serviceability evidence**: Applicable owned events paired with
independent listener, grant-store and authorized-action outcomes for a finite
declared subject. It is empirical evidence; opaque acquisitions, peaks and
internal health remain unproved.

## Example dialogue

**Developer:** Is the desktop provider part of the Machine package?

**Domain expert:** No. It uses the package's contracts to contribute desktop
state and commands to the Machine abstraction, and the server hosts it as a
plugin.

**Developer:** Where does a client's window reference come from, and can it
read it?

**Domain expert:** From a result the desktop provider returned, as a URI
string. Pass it back unchanged; what its remainder means is the provider's.

**Developer:** My client found a 1,500-byte location and Koine opening it came back
`failed`. Has the file gone?

**Domain expert:** No. Location resolution found it; a missing one would be
`PATH_NOT_FOUND`. It failed at the application hand-off limit: in v1 macOS
cannot be handed that spelling, so Koine asked no application. Keep the result
visible and let the user copy it.
