# Koine

A koine is the common language that forms where many dialects meet. Koine is
the Machine server: a standalone application for discovering, querying and
commanding the desktop and applications through a fully introspectable
GraphQL API. Local clients connect over loopback HTTP, with capabilities that
Koine grants.

Koine is one resident macOS application for each user. It holds the OS
permissions. It contains the server, its providers and a native settings window
behind a menu bar item.

A local client finds Koine through an endpoint descriptor, and it presents a
bearer credential that a live grant backs. Then it uses the GraphQL API. For
example, it resolves a running application and lists its windows, those that
Koine saw on other Spaces included. Then it focuses exactly the window that it
chose. A grant lasts until someone revokes it. Koine refuses a revoked
credential on its next request, on a keep-alive connection or not.

A client gets a grant in one of two ways. The user creates it in the settings
window. Or the client requests one and the user approves it there, with no
credential typed, pasted or shown. Koine serves management through the same
GraphQL API, under the `koine:manage` capability. Management covers grants,
requests, provider status and permission status.

Providers are native Swift extensions that contribute to the GraphQL schema. A
shared resilient Swift framework lets Koine upgrade compatible providers and the
server independently, where the loading policy of the host admits the identity.
The published Swift contract of the framework is the stable binary interface.
Koine needs no TypeScript hosting layer. The desktop, input and workspace
providers are bundled.

The desktop provider reads applications and windows, and it focuses a window.

Koine 0.5.0 adds window layout. A client with `desktop:read` calls `desktopWindows` to list the windows of every application with a Dock icon on the current Space. Each row has the frame of the window, its place in the front-to-back order and its visibility. The client calls `desktopWindowOnTop` to ask whether a window is on top at a screen point. It calls `desktopDisplays` to list the displays, each with a full frame and a visible frame.

A client with `desktop:control` calls `desktopSetWindowFrame` to move and resize one window. It calls `desktopFocusDisplay` to raise the front window on a display and move the pointer to the centre of that display. Koine never clicks. Every frame uses screen coordinates, and the client computes every layout. The [client guide](docs/client-guide.md#arranging-windows) describes all five operations.

One VM run accepts them on one display, and the notarised 0.5.0 bundle passed it too ([record](docs/verification/desktop-window-layout-vm.md)). In the compatibility pairs, the released 0.4.1 host refuses desktop 1.0.1 ([record](docs/verification/desktop-window-layout-compatibility.md)).

Koine 0.6.0 adds pointer and media. A client with `desktop:read` calls `desktopPointer` to read the pointer position in screen coordinates. A client with `desktop:control` calls `desktopNudgePointer` to move the pointer one point to the right and back, so that a hidden pointer becomes visible again. The nudge never clicks, and it posts nothing while a pointer button is held.

A client with `desktop:control` also calls `desktopPostMediaKey` to post one of six media keys: play/pause, next, previous, volume up, volume down and mute. macOS sends play/pause, next and previous to the Now Playing app, and the other three change the output volume. The receipt names the posted key, but it says nothing about the player.

The client draws its own highlight ring. The [client guide](docs/client-guide.md#revealing-the-pointer) describes the two pointer operations, and its [media key section](docs/client-guide.md#posting-media-keys) describes the keys.

One VM run accepts pointer and media with Music as the player, and the notarised 0.6.0 bundle passed it too ([record](docs/verification/desktop-pointer-media-vm.md)). In the compatibility pairs, the released 0.5.0 host refuses desktop 1.0.2 ([record](docs/verification/desktop-pointer-media-compatibility.md)).

The workspace provider launches and activates applications. It opens URLs, documents and folders, and it reveals paths in Finder. Each of those actions needs `workspace:control` and `desktop:control`. 

The provider also serves two reads. A client with `workspace:read` calls `workspaceSpecialLocations` to get the special locations that macOS names for the account of Koine, such as the home, Documents and Applications folders. The query reads values only. It lists no folder, opens no file and grants no access to a location it returns.

The client calls `workspaceApplications` to list the applications that Spotlight has indexed on this Mac's disks, on mounted network volumes and in a remote home folder. Each choice has a path, a name and a bundle identifier. The result says whether it is complete, empty, unknown or failed. The query registers, resolves and launches nothing. The [client guide](docs/client-guide.md#searching-for-applications-and-files) describes both.

Koine 0.7.0 adds app input, its first input provider. A client with `input:read` calls `inputFrontTarget` to capture the front app as a target, or `inputTarget` to capture an app process that it names. A target gives the name and the bundle identifier of the app, and a reference. A client with `input:control` calls `inputSendKeystroke` to send one chord, such as Command-L, to that target. The app can be in front or in the background, and Koine never brings it to the front.

Koine posts the chord into the event stream of the target process, so no other app receives it. A chord to a terminal can type and run commands, and a chord can answer a consent or security prompt of macOS. So the Settings window states this reach before a person grants `input:control`. Koine refuses only itself as a target. The [client guide](docs/client-guide.md#sending-chords-to-apps) describes target capture and chords.

A client with `input:control` and `desktop:control` calls `inputSwitchSpace` to switch to Mission Control desktop 1 to 9. Koine posts Control and the digit at the HID event tap, so that macOS catches the shortcut "Switch to Desktop N". First it checks that the shortcut is on with Control and the digit, and that the desktop exists. It refuses while Koine is the front app. The keyboard tap of a client sees these events, so a client that holds keys back in its own mode must pass them. The [client guide](docs/client-guide.md#switching-spaces) describes the switch and its limits.

One VM run accepts app input with every configured row of Finder and Safari and one row each of Zed, Zotero and Obsidian. The notarised 0.7.0 bundle passed it too ([record](docs/verification/app-input-vm.md)). In the compatibility pairs, the released 0.6.0 host refuses input 1.0.0 ([record](docs/verification/app-input-compatibility.md)).

Koine 0.8.0 adds the app menu bar, its first menus provider. A client with `menus:read` calls `menusFrontTarget` or `menusTarget` to capture an app, as app input does. Then it calls `menusAppMenuBar` to read the menus of that app, or `menusAppleMenu` to read the Apple menu in a read of its own. The app can be in front or in the background.

A read returns every item of each menu at once, as one flat list with a depth for each item. Each item gives its title, whether it is a separator, enabled or ticked, its keyboard shortcut and whether it has a submenu.

A read never opens a menu, brings the app to the front or sends a key. So Koine reports a submenu that Accessibility lists with no items as `UNKNOWN`, never as empty. Item titles can name open windows, recent documents and visited web pages, and the Settings window states this reach before a person grants `menus:read`. Koine refuses only itself as a target. The [client guide](docs/client-guide.md#reading-app-menus) describes capture and the two reads.

A client with `menus:control` calls `menusPressItem` to press one item that a read of the app menu bar listed. A client with `menus:control` and `desktop:control` calls `menusPressAppleMenuItem` to press one item of the Apple menu, such as About This Mac. Before a press, Koine reads the item and its menu again. It presses only while the menu lists the item, the app enables it, and every title and shortcut of the menu stays the same. Otherwise the outcome says why Koine pressed nothing, such as `CHANGED` or `DISABLED`.

A press sends no keystroke, and Koine never brings the app to the front. An app in the background disables many window items, so a client focuses a window of the app first, with `desktopFocusWindow`. The app acts as if the user chose the item, destructive items included. The Settings window states this reach before a person grants `menus:control`. The [client guide](docs/client-guide.md#pressing-menu-items) describes the two presses and their outcomes.

One VM run accepts the app menu bar. It reads six apps and the Apple menu, and it presses items in three apps and the Apple menu. The notarised 0.8.0 bundle passed it too ([record](docs/verification/app-menus-acceptance-vm.md)). In the compatibility pairs, the released 0.7.0 host refuses menus 1.0.0 ([record](docs/verification/app-menus-compatibility.md)).

Koine 0.9.0 adds holds to app input, with input 1.1.0. A client with `input:control` calls `inputStartHold` to hold modifier keys down in a captured app across several calls, as Dia's list of recent tabs needs. Then it calls `inputStepHold` for each chord of the walk, `inputRenewHold` while its user reads, and `inputConfirmHold` or `inputCancelHold` to end the hold.

Every chord of a hold goes into the event stream of the target. On the process route, the held modifiers go there too. On the session route, Koine posts them at the HID event tap, so every app sees them as down until the hold ends. A session hold needs the target in front, and Koine never brings it to the front.

Koine ends a hold as a cancel when another app comes to the front, or after 10 seconds with no call. It also ends a hold when a person revokes the grant, and when Koine quits. The Settings window states the reach of a hold before a person grants `input:control`, and input 1.1.0 requires the host feature `input-disclosures-v1`. The [client guide](docs/client-guide.md#holding-modifier-keys) describes the routes, the ends and the recovery after a crash.

One VM run accepts holds in Zed on both routes, with each end that Koine chooses. The notarised 0.9.0 bundle passed it too ([record](docs/verification/held-interactions-vm.md)). A scheduled test on Antony's Mac accepts the walk in Dia on the session route ([record](docs/verification/held-interactions-host.md)). In the compatibility pairs, the released 0.8.0 host refuses input 1.1.0 ([record](docs/verification/held-interactions-compatibility.md)).

Koine 0.4.0 implements the
[selection of independently updated first-party providers](docs/specs/machine.md#first-party-provider-selection)
of the workflow extension. At startup, it chooses one compatible bundle for each
provider identity. Each bundle comes with Koine, or one user approved it.
Koine recorded the acceptance of this selection before 0.3.0. That acceptance is
established, except for the parts that need the certificate of a second
Developer ID team.

Apple notarised Koine 0.9.0. Its six release checks passed in VMs on Apple
Silicon that enforce Gatekeeper
([record](docs/verification/held-interactions-vm.md#release-checks-on-the-notarised-bundle)).
Four ran on macOS 27.2.1, and the held interactions check ran on macOS 27.0.1.
The menu-bar check ran in a clone of the golden macOS 27 image. The checks of
0.4.0 passed on macOS 27.0.1.

The one supported platform is macOS 26. The runs on macOS 26.5 rest on 0.3.0, and no later run repeated them. The
"Acceptance status" section of the spec lists what is established, with its
evidence, and what is still open.

<!-- tc: depart synonym-rotation because "start instant" is the glossary term for the kernel record of a process start, and "launch" names the workspace action -->
A client names a process by its PID and its kernel start instant. Koine uses
[public macOS Accessibility](docs/specs/machine.md#native-targeting-discussion)
to read and act on windows. So it accepts the data or the effects of a wrong
target during process or window reuse. It also accepts stale notifications and
the mistaken withdrawal of a reference. For window order and visibility alone,
Koine also uses Modaliser's private window-number lookup. Koine does not
discover applications that are not running, and it provides no LLM skill set.

- [Writing a client](docs/client-guide.md): the contract version, how a client
  checks it, and what a client needs from each part of the contract
- [Desktop contract](docs/specs/machine.md): GraphQL, native providers,
  grants, service availability, acceptance status
- [Configured workflow requirements](docs/requirements/modaliser-workflows.md):
  agreed requirements for planned provider extensions and application-menu access
- GraphQL schema: [extension host](docs/design/desktop-schema-extension-host.graphql),
  [original](docs/design/desktop-schema.graphql) and the [profiles](docs/design/profiles/)
- Client operations: [desktop operations](docs/design/desktop-operations.graphql)
- Decisions:
  - [references as URIs](docs/adr/machine-references-as-uris.md)
  - [the server and native providers](docs/adr/koine-server-and-native-providers.md)
  - [first-party update selection](docs/adr/first-party-provider-selection.md)
  - [the resilient provider framework](docs/adr/resilient-provider-framework.md)
  - [bearer grants and live revocation](docs/adr/bearer-grants-and-live-revocation.md)
  - [window identity](docs/adr/desktop-window-identity-is-a-held-element.md)
  - [open-source release and distribution](docs/adr/open-source-release-and-distribution.md)
- Evidence: [docs/verification](docs/verification/)
- Shared terms: [CONTEXT.md](CONTEXT.md)
- Diagrams: [docs/design/architecture](docs/design/architecture/README.md)

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

## Installing

Koine requires macOS 26 or later on Apple Silicon. It is a Homebrew cask in
[Linkuistics/homebrew-taps](https://github.com/Linkuistics/homebrew-taps):

```sh
brew install --cask linkuistics/taps/koine
```

The cask installs the notarized, stapled bundle from the
[tagged release](https://github.com/Linkuistics/Koine/releases) into
`/Applications`; Gatekeeper accepts it as downloaded, with nothing stripped.
`brew uninstall --cask koine` quits and removes the application and leaves its
data; `--zap` also removes `~/Library/Application Support/Koine`, the only files
Koine writes. Neither removes the one thing macOS keeps for the application, if login launch
was on: its Background Task Management entry, which stays enabled and still
names `/Applications/Koine.app`. Koine 0.4.0 leaves no saved window state on macOS 27.0.1. The 0.3.0 runs found
none on macOS 26.5 or 27.0.1. The
install, uninstall and `--zap` were measured on clean Gatekeeper-enforcing VMs
running macOS 26.5 and 27.0.1:
[`docs/verification/homebrew-install-vm.md`](docs/verification/homebrew-install-vm.md).

## Reference evidence design

The [practical admission design](docs/verification/application-reference-input-partition.md#practical-admission-design)
is ready for mandatory whole-k315 review and every earned integration before k269
construction replanning. It repairs k312 R1–R7 under Antony's actual k314 choice; design
and documentary identities supply no qualified tool, authority or target evidence.

An independently authored/reviewed [comparison and display tool with short bootstrap entry](docs/verification/application-reference-evidence.md#independent-computation-and-short-bootstrap-entry)
computes full byte/member equality, complete required-result audit and eligible basis.
Antony makes semantic accept/refuse judgments in [five named checkpoints](docs/verification/application-reference-evidence.md#compatible-ownership-and-bounded-sequential-schedule)
in his own terminal outside agent harnesses. The separate initializer/receipt validator,
original author/executor/adjudicator exclusions and distinct instrument closing owner
remain. CP03 follows final Q; distinct close then CP04 precedes CP05's exact-entry acceptance
and fresh coexisting supervisor/checker/acquirer appointment through true return.
No image/task/receipt/proof/eligible record supplies appointment. Disarm-only maintenance
retains durable intent before changes or Q; crash/lock release/successful Q cannot re-arm.

The [closed contact/blocker map](docs/verification/application-reference-contact-boundary.md#closed-required-blockers-and-accepted-unknowns)
and [exact grammar](docs/verification/application-reference-evidence.md#closed-pre-lookup-entries-and-operation-order)
retain required Q/P evidence and scope/refusal limits. Preboot cryptex and finite System
framework/version/helper/nested shapes have separate link/ancestor entries; physical
outside-then-back expansion still refuses. Historical spellings prove no current presence,
link text, topology or TCC. Only named opaque contact gaps stay accepted unknown.

[H/R exceptions with E default](docs/verification/application-reference-evidence.md#historical-and-reporting-exceptions)
replace historical fragments and reporting-driven reconstruction. Full consumed bytes,
independent original/basis/read membership, phase/absence and original R duties remain.
Actual consumed changes disarm/requalify; unconsumed reports supply no qualification.
[Q/P/A stages](docs/verification/application-reference-packaging-runtime.md#operation-and-credit-map)
remain separate from E/M/U operation credit and documentary E/H/R interpretation.
Missing required identities/controls block their stage; source-child facts first belong to A.

K244/k242 retain actual instrument/subject duties. K245's single pass is unused; k246
keeps full generated useful/helper/alias discrimination and k247 whole-subject/family
review or exact incomplete work. Full useful breadth/additive supported-VM baseline/native
placement, private ineligibility and both product holds remain.

## Client-requested grants

A client with no credential enrols itself over the public API, and the user
decides in the settings window ("Request review" under "Resident application"
below), or a `koine:manage` client decides over GraphQL. This is how the first
management client comes to exist without a credential being typed, pasted or
shown.

1. The client generates its own 32-byte secret, keeps it, and sends
   `Mutation.koineRequestGrant` with the secret's digest (64 lower-case hex), a
   label and the capabilities it wants, each one `availableCapabilities` lists.
   It sends no `Authorization` header. Without one, Koine admits exactly this:
   an operation whose only selected root action is `koineRequestGrant`. A second
   action, an alias repeating it, `__typename` beside it or any query is HTTP
   401, as every other request without a credential is, and nothing is
   stored; so is an enrollment that fails validation, whose messages would name
   the schema. A `@skip` or `@include` condition that is not a JSON boolean
   counts as included, here and in mutation preflight. A header that names no live credential is 401 too; it is never
   retried as anonymous. The receipt is a request ID and a comparison code: eight
   random characters as `XXXX-XXXX`, independent of the digest, for the user to
   compare by eye with what the client shows.

   A client whose response was lost sends the same request again. The same
   digest with the same label and the same capability set, order and duplicates
   ignored, returns the original request ID and code and stores nothing,
   whatever has been decided since. The same digest with a different label or
   set is refused as `failed` with `extensions.reason` `enrollment-conflict`. A
   digest names one thing for ever: one that belongs to a grant, active or
   revoked, is refused with `credential-in-use`, and after a denial the client
   needs a fresh secret to ask again.
2. The client polls `Query.koineGrantRequest` with its secret as the bearer.
   While the request is pending, and after it is denied, that secret is a
   status-only principal: it reads
   its own request and nothing else. `koine`, `koineManagement`, provider fields
   `__schema`, `__type` and every mutation refuse it with the ordinary
   `permission` error, alone or beside `koineGrantRequest`, so it cannot approve itself or see another
   request.
3. A manager reads `koineManagement.requests` and calls
   `Mutation.koineApproveGrantRequest(requestId:capabilities:)` with a subset of
   what was requested. Approval goes through the same serialized authority
   boundary as revocation, and one durable commit marks the request `APPROVED`
   and inserts the grant bound to the submitted digest. An empty subset is
   valid, as it is for `koineCreateGrant`: the grant authenticates and holds
   nothing. `Mutation.koineDenyGrantRequest(requestId:)` commits `DENIED` the
   same way and returns the request. Neither changes anything when it refuses:
   a request ID that names nothing is `unavailable`; a request already decided
   is `failed` with `extensions.reason` `already-decided` and its state in
   `extensions.requestState`; a capability that was not requested is `failed`
   with `invalid-subset`. A decided request is never decided again, so a denied
   request, or one whose grant was revoked, is not resurrected. A commit that
   fails is `failed`, and the request is still pending.
4. The unchanged secret now authenticates as that grant. `koineGrantRequest`
   shows `APPROVED` with the grant's metadata, and is null under a grant no
   request produced. After a denial it shows `DENIED` with a null grant. Once
   the grant is revoked the secret is HTTP 401 for everything, this query
   included. No response carries a secret or a digest. Requests, decisions and
   the grants they produce survive a restart.

Enrollment is bounded in time and volume. The values are `RequestPolicy`'s,
beside the transport limits:

| Value | Default | What it bounds |
|---|---|---|
| `pendingRequestLifetime` | 24 hours | A request still pending is `EXPIRED`, to the requester, to `requests` and to a decision (`already-decided`). An approved grant never expires. |
| `requestStatusRetention` | 7 days | From the decision or the expiry. After it the request leaves `requests`, a decision on it is `unavailable`, and `koineGrantRequest` raises `unavailable`, under the secret and under the grant it produced alike. |
| `maximumPendingRequests` | 16 | A new request beyond it is `failed` with `pending-request-limit` and stores nothing. An identical retry is still answered; a decision or expiry frees a slot. |
| `maximumEnrollmentsPerWindow` in `enrollmentWindow` | 10 in 60 seconds | Anonymous enrollment operations, retries included. Over it: HTTP 429 with `Retry-After`. |

The spec fixes the two periods. The cap and the rate are Koine's choice for a
single-user loopback service: a legitimate client enrols once and retries a lost
response a few times, so a user installing several clients together stays well
inside both, while a misbehaving local process can put at most 16 entries in
front of the user and cannot make the store or the per-request credential scan
grow faster than 10 rows a minute. Every local process shares `127.0.0.1`, so
the rate is one budget for the server, not one per peer. It is spent only by
operations admitted as anonymous enrollment, so a client with a grant, a
status-only poll and the settings window are served while it is exhausted;
it is held in memory and a restart refills it.

Expiry is not written: `EXPIRED` is what a stored pending request is once
`submitted_at` plus the lifetime has passed, so no read or decision can see an
over-age request as pending, with or without a restart in between. Retention
never deletes the row either. The status stops being served, and the row stays
as the digest's tombstone, in the user-only store file: a denied or expired
secret can never start a request or become a manual grant, and it polls
`unavailable`, not 401. `KoineServer(dataDirectory:policy:…now:)` takes the
time source; it defaults to the wall clock, the application does not set it,
and nothing a client sends or the environment holds reaches it.

## Building and testing

Requires Swift 6.2 or later on macOS 26 or later, Apple Silicon (developed
with Swift 6.4). That floor is the supported matrix, not a lower bound Koine was
never run at: docs/verification/latency-and-support-matrix.md.

```sh
task           # build, then test (needs https://taskfile.dev)
task build     # swift build, then stage KoineProviderAPI.framework
task test      # build, stage, build the fixture provider, its variants and the bundled providers, then the suites over real loopback HTTP
task fixture   # stage the framework, build the fixture provider outside the package, sign and approve it
task fixture:variants  # build, sign and approve the bundles the native loader must refuse, and the few good ones
task fixture:selection  # build, sign and keep apart the bundles the first-party selection tests choose between
task bundled-providers  # build the desktop and workspace providers by their own build definitions, sign and approve them for the loader tests
task compat    # build and run the binary compatibility pairs; compat:build and compat:verify are its halves
task compat:baseline  # build only the pre-extension host, framework, fixtures and desktop provider, from the released v0.1.0 sources
task conformance  # three profiles of docs/design/profiles/ against the schemas and candidates their hosts serve: the released host, this tree's headless host, and the signed bundle in a VM
task conformance:headless  # only the two profiles a headless host serves; no VM
task conformance:vm  # only core + desktop + workspace, served by the signed bundle in a VM
task app       # assemble and sign .build/app/Koine.app
task app:notarize  # notarize, staple and zip it (KOINE_NOTARY_PROFILE, default koine-notary)
task app:verify  # version, signature, hardened runtime, designated requirement, stapled ticket, Gatekeeper
task check:minimum-os  # every place stating the macOS floor agrees with App/Info.plist
task version   # the one version the bundle, tag, artifact and cask take
task client    # generate, typecheck and bundle the contract-only client from the published contract
task app:vm-verify  # the installed workflow in a clean TestAnyware macOS VM
task app:vm-verify-menu-bar  # the menu bar application: no Dock icon, the item, its menu, mark and label, the settings window's launch, reopening, resizing and shortcuts, login launch and Quit, in a VM
task app:vm-verify-providers  # the signed, hardened bundle loads an approved fixture provider and refuses the others, in a VM
task app:vm-verify-desktop  # the bundled desktop provider resolves a real application, lists its windows, re-resolves references and reports absent or revoked consent, in a VM
task app:vm-verify-desktop-remembered  # a window left on another Space is REMEMBERED, revalidated on selection, and dropped when it or its application ends, in a VM
task app:vm-verify-accessibility  # the settings window's Accessibility guidance and consent request, provider and service status, and koineManagement.osPermissions following consent given and removed, in a VM
task app:vm-verify-desktop-focus  # desktopFocusWindow focuses exactly the chosen window of real applications, or reports why not and moves nothing, in a VM
task app:vm-verify-window-layout  # window layout on one display: the window and display lists, frame setting, order, display focus and the desktop disclosures, against a native witness, in a VM
task app:vm-verify-enrollment  # a guest client enrols itself, the settings window shows and decides its request, and the first manager it makes approves another over GraphQL, in a VM
task fixture:notarized  # a notarized copy of the fixture provider, for the Gatekeeper check to accept
task app:vm-verify-notarized  # quarantined first launch, attribution and quarantined providers, on a Gatekeeper-enforcing clone
task app:vm-verify-release  # release acceptance, platform half, on the notarized bundle in a Gatekeeper-enforcing clone
task app:vm-verify-grant-workflows  # release acceptance, both grant workflows, on the notarized bundle in a Gatekeeper-enforcing clone
task app:vm-verify-latency  # warm query-to-choices and selection-to-focus latency in the keyboard workflow, as a report
task app:vm-verify-contract-client  # the contract-only client's whole path against the notarized bundle, in a VM
```

Use `task test`, not a bare `swift test`: every host image links the provider
framework by its framework install name, which resolves only once the framework
is staged ("Provider framework" below), `NativeProviderTests` needs the fixture
bundle, `ProviderLoaderTests` needs its variants and `DesktopProviderTests` needs
the desktop provider's bundle. The fixtures are signed
with the identity `task app` uses (`KOINE_SIGNING_IDENTITY` overrides it), since
the loader admits only signed, approved bundles; there is no ad-hoc fallback.

The tests embed the server over a temporary data directory; they never touch
`~/Library/Application Support/Koine`.

### Schema conformance

`task conformance` is the whole-contract check, for each of three
[profiles](docs/design/profiles/), every one against the schema a host actually
serves. A profile names a design SDL and, separately from it, the exact provider
candidates the host runs, because an identical schema and digest cannot say which
binary ran:

| Profile | Design SDL | Served by |
|---|---|---|
| `core-desktop-old-host` | [`desktop-schema.graphql`](docs/design/desktop-schema.graphql), the released contract, unchanged | the **released** v0.1.0 host, built from its own sources, with its own desktop provider bundled |
| `core-desktop-extension-host` | [`desktop-schema-extension-host.graphql`](docs/design/desktop-schema-extension-host.graphql) | this tree's headless host with desktop as its only bundled provider |
| `core-desktop-workspace-extension-host` | [`desktop-workspace-schema-extension-host.graphql`](docs/design/desktop-workspace-schema-extension-host.graphql): the workspace design restricted to the implemented roots and the types they reach, verbatim | the **signed** `Koine.app` with desktop and workspace bundled, in a clean TestAnyware clone |
| `core-desktop-workspace-repair-extension-host` | [`desktop-workspace-repair-schema-extension-host.graphql`](docs/design/desktop-workspace-repair-schema-extension-host.graphql): the same composition with the action-only repair's three description changes (workspace 1.0.1), verbatim | the bundle of the 1.0.1 repair, in a clean TestAnyware clone; the next row supersedes it for `task conformance:vm`. The row above is the retained workspace 1.0.0, held to its own bundle by `task compat:workspace-baseline-verify` |
| `core-desktop-workspace-discovery-extension-host` | [`desktop-workspace-discovery-schema-extension-host.graphql`](docs/design/desktop-workspace-discovery-schema-extension-host.graphql): the repair composition plus `Query.workspaceSpecialLocations`, `Query.workspaceApplications` and the types they reach (workspace 1.0.2), verbatim | the **signed** `Koine.app` as shipped, in a clean TestAnyware clone; `task conformance:vm` holds this one |

The first two are served by headless hosts over loopback HTTP; the workspace ones launch
the signed bundle in a VM and captures the introspection response a standard code
generator would ask for. The comparison itself is host-side (`Tools/Conformance`),
so nothing is launched on this Mac. Each profile is compared by type, field,
argument, nullability, default, deprecation and description. Evidence:
[`docs/verification/schema-conformance-vm.md`](docs/verification/schema-conformance-vm.md).

A green run is two claims, and neither alone would do:

- the canonically printed design file has the **digest Koine served**. The
  canonical text and the digest come from one implementation,
  `KoineCore/CanonicalSDL.swift`, which is also what `Koine.schemaDigest` is
  computed with, so this covers declared order and needs nothing from
  introspection.
- the **difference report** against the introspected schema is empty, which says
  the same thing from the public seam and says *where* when it is not.

Before believing either, every profile's run mutates copies of the contract — a
description, a nullability marker, an argument default, two transposed root
fields, and for the workspace profile the launch root removed, a workspace
description changed and its field moved before desktop's — and of the pin — a
different release, a required provider that is not served, a served row the
profile did not expect — and requires the check to go red on each, naming what
caught it. The transposed pair is caught by the digest alone: declared order is
exactly what the introspected text cannot carry (see the spec's "Public GraphQL
contract" for the three limits of that seam).

`DesignContractConformanceTests` makes the same comparison in process, against a
composition that contributes `Providers/DesktopProvider/schema.graphql` and
`Providers/WorkspaceProvider/schema.graphql` as the bundled providers do, so drift
fails `task test` in seconds rather than a VM run later. It also holds the
workspace profile's design file to the complete workspace design: the only
differences allowed are the roots not yet implemented and the types only they
reach, so a root that lands is added to the profile verbatim, and no description
is ever reworded. It is the fast guard, not the authority: it cannot see a shipped
bundle whose SDL differs from the file in the tree.

Revocation ordering and store failure are tested on an `Engine` over a scripted
`GrantStore` (`RevocationOrderingTests`). The engine calls an internal hook at
the points between its authority checks; a test runs the real revocation there,
so each order is forced rather than raced. The hook is reached with
`@testable` and is not part of any public interface.

## Package layout

| Target | Role |
|---|---|
| `KoineCore` | The Machine core: principals, credentials, the `GrantStore` contract and GraphQL execution with per-field authorization, bounded by the versioned `RequestPolicy` limits. No macOS, client or provider dependency; the GraphQL library is private to it. |
| `KoineSQLiteStore` | The durable `GrantStore`: one SQLite file, fully synchronised commits, fails closed. |
| `KoineHTTP` | An HTTP/1.1 listener bound to `127.0.0.1` on an OS-assigned port. Knows nothing of GraphQL. |
| `KoineServer` | The embeddable composition: data directory, single-instance lock, descriptor lifecycle, the HTTP transport rules, bearer authentication, and the in-process `LocalConsole`. |
| `KoineProviderLoader` | The native loader: finds `*.koineprovider` bundles in the roots the host supplies, stages each, verifies its approval record and signature (the only place the Security framework appears), `dlopen`s it, finds the manifest's principal class with `NSClassFromString` and requires `ProviderFactory`. The only place `dlopen` and Objective-C class lookup appear. |
| `KoineProviderAPI` (package `ProviderAPI/`) | The provider binary interface: `ProviderFactory`, `ProviderDescriptor`, `Provider`, `ResolutionRequest`, `ResolutionResult`, `ProviderValue`, `ProviderFailure`. One dynamic image built with library evolution; no third-party type in its interface. |
| `KoineManagementClient` | What the native UI knows of the server: the management operations as GraphQL through the `LocalConsole`, with GraphQL errors surfaced as `ManagementError`. Foundation only, so it is tested against an embedded server. |
| `KoineApp` | The resident application's executable: AppKit lifecycle, SwiftUI views. The only target that imports platform UI frameworks. |
| `KoineConformanceCheck` | The conformance check's two halves: an introspection response turned back into SDL, and a difference report between two canonical texts. Used by the `KoineConformance` tool (`Tools/Conformance`, `task conformance`) and by the tests. Not shipped in the bundle. |

An application embeds it as the tests do: `KoineServer(dataDirectory:)`, then
`start()`. `server.console` is the local-console principal; it has no wire form.

## Provider framework

`KoineProviderAPI` is the one image the host and every native provider link
(`docs/adr/resilient-provider-framework.md`). Its module name is
`KoineProviderAPI` and its install name is
`@rpath/KoineProviderAPI.framework/Versions/A/KoineProviderAPI`; both are part
of the major-1 compatibility promise and do not change.

**Build tooling: `swift build` with explicit flags**, not `xcodebuild` on the
package scheme. `ProviderAPI/Package.swift` passes `-enable-library-evolution`
and `-emit-module-interface` to the compiler and the install name to the linker,
in debug and release alike. `xcodebuild BUILD_LIBRARY_FOR_DISTRIBUTION=YES`
would apply library evolution to every dependency in the graph and move the
application build off `Package.swift`; the explicit flags touch the one module
that carries the promise. Three things follow from SwiftPM's rules:

- The framework is a local sub-package, not a target of the root package. A
  target is linked statically into each host image; only a `.dynamic` library
  *product* of another package is one shared image. SwiftPM accepts
  `unsafeFlags` in a local path dependency.
- SwiftPM emits a bare `libKoineProviderAPI.dylib`. `scripts/stage-provider-framework.sh`
  assembles the real `KoineProviderAPI.framework` (image, textual
  `.swiftinterface`, `Info.plist`) into the build's `PackageFrameworks`
  directory, which is already on the run path of everything SwiftPM links.
  That staged framework is both what host images load in development and the
  `-F` directory providers are built against.
- The script refuses to stage unless the emitted interface records
  `-enable-library-evolution`, the image has the install name above, and the
  image exports no direct field offsets. Verified with Swift 6.4: a control
  module built without library evolution exports `field offset for` symbols,
  and the same module built with it exports none, only accessors and dispatch
  thunks.

**Provider bundles** are directories named `<Name>.koineprovider` holding a
Swift dylib, `manifest.json`, `schema.graphql` and an `Info.plist` whose
`CFBundleExecutable` names the dylib. That makes the directory a shallow
code-signing bundle, so `codesign` seals all of it with one signature.
`KoineServer(dataDirectory:policy:providerRoots:providerCatalogue:providerStaging:)`
selects among the bundles directly inside each given `ProviderRoot` at
construction, under the sealed catalogue (below), and composes the SDL and field
registrations of those it selects into the schema; nothing else is searched. A
provider's fields require `<providerId>:read` or `<providerId>:control`, which
also appear in `koine.availableCapabilities`.

<!-- tc: on -->

A manifest requires every field (`Fixtures/FixtureProvider/manifest.json` is an
example): `providerId`, `graphQLPrefix`, `version`, `schemaVersion`,
`architectures`, `minimumOS`, `minimumSwiftRuntime`, `framework` (`major`,
`minimumMinor`), `requiredFeatures`, `principalClass` and `library`. The host
states what it supplies. It supplies framework 1.2 (`HostCompatibility`, which a
test holds equal to `ProviderAPI/Info.plist`) and its feature set
(`koineHostFeatures`).

The set holds `additional-capabilities-v1`, which the additional read or control
requirements of a field need (docs/specs/machine.md, "Additional capability
requirements"). It holds `grant-bound-lifetimes-v1`, which framework minor 2
carries (docs/specs/machine.md, "Grant-bound lifetimes"). It also holds
`first-party-selection-v1`. Every newly published update of a shipped identity
declares that feature, so an earlier host refuses the update before `dlopen`.
The disclosure features complete the set: `workspace-native-disclosures-v1`,
`desktop-disclosures-v1`, `desktop-disclosures-v2` and `input-disclosures-v1`.

Framework minor 2 adds two members. `ResolutionRequest.grantScope` is an opaque,
random scope for the grant that admitted the request. It is empty for a
principal without a grant. After the authority boundary commits a revocation,
the host calls `Provider.grantEnded(_:)` once on each started provider, with the
scope of that grant. Its default does nothing, so a provider of minor 1 runs
unchanged.

A provider that relies on the call declares
`grant-bound-lifetimes-v1` and minimum minor 2. The input provider does, and it
ends the open hold of that grant as a cancel.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

**The native loader** (`KoineProviderLoader`) refuses a bundle before any of its
code runs wherever it can, since dylib initializers run inside `dlopen`. Trust
comes first: the bundle's canonical location must lie inside its root; the
bundle is copied to a read-only directory under `ProviderStaging` in the data
directory, named by the bundle's name and a digest of its physical origin, its
canonical location and its content, so no two candidates ever share a copy, and
everything after is checked of, and loaded from, that copy
(`ProviderStaging.swift`); the manifest's provider
must have an approval record; and the copy must carry a valid signature by the
approved Team ID (`ProviderTrust.swift`, the Security framework's static
validation, strict, with the requirement `anchor apple generic and certificate
leaf[subject.OU] = "<team>"`). Koine never strips quarantine or relaxes a
signing check. The loader then reads the binary's bytes itself
(`MachOImage.swift`) and checks, in order: the declared framework major, minimum minor and features, the CPU
architecture, the minimum OS and the Swift runtime that OS supplies; that the
library lies inside the bundle and holds exactly the declared architectures and
a minimum OS no newer than declared; that the bundle contains no copy of the
framework and its image defines none of the framework's own symbols; that every
dependency and run path is the framework's install name, under `/usr/lib/` or
`/System/Library/`, or a recursively validated `@loader_path` file inside the
bundle, each such image signed by the approved identity itself; for a per-user
provider, that Gatekeeper accepts every such image that is quarantined (below);
and, once every candidate has been through all of this and one has been chosen
per identity, that no other image has registered the principal class name (the
selected names are checked together, before the first `dlopen`). After
`dlopen` the principal class must originate in that image, conform to
`ProviderFactory`, and produce a descriptor that agrees with the manifest.

**Selection** (`ProviderSelection.swift`, docs/specs/machine.md, "First-party
provider selection"). One call, `ProviderLoader.selectAndLoad`, takes both roots
and the sealed catalogue: `Contents/Resources/ProviderCatalogue.json`, from
`App/ProviderCatalogue.json`, which reserves `desktop`, `workspace`, `input`,
`menus`, `iterm` and `herdr`, and enables `desktop` and `workspace`, at the versions
and code-signing identifiers `task check:provider-catalogue` holds to the signed
`Desktop.koineprovider` and `Workspace.koineprovider`. Every candidate is discovered, staged, verified and
reported before any provider code loads; the calculation over their verdicts
(`ProviderSelection.plan`) is pure, so the tests substitute candidate sets,
orders and verdicts through a package-private seam without a public test API. For
a shipped identity the bundled copy is the floor, and a per-user copy replaces it
only with all of: an approval record naming the host's own Team ID; a signature
whose code-signing identifier is the catalogue's release identifier, read from
the staged bundle; `first-party-selection-v1` declared; a numerically greater
release (`major.minor.patch`, so `1.10.0` beats `1.9.0`); and the same schema
major with a schema version at least the baseline's. A tie among the greatest
releases is refused whole and the calculation repeats; the choice then freezes,
and nothing is retried after a later failure in that process. The Team ID is the
running host's own, read from its verified signature: an unsigned or ad-hoc host
(as `swift test` is) has none and admits no shipped candidate.

An honest bundle this host cannot run is `INCOMPATIBLE`; an unapproved,
unsigned, ad-hoc or differently signed one, one changed after sealing, a
quarantined one Gatekeeper refuses, a malformed or contradictory one, a `dlopen` failure or a failure after loading is `REJECTED`
(after loading, the image stays mapped and contributes nothing). Neither fails
server construction. `koineManagement.providers`, under `koine:manage`, serves
one status for every bundle found: these, composition's refusals, `FAILED` for a
provider whose start threw, and `ACTIVE`.

**Installing or upgrading a first-party provider.** Koine has no install UI. The per-user root is
`~/Library/Application Support/Koine/Providers`; create it if it is absent.

1. Sign the bundle with Koine's identity, inside-out: any private dylib first,
   then `codesign --force --sign "Developer ID Application: …" <Name>.koineprovider`.
2. Copy `<Name>.koineprovider` into the root.
3. Approve it once, by placing `<providerId>.approval.json` beside it:
   `{ "providerId": "<providerId>", "teamIdentifier": "TA43A4RUP3" }`. Koine
   never writes this file, and has no GraphQL operation for it.
4. Restart Koine. `koineManagement.providers` reports the provider `ACTIVE`, or
   `REJECTED`/`INCOMPATIBLE` with the reason.

To upgrade, replace the bundle and restart; the record stands as long as the
new bundle is signed by the same Team ID, and a bundle signed by anyone else is
refused until the user replaces the record. Only providers signed by Koine's own
Team ID can load: the application has no library-validation exception, so an
independently signed third-party provider cannot load.
Superseded staged copies under `ProviderStaging` are not pruned; with Koine
stopped the directory can be deleted (its contents are read-only, so
`chmod -R u+w` first).

**A downloaded provider must be notarized by its author, or have its quarantine
cleared when the user approves it.** A bundle downloaded by a browser or another
quarantine-aware application carries `com.apple.quarantine`, and a copy extracted
from a quarantined archive inherits it. On a Mac enforcing Gatekeeper, which is
the default, macOS judges a quarantined provider image on its own when it is
loaded, and unless the image is notarized it refuses it behind a modal
“<library>” Not Opened dialog — which, because providers load while the service
comes up, would hold Koine from listening until someone clicked **Done**. So
Koine asks first: when an image of a per-user provider's staged copy is
quarantined, the loader has Gatekeeper assess it (`spctl --assess --type open
--context context:primary-signature`, which looks the notarization ticket up
online if this Mac has none cached, and shows nothing), for at most 30 seconds.
A provider Gatekeeper refuses, or does not judge in time, is `REJECTED` before
any of its code runs, the service starts as usual, and the diagnostic names the
two ways out:

- the provider's author notarizes it (`seal.sh` does not: the fixture is
  deliberately un-notarized test material; `task fixture:notarized` makes a
  notarized copy). A provider bundle cannot carry a stapled ticket, so a Mac
  meeting one for the first time has to reach Apple to accept it; or
- the user clears the attribute as part of approving it, with
  `xattr -dr com.apple.quarantine <Name>.koineprovider` before the restart in
  step 4.

Clearing it after a refusal is not enough on its own. The staged copy is named by
origin, location and content, none of which an extended attribute changes, so Koine
reuses the copy it already made and that copy keeps the attribute; with Koine stopped, delete
that candidate's `<Name>-<digest>` directory under `ProviderStaging` as well — the
diagnostic gives the exact command. Koine itself never clears the attribute. The
bundled providers are not assessed and are unaffected: the application's
notarization ticket covers `Contents/PlugIns`, so it loads from a quarantined,
downloaded `Koine.app`. Evidence:
[`docs/verification/provider-quarantine-precheck-vm.md`](docs/verification/provider-quarantine-precheck-vm.md),
and for the platform's own refusal without this check,
[`docs/verification/notarized-release-vm.md`](docs/verification/notarized-release-vm.md).

`Koine.app` passes two roots: `Contents/PlugIns` inside the bundle, which holds
the bundles the catalogue designates (the desktop and workspace providers) and nothing else,
approved for the application's own Team ID and never by a file, and the per-user
root. A reserved identity belongs to the exact identifier/prefix pair as a shipped
provider, from either root; any other claimant of its names is refused alone.

**Lifecycle** (`KoineCore/ProviderLifecycle.swift`): providers start after
composition; every resolve goes through the provider's lifecycle, which
serializes start and stop, lets resolves overlap, and on stop admits nothing
new, cancels outstanding resolves and waits for them. A provider that is not
running answers `unavailable`; its schema stays published, so `schemaDigest`
does not depend on a start outcome. `KoineServer.stop()` stops providers before
the listener, which waits for requests in flight.

**Composition** (`KoineCore/Composition.swift`) publishes a loaded provider's
contribution whole or refuses it whole, by the rules in the contract's
"Composition and operation placement". A refused provider is never started, the
rest of the schema is served intact, and the refusal is a `ProviderDiagnostic`,
served as that provider's `REJECTED` status.
Providers are composed in a canonical order, so `schemaDigest` does not depend
on load order. The shared `Reference` scalar (`KoineCore/Reference.swift`)
validates the `koine://<provider>/<remainder>` envelope at input coercion; the
engine reads only the provider.

`Fixtures/FixtureProvider/` is test material: a provider built by its own
`build.sh` with `swiftc` against the staged framework's `.swiftinterface` and
image only. It shares no sources with the package, embeds no copy of the
framework, and is not shipped. A test cannot reach into its image, so it serves
what a test needs as fields of its own: `fixtureCalls` counts resolver calls,
`fixtureCloseGate`/`fixtureOpenGate` hold and release a named resolver's calls,
and `fixtureProbe` ends as each failure kind. `ProviderAuthorizationTests` uses
them for the contract's "Public GraphQL authorization" cases.

`Fixtures/FixtureProvider/build-variants.sh` builds one provider root per loader
case under `FixtureVariants/`, since each refusal needs a real binary or
manifest: the plain bundle under an altered manifest, signature or approval
record for what is refused before `dlopen`, and the fixture recompiled under a tag (its own class names and
provider identifier) for what loads. The fixture's `initializer.c` appends its
image path to the file `KOINE_FIXTURE_INITIALIZER_LOG` names; that is how
`ProviderLoaderTests` shows a refused bundle ran no code, with a loaded variant
as the control. `seal.sh` signs a fixture and writes its approval record, as the
steps above do by hand. An ad-hoc signed variant stands for a different
identity, so no second certificate is needed. The tests construct servers off
the Swift concurrency pool and share one staging directory, so dyld maps each
fixture once per process.

`Fixtures/FixtureProvider/build-selection.sh` builds the bundles
`ProviderSelectionTests` chooses between, under `FixtureSelection/<case>/`: sealed
copies of the fixture that differ in what the selection decision reads (release,
schema, declared features, identity claims, signing identifier). The tests run the
real staging, verification and selection over copies of them in a throwaway pair
of roots, around the loader's package-private seam, which records which frozen
selections would load instead of loading them; so no principal class of the `Sl`
family is ever registered in the test process. One test loads an independently
compiled baseline and update (`Sm`) for real and asks the update's binary a
question over loopback HTTP; its initializer log shows the bundle never ran. A
catalogue that lists a fixture identifier is the test's own: nothing here is ever
signed under a production provider's release identifier. Fresh host processes,
marker controls and purpose-built signed hosts are `selection-acceptance`'s.

`task check:provider-catalogue` (after `task app`) holds the sealed catalogue to
the signed packaged bundle: the identifier read from its signature, the release and
schema from its manifest, nothing else in `Contents/PlugIns`. Its `--self-test`
mutates the catalogue and requires each mutation to be reported.

### Binary compatibility pairs

<!-- tc: on -->

`task compat` is the repeatable recipe behind
`docs/verification/binary-compatibility.md`. `scripts/build-compat-pairs.sh`
builds two independent revisions under `.build/compat/<configuration>/`. Each has
its own tree and its own build directory.

`baseline` comes from the **released**
revision, the tag `v0.1.0`, or the revision that `KOINE_BASELINE_REVISION` names.
`newer` is a copy of this working tree. `scripts/build-baseline-host.sh`, also
`task compat:baseline`, builds the baseline, so each check that needs the
pre-extension host reuses the same build. The baseline is never this tree with
edits.

Each tree builds its framework, its fixture and variants, its desktop provider
and `KoineCompatibilityHost` (`Fixtures/CompatibilityHost`). That host is
headless. Until its standard input ends, it serves the per-user provider root of
one data directory, and an optional second directory in place of
`Contents/PlugIns`. It is test material: `scripts/build-app.sh` does not ship it,
and it adds no API.

`later/` holds later revisions of the fixture from the source of the newer tree.
Each is compiled against the framework of a named revision. `FIXTURE_ADDITIONAL`
(`Fixtures/FixtureProvider/build.sh`) builds the revisions that use the
additional-capabilities feature. `FIXTURE_GRANT_BOUND` builds the revisions that
rely on the notice of a grant end. One revision is compiled against the
framework 1.1 of the released Koine 0.7.0. `CONFIGURATION=release task compat`
does the same in release.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

`scripts/verify-compat-pairs.py` makes each pair at run time, by installing one
tree's bundle and approval record under the other tree's host, one host process
per case, and drives it over loopback HTTP with a grant. It digests every binary
before and after, and writes `results.json` beside the trees.

<!-- tc: on -->

The workspace has pairs of its own ([record](docs/verification/workspace-compatibility.md)). Three releases take part. They are the retained 1.0.0 bundle (`task compat:workspace-baseline`), the 1.0.1 bundle that Koine 0.3.0 shipped (`task compat:workspace-release`) and this tree's 1.0.2 bundle. The 1.0.2 bundle requires `workspace-native-disclosures-v1`. The new host loads it. The retained host and the released 0.3.0 host refuse it before they load it, and they name the missing feature.

The same 1.0.2 source runs again with `first-party-selection-v1` stated and approved per user, over the bundled 1.0.0. The same locations are probed through every pair, and the releases are compared. The task `task compat:workspace-subjects` runs the retained revision's own short-path suites, unedited, against the released 1.0.1 bundle.

The desktop provider has pairs of its own too. This tree's desktop 1.0.2 requires `desktop-disclosures-v2`. This tree's host loads it and serves its profile. The released Koine 0.4.1 host (`task compat:released-0.4.1`) refuses it before load, both bundled and as an approved per-user update, and names the missing feature. In the per-user case, the bundled desktop 1.0.0 of 0.4.1 stays selected. The [record](docs/verification/desktop-window-layout-compatibility.md) holds a run with desktop 1.0.1, which required `desktop-disclosures-v1`.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

<!-- tc: on -->

A provider for an older Koine is compiled against the framework minor of that
Koine. Writing it without newer declarations is not enough.

A conformance
compiled against a newer minor records the defaults of the requirements that the
minor added. The dynamic loader of an older host then refuses it. Framework 1.1
adds no protocol requirement. So a provider compiled against 1.1 that uses
nothing new still runs on a 1.0 host.

Framework 1.2 adds
`Provider.grantEnded(_:)`. So the dynamic loader of a 1.0 or 1.1 host refuses
each provider compiled against 1.2, whatever minimum minor its manifest
declares. The pairs prove both facts.

<!-- tc: pending because this document has hundreds of findings; a section converts when an edit touches it -->

## Desktop provider

`Providers/DesktopProvider` is the bundled provider. It is no target of this
package: `build.sh` compiles it against the staged `KoineProviderAPI.framework`
alone, exactly as the fixture is built, and `task app` seals it in
`Contents/PlugIns`, where the one native loader admits it under the
application's built-in approval. Its pure files (`Logic/`) are also named by the
package target `DesktopProviderLogic`, only so that `swift test` reaches them.
It registers `desktop:read` and `desktop:control`, and serves:

```graphql
desktopApplication(process: { pid: 412, startedAt: "2026-09-19T01:02:03.000456Z" }) {
  ref name bundleIdentifier
  windows { ref title observation }
}
desktopApplicationByReference(ref: "koine://desktop/application/…") { … }  # the same fields
desktopWindow(ref: "koine://desktop/window/…") { ref title observation }

mutation { desktopFocusWindow(ref: "koine://desktop/window/…") { ref } }   # desktop:control
```

**Process identity.** Both halves are compared. `startedAt` is the kernel's
start instant for the process, which the provider reads with
`proc_pidinfo(PROC_PIDTBSDINFO)` as `pbi_start_tvsec` and `pbi_start_tvusec`:
whole microseconds, written as UTC with exactly six fractional digits. A client
must capture that same value: from `proc_pidinfo`, or from `sysctl` with
`KERN_PROC_PID` as `kp_proc.p_starttime`, which is the same record
(`DesktopProviderTests` captures it that way). `NSRunningApplication.launchDate`
is a different, later instant and never matches.
`scripts/vm-verify-desktop-client.py` is a complete example. An absent process, a
live PID started at another instant, and a process that is no application are
ordinary null. A `pid` that is not positive, or a `startedAt` in any other form
(whole seconds, another offset, fewer digits), is an input error with a response
path and no `extensions.kind`; it never falls back to the PID alone.

**Windows** are the application's real windows on the current Space, read through
the Accessibility API: role `AXWindow`, subrole standard, dialog or none,
minimised windows included, untitled windows with an empty title, and no row for
anything else an application puts in its window list (Finder lists its desktop).
Koine needs Accessibility consent for this; a read never asks for it, and without
it `windows` is a `permission` / `os-permission` error. `windows` is non-null, so
that error discards the enclosing `desktopApplication`; a query that does not
select `windows` still resolves the application.

**Remembered windows.** An application enumerates the windows of the current
Space alone. The rows it enumerates are `CURRENT`. After them come the windows
Koine saw in an earlier listing that the enumeration omits now, as `REMEMBERED`:
each window once, under the reference it had while current, because a remembered
window is the same held element. Its element is asked again as it is listed, which
works from another Space, so its title is normally fresh; when the application
does not answer, the title is the last one read. `desktopWindow` reports the same
observation a listing would. What is remembered is incomplete by nature: Koine
holds only what a client's listing has seen, so a window on a Space never listed
from is not known, and a window whose application stops answering stays listed
until its end can be seen. Nothing is ever selected from memory: `desktopWindow`
and `desktopFocusWindow` re-resolve a remembered window like any other, and
focusing one switches to its Space.

From `start()` to `stop()` the provider also observes endings, so that a held
element is dropped when the system says its window ended and not only when it is
next asked (`Sources/WindowObservation.swift`): `kAXUIElementDestroyedNotification`
for every window it has listed, through one `AXObserver` per application on the
main run loop, and `NSWorkspace.didTerminateApplicationNotification`, which needs
no consent. Both only ever remove. This is private provider state, reachable
through the provider's resolution alone; the engine still caches nothing. Closing
the settings window changes none of it, and `stop()` removes the observers
without waiting on any other process.

**Accessibility consent.** `DesktopApplication.ref`, `name` and
`bundleIdentifier` need none, by either application lookup. `windows` and
`desktopWindow` need it. Without it they fail with `extensions.kind`
`permission`, `permissionClass` `os-permission`, `osPermission` `accessibility`
and `permissionOwner` `koine`, at the field's own response path; a grant without
`desktop:read` gets `permissionClass` `capability` instead, consent or no
consent, because the capability is checked first. The provider asks
`AXIsProcessTrusted`, which has no prompt option, so no read shows the consent
dialog. An Accessibility call that answers `kAXErrorAPIDisabled` is the same
error, for consent that ends while Koine runs.

**References** are opaque to clients. `koine://desktop/application/<pid>/<start µs>`
is a process incarnation; a window adds `/<session>/<token>`, naming the
accessibility element the provider holds for that window during this run of
Koine. Two windows with the same title have different references, a window keeps
its reference across listings, and a window reference from an earlier run of
Koine is `unavailable`.

Every use re-resolves, and the three lookups end in the same reads, so an
application or window reports the same fields however it was reached. A reference
that no longer names its target is an `unavailable` error at the field, never
null without an error and never another target: the process incarnation ended
(by reference that is an error, where an absent process *identity* is null); the
window closed; the held element is no longer a window or no longer provably its
own; the reference names the other resource kind or another provider; or its
remainder is not one this provider produces. What needs no Accessibility call is
decided first, so such a reference is `unavailable` with or without consent.
Across a restart of Koine an application reference resolves again, because the
process incarnation is all it encodes, and every window reference is
`unavailable`; the client lists again. Why that mechanism, the evidence for it with real
applications, and what it cannot distinguish:
[docs/verification/desktop-window-identity.md](docs/verification/desktop-window-identity.md).

**Focus.** `desktopFocusWindow(ref:)` needs `desktop:control` and nothing else:
its receipt, `DesktopFocusReceipt { ref }`, is the submitted reference, read under
the same authority, and has no window field. The provider re-resolves the
reference exactly as `desktopWindow` does, then checks consent, then asks the held
element once more that it is still its own window, and only then acts; a target
that cannot be re-established is `unavailable` and missing consent is
`os-permission`, and neither activates anything or moves focus. The action
restores a minimised window, makes the window main, raises it and brings its
application to the front through the Accessibility API (`AXFrontmost`): AppKit's
activation is closed to a background service, and answered no in the VM. macOS
treats coming forward as a request it may not honour, so a receipt is returned only once the application reports itself frontmost with
that element as its focused window, within three seconds. Every step that fails
is a `failed` error naming the step, including one after the window was raised
or the application activated; a window that closes mid-action is `unavailable`. Applications
may change focus afterwards, and a lost response does not mean the action failed.
The wait ends on cancellation and runs off the provider's queue, so reads are not
held behind it.

`task app:vm-verify-desktop-remembered`
(`scripts/vm-verify-desktop-remembered.sh`), after `task app`, proves the
remembered windows on the signed bundle with TextEdit, whose full-screen window is
a Space of its own: seen, left there, selected, returned, closed, its application
terminated and restarted, and a window opened and moved after the management
window closed. `Fixtures/WindowIdentityProbe observe` is the native witness that
the destruction notification arrives. Evidence:
[docs/verification/desktop-remembered-windows-vm.md](docs/verification/desktop-remembered-windows-vm.md).

`task app:vm-verify-desktop-focus` (`scripts/vm-verify-desktop-focus.sh`), after
`task app`, proves focus on the signed bundle with Finder, TextEdit and Stickies. A
reading grant lists the choices and a separate grant with `desktop:control` alone
focuses, using `DesktopChoices` and `FocusDesktopWindow` exactly as
`docs/design/desktop-operations.graphql` has them. What has focus is read from
the system by `Fixtures/WindowIdentityProbe`, never from Koine: each of two
same-titled windows in both orders, a window of a background application, a
minimised window and a window on another Space; and a closed window, a quit and
a restarted application, a reference that cannot be re-established and revoked
consent, none of which moves focus. Evidence:
[docs/verification/desktop-focus-vm.md](docs/verification/desktop-focus-vm.md).

`task app:vm-verify-desktop` (`scripts/vm-verify-desktop.sh`), after `task app`,
proves the reads on the signed bundle in a clean VM over loopback GraphQL with grants
created in the settings window: the provider is `ACTIVE`, Finder resolves by `pid` and
`startedAt`, its same-titled windows carry distinct and stable references, a
mismatched `startedAt` and an absent process are null, a malformed one is an
input error, and a grant without `desktop:read` is refused. It gives Koine
Accessibility consent as a user does, in System Settings
(`KOINE_VM_PASSWORD` is the VM account's password, `admin` by default). The same
run covers the references and consent: the lookups agree; wrong-kind and
malformed references, a closed window, an ended process and a window reference
from before a Koine restart are `unavailable`; with consent absent, and revoked
while Koine runs, reads are `os-permission` errors and no dialog appears, which
`Fixtures/ConsentPromptControl` (test material that does ask with the prompt
option) is then seen to show. Evidence:
[docs/verification/desktop-application-and-windows-vm.md](docs/verification/desktop-application-and-windows-vm.md)
and [docs/verification/desktop-references-and-permission-vm.md](docs/verification/desktop-references-and-permission-vm.md).

`ProviderFailure.Kind.invalidInput` is the provider outcome for an argument that
is well-formed GraphQL but no value of a provider-owned type. The host reports it
as input coercion.

## Resident application

`Koine.app` is a scripted bundle around the package, not an Xcode project:
`scripts/build-app.sh` builds the `KoineApp` product in release, assembles the
bundle from `App/Info.plist` (bundle identifier `dev.antony.Koine`) and signs it
with the hardened runtime and `App/Koine.entitlements` (deliberately empty).
`KoineProviderAPI.framework` is embedded in `Contents/Frameworks` without its
module interface and signed first, inside-out. The executable's build-tree run
paths are reduced to exactly `@executable_path/../Frameworks`: at the macOS 26
floor every Swift library is linked from `/usr/lib/swift` by absolute path, so
the compiler emits no `/usr/lib/swift` run path, and `scripts/verify-app.sh`
asks the compiler which run paths the floor needs rather than restating them. The application
ships one provider: `scripts/build-app.sh` builds `Desktop.koineprovider` with
the provider's own build definition against the staged framework's interface,
places it in `Contents/PlugIns`, the in-application provider root, and signs it
with the hardened runtime before the application that seals it.
`scripts/verify-app.sh` checks that the root holds exactly that bundle, signed by
the same team, linking the framework by its install name and embedding no copy.

Every bundle, from development to release, is signed with
`Developer ID Application: Antony Blakey (TA43A4RUP3)`, so its designated
requirement — and with it TCC and login-item state — never changes across
rebuilds. `KOINE_SIGNING_IDENTITY` names another identity; `KOINE_APP_BUNDLE`
another output path. A missing identity is an error listing the valid ones:
there is no ad-hoc fallback. `scripts/verify-app.sh` checks the signature
strictly, the hardened-runtime flag, that the signing team is the identity's,
that the executable links the embedded framework by its install name through
those run paths and the framework carries the same team, and that the bundle
satisfies `identifier "dev.antony.Koine" and anchor apple generic and
certificate leaf[subject.OU] = "<team>"`; it also checks the bundle's version,
a stapled notarization ticket and Gatekeeper's acceptance, so a bundle not yet
notarized fails it. `task app:notarize` submits
the built bundle with the stored notary credential, staples the ticket and zips
the release artifact; it fails rather than produce an unnotarized one.

**UI framework: AppKit lifecycle, SwiftUI content.** An `NSApplicationDelegate`
owns the process, one menu bar item and one `NSWindow` hosting SwiftUI views.
Koine is a menu bar application, an agent: `LSUIElement` in `App/Info.plist`
([Information Property List: Application is an agent](https://developer.apple.com/documentation/bundleresources/information-property-list/lsuielement)),
so it runs with the `accessory` activation policy from the first instant of
launch to Quit: no Dock icon, no Cmd-Tab entry and no menu bar of its own, even
while the settings window is open. The plist key rather than
`NSApp.setActivationPolicy(.accessory)` in code is chosen because it is in force
before any of Koine's code runs, so there is no moment in which a launch shows a
Dock icon. The lifecycle the contract needs rests on documented delegate
behaviour rather than SwiftUI scene behaviour:

- [`applicationShouldTerminateAfterLastWindowClosed`](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldterminateafterlastwindowclosed(_:))
  returns `false`: "control returns to the main event loop and the application
  is not terminated", so the listener keeps answering with no window.
- [`applicationShouldHandleReopen`](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:))
  is sent "whenever the Finder reactivates an already running application
  because someone double-clicked it again or used the dock to activate it"; an
  agent application has no Dock icon, and the same event arrives when Finder,
  Spotlight or `open` opens the running Koine again. It shows the settings
  window.
- `applicationShouldTerminate` answers `.terminateLater`, awaits
  `KoineServer.stop()` (descriptor withdrawn, listener closed, lock released) and
  then replies, so Quit never leaves a descriptor to be found stale. Quit Koine
  in the menu and ⌘Q in the settings window are the same path.

**Menu bar item.** One `NSStatusItem` exists from launch to Quit, created before
the server starts, and cannot be dragged off the menu bar (`behavior = []`): it
is the only way back to the settings window. Its icon is the SF Symbol
`character.bubble` as a template image, which the menu bar tints. A small dot,
knocked out of the bubble by a ring, marks it while anything waits on the user,
and the item's accessibility label states the same thing: "Koine", or "Koine, 1
grant request waiting", "Koine, 2 grant requests waiting", "Koine, Accessibility
not granted", joined by commas when more than one holds. VoiceOver and the VM
check read the label, not the pixels. The menu is, in order:

- one line for each condition that holds, absent otherwise: "Review 1 Grant
  Request…" or "Review N Grant Requests…" while client grant requests are
  pending, and "Accessibility Not Granted…" while Koine lacks Accessibility
  consent. Choosing one opens the settings window scrolled to the section that
  resolves it: Requests, or Accessibility;
- a separator, when there is a line above it;
- Settings… (⌘,), which opens the settings window as it was;
- Quit Koine (⌘Q).

What the item shows is `MenuBarModel`, in `KoineManagementClient`, which is
Foundation-only: it takes the status the console serves
(`ManagementClient.status()`: the pending requests and the `accessibility`
permission from the host's `OSPermissionSource`) and, for the launch rule, the
login-launch state, and gives the lines with their wording and counts, the mark,
the label and whether the settings window opens at launch. `MenuBarController` in
`KoineApp` only renders it. The item re-reads the status every two seconds for as
long as Koine runs, whether or not the settings window is open: one in-process
console operation, the same one the settings window's own poll makes while it is shown.

**Settings window.** "Koine Settings" opens, and comes to the front, from
Settings… or a status line however many times it has been closed, and from
reopening the running application. Coming to the front is
[`NSApp.activate()`](https://developer.apple.com/documentation/appkit/nsapplication/activate())
and `makeKeyAndOrderFront`, which an agent application must do for itself; the
window's `moveToActiveSpace` behaviour brings it to the Space the user is on.
It is resizable. Its content scrolls, it opens at 480×680 and it cannot be made
smaller than 440×320, below which a control would be unreachable. Its shortcuts,
⌘C, ⌘V, ⌘X and ⌘A in its fields, ⌘W and ⌘Q, are the key equivalents of the main
menu `MainMenu` builds, which is never drawn: observed in a VM, an `accessory`
application keeps the main menu it sets for key equivalents.

**Launch.** At any launch, by login item or by hand, the settings window opens
only while setup needs the user: Accessibility is not granted, or login launch is
not enabled (`SMAppService.mainApp.status` other than `enabled`, so
`requiresApproval` counts as not enabled). Otherwise Koine starts silently in the
menu bar. A login launch is not told from a launch by hand, which `SMAppService`
items do not reliably report; the rule uses the two facts Koine already reads. A
client's grant request never brings the settings window forward by itself, because
anonymous enrollment is open to every local process: it shows as the mark and a
line.

A second instance over the same data directory meets
`KoineServerError.alreadyRunning`, says so in an alert and exits without
listening. The settings window executes `koineManagement.grants`, `koineCreateGrant` and
`koineRevokeGrant` through `KoineManagementClient`; its capability choices are
whatever `Query.koine.availableCapabilities` serves. The list is re-read after
every create and revoke and whenever Koine becomes active, so a row shows only
a state the server reported. Revoking asks for confirmation naming the grant; a
failure is shown beside the list. The credential lives only in the sheet that
shows it and is dropped when the sheet is dismissed; nothing re-reads one, and
the settings window says that a lost credential is handled by revoking and creating
again.

**Request review.** The settings window's Requests section lists the pending enrollment
requests, which arrive with the status the settings window already polls every two
seconds (`ManagementClient.status()`, one operation), so a request appears in an
open window without the user doing anything. Each shows the client's label, its
comparison code, to be compared by eye with what the client shows, and a tick
for each capability it asked for. The ticks are the request's own
`requestedCapabilities`, all set, and never `availableCapabilities`: the user can
only narrow. Approve sends the ticked subset to `koineApproveGrantRequest`; Deny
sends `koineDenyGrantRequest`. A request that asks for `koine:manage` carries a
warning that it permits issuing and revoking other grants, and approving it with
that capability still ticked asks for confirmation in a dialog that has no
default button, so Return decides nothing and the approving button must be
chosen. What may be approved is the server's to say. A refusal is
shown beside the list, `already-decided` as the state the request is already in
(another manager decided it, or it expired), and the requests and grants are
re-read after every decision, whatever its outcome. The client's secret never
reaches Koine, so there is nothing here to show or copy.

**Login launch.** The settings window's Setup section registers and unregisters
[`SMAppService.mainApp`](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp).
Apple documents that [`register()`](https://developer.apple.com/documentation/servicemanagement/smappservice/register())
makes the main application launch "on subsequent logins" and throws when the
user has not approved it, that [`unregister()`](https://developer.apple.com/documentation/servicemanagement/smappservice/unregister())
leaves the running application alone, and that [`requiresApproval`](https://developer.apple.com/documentation/servicemanagement/smappservice/status-swift.enum/requiresapproval)
means registered but waiting on the user in System Settings, including after
consent is withdrawn. So the model keeps no enabled flag of its own: after every
call, and whenever Koine becomes active, it reads `status` back and shows that,
with a button to Login Items Settings when approval is required. Observed in a
macOS 26.5 VM: a signed bundle that has never registered reads `notFound`, not
`notRegistered`, and registration from there succeeds, so the settings window
words `notFound` as "not registered" and leaves real failures to the error
`register()` throws.

**Accessibility, provider and service status.** Koine owns its one OS
permission visibly. `koineManagement.osPermissions` reports `accessibility`,
owner `koine` (the value `extensions.permissionOwner` carries) and whether it is
granted, to `koine:manage` alone. `KoineCore` has no platform: the host passes
`KoineServer.init(osPermissions:)` an `OSPermissionSource`, which the
`koineManagement` resolver calls on each request, after the capability check. The
application's source is [`AXIsProcessTrusted`](https://developer.apple.com/documentation/applicationservices/1460720-axisprocesstrusted),
which takes no options and so cannot prompt; a host that supplies none serves an
empty list.

The settings window's status comes from one operation, `ManagementClient.status()`
(contract version, instance, providers, OS permissions), re-read every two
seconds while the settings window's view lives, because nothing announces a consent
change. So the settings window and a managing client cannot disagree, and the status
follows System Settings without a restart. The port is the one fact taken from
the host; the schema has no field for it. Without consent the first section
names Koine as the application that needs it and offers two controls, the only
code that asks for anything: "Request Accessibility Access…" calls
[`AXIsProcessTrustedWithOptions`](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions)
with the prompt option from Koine's own process, and macOS shows its dialog
naming Koine with its own button to System Settings; "Open Accessibility
Settings…" opens the pane directly. The pane's URL has no official source and is
checked by the VM run. `task app:vm-verify-accessibility`
(`scripts/vm-verify-accessibility.sh`), after `task app`, proves the workflow on
the signed build. Evidence:
[docs/verification/accessibility-status-and-consent-vm.md](docs/verification/accessibility-status-and-consent-vm.md).

A client needs nothing but the descriptor and a credential:

```sh
D="$HOME/Library/Application Support/Koine"
curl -s "http://127.0.0.1:$(jq -r .port "$D/endpoint.json")/graphql" \
  -H 'Content-Type: application/json' -H "Authorization: Bearer $CREDENTIAL" \
  -d '{"query":"{ koine { contractVersion ownGrant { clientLabel capabilities state } } }"}'
```

Run the application in a TestAnyware VM, not on a machine in use: it takes
focus and owns the account's real data directory.

**VM verification.** `task app:vm-verify-menu-bar` (`scripts/vm-verify-menu-bar.sh`)
exercises the menu bar application on the signed bundle in a clean VM; its
procedure and recorded evidence are in
[docs/verification/menu-bar-vm.md](docs/verification/menu-bar-vm.md).
The bounded 2026-10-28 comparison retained one complete 0.4.0 pass, including
minimum-size scrolling, and three Settings activation failures across 0.3.0 and
0.4.0. Resize and later assertions did not run in those failed attempts.
Activation remains unresolved; the sample establishes no reliability rate or
release regression. [Per-attempt evidence](docs/verification/menu-bar-samples/README.md)
preserves the failures and the successful run separately.
`task app:vm-verify` (`scripts/vm-verify.sh`) clones the
TestAnyware macOS golden, installs the signed bundle, and drives the real UI:
login launch across a restart with no client, a grant created and its
credential handed to a script, the settings window closed, the grant revoked (401), and
Quit (descriptor gone). It needs `testanyware` and `jq`, and leaves its
transcript in `.build/vm-verify/`. The procedure, what the route does and does
not show about Gatekeeper, and the recorded evidence are in
[docs/verification/resident-app-vm.md](docs/verification/resident-app-vm.md).

`task app:vm-verify-providers` (`scripts/vm-verify-providers.sh`) is its sibling
for native providers. After `task app`, it installs the signed bundle and, in
turn, three fixture bundles in the per-user provider root with their approval
record: the approved same-team fixture is `ACTIVE` and serves its field to a
client holding `fixture:read`; an ad-hoc signed one is `REJECTED` and one
demanding framework minor 99 is `INCOMPATIBLE`, each with a diagnostic, no
fixture field in introspection, no image mapped, and management still
answering. It records the bundle's empty entitlements, the framework's signature
inside the bundle and the images the process mapped. Evidence:
[docs/verification/signed-app-provider-vm.md](docs/verification/signed-app-provider-vm.md).

## Dependencies

Each is chosen from its repository and manifest at the pinned release, not from
memory. All support macOS 10.15 or later and Linux.

| Library | Use | Why |
|---|---|---|
| [GraphQLSwift/GraphQL](https://github.com/GraphQLSwift/GraphQL) 4.2 | Execution engine | Separate `parse`/`validate`/`execute`, full introspection, custom scalars, schemas from SDL with settable per-field resolvers, async `Sendable` resolvers. |
| [swift-nio](https://github.com/apple/swift-nio) 2.103 | HTTP listener | Direct control of the HTTP/1.1 rules the contract fixes. Koine does not use Hummingbird 2, because it adds a router and a dozen packages this one endpoint does not use. |
| [GRDB.swift](https://github.com/groue/GRDB.swift) 7.11 | Grant store | SQLite transactions and migrations with a maintained Swift 6 API. |
| [swift-crypto](https://github.com/apple/swift-crypto) 5.0 | SHA-256 | CryptoKit's API without binding the core to Apple platforms. |

`KoineCore` is not built or tested on Linux; its imports are Foundation, GraphQL
and Crypto only.

## License

Apache License 2.0 — see [LICENSE](LICENSE).
