# Provider framework: binary compatibility pairs

This record is the "Native binary interface" seam of `docs/specs/machine.md`. It
covers what the same-build suites cannot show. A compiled provider and a compiled
host come from different framework revisions, and neither is built against the
other. They must load and work together. The host refuses each pair that it must
refuse before any code of the provider runs. The same-build cases stay in
`ProviderLoaderTests`: bundled duplicate frameworks, collisions, architecture,
dependency closure and staging.

## Procedure

```sh
task compat                         # compat:build, compat:verify, then compat:workspace-subjects, in debug
CONFIGURATION=release task compat   # the same in release
task compat:baseline                # only the released side: the pre-extension host, framework, fixtures and desktop provider
```

The procedure needs the signing identity of `scripts/signing-env.sh`, `rsync` and
`python3`. Nothing starts `Koine.app` or touches
`~/Library/Application Support/Koine`. Each case runs a headless host over a
temporary data directory.

`scripts/build-compat-pairs.sh` builds two independent revisions under
`.build/compat/<configuration>/`. Each revision has its own tree and its own
build directory. The same `scripts/build-compat-tree.sh` builds each tree, and it
runs the scripts of that tree as `task test` does.

| Tree | Framework | What it builds |
|---|---|---|
| `baseline` | 1.0. It is the **released** revision, tag `v0.1.0`, or the revision that `KOINE_BASELINE_REVISION` names. `scripts/build-baseline-host.sh` extracts it from the repository. It is never this tree with edits. | The `KoineCompatibilityHost` of that release, its staged framework, its fixture, its loader variants and its sealed desktop provider. |
| `newer` | 1.2. It is this working tree, which serves `additional-capabilities-v1` and `grant-bound-lifetimes-v1`. | The same items from these sources, and the `KoineConformance` tool. |
| `later` | — | Later revisions of the fixture from the source of the newer tree. Each is compiled against the framework that its name states, as the next table shows. |
| `released-0.7.0` | 1.1. It is the released Koine 0.7.0, tag `v0.7.0`. `scripts/build-retained-workspace.sh` (`task compat:released-0.7.0`) extracts it. It is never this tree with edits. | The host and the framework of that release, and its sealed providers. The framework is the plugin SDK of one `later` fixture, and the host is the old host of minor 1. |
| `workspace-1.0.0` | 1.1. It is the pinned revision of [the retained workspace 1.0.0 bundle](retained-workspace-baseline.md). `scripts/build-retained-workspace.sh` (`task compat:workspace-baseline`) extracts it. It is never this tree with edits. | The host, the framework and the fixtures of that revision, and its sealed desktop and workspace providers, which it keeps apart in `bundled/`. |

The workspace provider has pairs of its own, built beside these. This tree's
1.0.1 pairs with the retained 1.0.0 in the host of that revision. So does the
same source stating `first-party-selection-v1`, because an earlier host requires
that feature of a per-user update. The same driver checks them in its workspace
cases, and [workspace-compatibility.md](workspace-compatibility.md) records them.

The `later` fixtures come from one source, with compile flags and manifest edits:

| Case | Compiled against | Manifest | Descriptor |
|---|---|---|---|
| `revision2` | 1.0 | minor 0, no feature | no feature |
| `revision2-built-against-newer` | 1.2 | minor 0, no feature | no feature |
| `additional` | 1.2, uses `additionalRequirements` | minor 1, `additional-capabilities-v1` | the feature |
| `additional-feature-only` | 1.2, as `additional` | minor 0, `additional-capabilities-v1` | the feature |
| `additional-undeclared` | 1.2, as `additional` | minor 1, no feature | no feature |
| `additional-manifest-omits` | 1.2, as `additional` | minor 1, no feature | the feature |
| `additional-built-against-1.1` | 1.1 of Koine 0.7.0, as `additional` | minor 1, `additional-capabilities-v1` | the feature |
| `grant-bound` | 1.2, implements `grantEnded(_:)` | minor 2, `grant-bound-lifetimes-v1` | the feature |
| `grant-bound-feature-only` | 1.2, as `grant-bound` | minor 1, `grant-bound-lifetimes-v1` | the feature |

The `additional` variants also carry one field that the plain fixture lacks:
`fixtureRenameItemChecked` (`Fixtures/FixtureProvider/additional.graphql`). It is
a control action that also requires `fixture:read`.

The `grant-bound` variants
carry three fields of their own (`Fixtures/FixtureProvider/grant-bound.graphql`).
`fixtureGrantScope` serves the scope of the request, and `fixtureEndedScopes`
serves each scope of a grant end. `fixtureRecordLifecycle` names a file, and the
fixture appends each later lifecycle call of the host to it. The build of the released
tree is reusable alone. A check that needs the pre-extension host runs
`task compat:baseline`, and it finds the host under
`.build/compat/<configuration>/baseline/products`.

`scripts/verify-compat-pairs.py` makes a pair only at run time. It copies the
bundle and the approval record of one tree into the per-user provider root of a
fresh data directory. Then it starts the host of the *other* tree over that
directory, with one host process for each case. The desktop case also gives the
new host a second directory in place of `Contents/PlugIns`. That directory holds
the desktop bundle of the released tree and its approval record, so `desktop`
loads as the bundled provider that its reservation names. The driver acts on the
host as a client does, over loopback HTTP with a grant.

The ready line of the host lists the `KoineProviderAPI` images that dyld mapped
into it. The initialiser log of the fixture shows whether any code of the bundle
ran. The driver digests every host, framework, provider and conformance-tool
binary before and after the run. It fails when one moved, and it writes every
observation to `results.json` beside the trees.

<!-- tc: off because this is the record of the run of 2026-09-30, a historical observation -->

## Observed

Run on 2026-09-30, debug, on macOS 26.6.2 (25G83), arm64, Apple Swift 6.4
(swiftlang-6.4.0.34.1), Xcode 27.0 (27A266a), Task 3.53.1, bundles signed by
Developer ID Application, Team ID TA43A4RUP3, every host and framework image at
`minos 26.0` and the fixture providers at `minos 13.0`: 24 cases, no failed check,
no binary changed during the run. The baseline was built from `v0.1.0`
(commit `ee4716130bbc`). The same recipe in release (`CONFIGURATION=release`) ran
24 cases with no failed check. The workspace pairs added later, 8 further cases, are recorded in [workspace-compatibility.md](workspace-compatibility.md#run-record).

| Pair | Result |
|---|---|
| **Old plugin, newer host.** The released fixture, compiled against 1.0, in the 1.1 host | `ACTIVE`; every check below |
| **Newer plugin, old host.** `revision2`, compiled against 1.0, declaring 1.0, in the released host | `ACTIVE`, serving revision 2's greeting; every check below |
| Control: `revision2` in the 1.1 host | `ACTIVE`; every check below |
| **Compiled against 1.1, declaring 1.0, old host.** `revision2-built-against-newer` in the released host | `ACTIVE`; every check below. See the section after these tables |
| Control: the same in the 1.1 host | `ACTIVE`; every check below |
| **The feature, working.** `additional` in the 1.1 host | `ACTIVE`; every check below, and the four below them |
| **The feature, old host.** `additional` in the released host | `INCOMPATIBLE`: "The provider requires provider framework 1.1 or later; this Koine supplies 1.0."; initializer log empty |
| **The feature alone, old host.** `additional-feature-only`, minimum minor 0, in the released host | `INCOMPATIBLE`: "The provider requires host features this Koine lacks: additional-capabilities-v1."; initializer log empty |
| **Undeclared use, new host.** `additional-undeclared` in the 1.1 host | `REJECTED`: "A field requires additional capabilities, and the descriptor does not declare additional-capabilities-v1."; the bundle was loaded (its initializer ran), no field of it is in the schema, no `fixture:` capability is offered |
| **The feature under a minimum minor that cannot carry it.** `additional-feature-only`, minimum minor 0, in the 1.1 host | `REJECTED` before any code loads: "The manifest requires additional-capabilities-v1 but declares framework minimum minor 0; the feature needs 1.1."; initializer log empty |
| **A descriptor declaring what its manifest does not.** `additional-manifest-omits` in the 1.1 host | `REJECTED`: "The provider's runtime descriptor disagrees with its manifest about its identifier, prefix or required features."; loaded, nothing served |
| **The existing desktop, new host.** The desktop provider built and sealed from the released sources against framework 1.0, bundled, in the 1.1 host | `ACTIVE`; both its capabilities offered; an absent process is an ordinary null without an error; the served schema equals `docs/design/desktop-schema-extension-host.graphql` with the served digest, and the one row served is the profile's pin (`desktop` 1.0.0, `BUNDLED`, `SELECTED`, no reason, naming itself), by the release's own `KoineConformance --profile` check, which the same run shows red against a design text with one description changed and against a profile pinning another release |

The four checks of the feature working, made in the `additional` pair, each
against grants created over HTTP by the host's own all-capability grant:

- **The set is enforced.** `fixtureRenameItemChecked` under a grant holding
  `fixture:control` alone is refused before any action, with HTTP 403 at the
  action's own alias path, `requiredCapability: fixture:read` and
  `requiredCapabilities: [fixture:control, fixture:read]` at `phase:
  authorization`, and the fixture's `renameItem` call count did not move.
- **A registration without the set is unchanged.** `fixtureRenameItem` under a read-only grant is
  refused with exactly the keys `kind`, `permissionClass`, `phase` and
  `requiredCapability`, and no `requiredCapabilities`.
- **With the whole set the action runs**, once.
- **No mocks.** These are the compiled fixture binary's registrations, read by the
  compiled host.

The checks of a working pair, each made in the pair:

- **Factory cast and observation startup.** `koineManagement.providers` reports
  the provider `ACTIVE` with its manifest's version: the principal class was
  found in the staged image, cast to `ProviderFactory`, its descriptor composed,
  and `start()` returned.
- **Shared framework identity.** The host maps exactly one `KoineProviderAPI`
  image, its own tree's; the plugin brought none and bound to it.
- **Resolution and owned values.** Lists, objects, null and references come out
  of the plugin and nested resolvers are handed the parent it returned; a
  reference and a string argument go in through a mutation; 400 overlapping
  resolutions from eight connections return equal trees and the host survives.
  `unavailable`, `failed` and `osPermission` failures arrive as their kinds.
- **Async resolution.** A resolve held inside the plugin stays suspended while
  another completes, then resumes and answers.
- **Cancellation.** `fixtureAwaitCancellation` returns only when its task is
  cancelled. At the 5-second execution deadline the caller is answered and the
  plugin then counts one cancellation seen. With a second call outstanding, the
  host's `stop()` returns (0–1 ms) and the process exits 0, which it can only do
  once the plugin's task has seen cancellation and finished.
- **Control.** The initializer log holds the staged image's path, so the same
  instrument that reads empty for a refusal is seen to read non-empty.

**The feature checks were watched to fail.** A copy of the new host's tree with
the registration's additional set replaced by an empty one, rebuilt and run
through the same recipe, failed all three enforcement checks (the refusal came
back HTTP 200, the resolver was called, and the action ran under a grant that
lacked the set). The unit and public-GraphQL cases in `AdditionalCapabilityTests`
were watched to fail the same way, and the copy was restored before the run above.

**The `stop` check was intermittent, and the released host still is.** The check asks
that a caller held in the plugin be answered before the host exits. It failed in
roughly one run in five of `task compat:verify` (`RemoteDisconnected('Remote end
closed connection without response')` on the held call, the host exiting 0 in 0
ms). The listener cleared a connection's `busy` flag after the handler returned
and before the response was written, and `stop()` closes every connection that is
not `busy`; with the held resolve cancelled, the handler returns at once and the
close landed in that gap. The current host keeps `busy` until the write completes,
and `ListenerStopOrderingTests` forces the order (it fails with the old order
restored). 25 consecutive `task compat:verify` runs passed all 100 `stop` checks
of the current host. The **released v0.1.0 host has the same ordering and still
has the defect**: in those 25 runs the `stop` check failed once, against the
baseline host and with the identical symptom, so a run of `compat:verify` can
still fail on the released side of a pair. That is a limit of the released
binary, not a regression.

Refused in the paired setting, released-tree variants in the 1.1 host and
newer-tree variants in the released host alike, each with an empty initializer
log, only the host's own framework image mapped, and no schema contribution:

| Case | State and diagnostic |
|---|---|
| Unsupported major | `INCOMPATIBLE`: requires provider framework major 2 |
| Unavailable minor | `INCOMPATIBLE`: requires provider framework 1.99 or later |
| Missing feature | `INCOMPATIBLE`: requires host features this Koine lacks: time-travel |
| Signed by an identity other than the approved one | `REJECTED`: signed by Team ID TA43A4RUP3, not by the approved identity, Team ID ZZZZZZZZZZ |
| Ad-hoc signed | `REJECTED`: it is ad-hoc signed, not by the approved identity |
| Unsigned | `REJECTED`: it is not signed |

<!-- tc: on -->

### A plugin is compiled against the oldest minor it declares

`docs/specs/machine.md` states the rule. A plugin built for an older host is
compiled against the oldest framework minor that it declares. Writing it without
newer declarations is not enough. A conformance compiled against a protocol
records the default implementation and the method descriptor of each requirement
that a newer minor added. The dynamic loader of an older host then refuses the
binary with "Symbol not found".

This repository saw the hazard. An earlier revision of this evidence simulated a
minor 1 with an overlay. The overlay added a defaulted `describeInstance()`
requirement to `Provider`. On 2026-09-21, the 1.0 host refused a provider
compiled against that overlay as `REJECTED`, and no initialiser ran.

That overlay is gone. The real minor 1 adds **no protocol requirement**. It adds
a type, an initialiser beside the retained one and a feature name. In the run of
2026-09-30, `revision2-built-against-newer` was the source and the manifest of
`revision2`, compiled against 1.1. It needed nothing that 1.1 added, so the
released 1.0 host ran it as `ACTIVE`, as the table above records.

The initialiser is why a plugin that uses `additionalRequirements` declares a
manifest minimum minor of 1. It calls a symbol that 1.0 lacks. The manifest
states that need, and the loader checks it before `dlopen`.

Minor 2 adds a protocol requirement, so the hazard is real again. It adds
`grantEnded(_:)` to `Provider`, with a default. A conformance compiled against
1.2 binds the descriptor of that requirement, whatever the manifest declares.
`revision2-built-against-newer` is now compiled against 1.2, and the released
1.0 host refuses it at `dlopen`, as the
[minor 2 pairs](#framework-minor-2-grant-bound-lifetimes) record. A plugin for an
older host is therefore compiled against the framework of that host.

## Framework minor 2: grant-bound lifetimes

Minor 2 adds `ResolutionRequest.grantScope`, `Provider.grantEnded(_:)` and the
host feature `grant-bound-lifetimes-v1` (docs/specs/machine.md, "Grant-bound
lifetimes"). The `grant-bound` fixture relies on the notice, and it declares the
feature with minimum minor 2. The pairs show both directions. An old host
refuses a provider that needs minor 2. The new host runs a provider of minor 1
unchanged.

| Pair | Expected result |
|---|---|
| `grant-bound` in the newer host | `ACTIVE`, with every check of a working pair and four more. Each request carries one random scope for its grant, which is no part of the grant identifier. After the revocation commits, the provider receives `grantEnded` once with that scope. A request of another grant reads the ended scope. The revoked grant gets 401. The orderly stop reaches the provider after the notice. |
| `grant-bound` in the released Koine 0.7.0 host | `INCOMPATIBLE`: "requires provider framework 1.2 or later; this Koine supplies 1.1". The initialiser log is empty. |
| `grant-bound` in the released baseline host | `INCOMPATIBLE`: "requires provider framework 1.2 or later; this Koine supplies 1.0". The initialiser log is empty. |
| `grant-bound-feature-only` in the released Koine 0.7.0 host | `INCOMPATIBLE`: "requires host features this Koine lacks: grant-bound-lifetimes-v1". The initialiser log is empty. |
| `grant-bound-feature-only` in the newer host | `REJECTED` before any code loads: "requires grant-bound-lifetimes-v1 but declares framework minimum minor 1; the feature needs 1.2". |
| `additional-built-against-1.1` in the newer host | `ACTIVE`, with every check of a working pair and the four checks of `additional-capabilities-v1`. |
| `additional-built-against-1.1` in the released Koine 0.7.0 host | The control: the same result in the host that the provider was built for. |
| `revision2-built-against-newer` in the released baseline host | `REJECTED`: "The dynamic loader refused". The initialiser log is empty. |
| `revision2-built-against-newer` in the newer host | The control: `ACTIVE`, with every check of a working pair. |

### Run record

The run was on 2026-12-05, in debug, with `task compat:build` and then
`task compat:verify`. It ran on macOS 27.2.1 (26B131), arm64, with Apple Swift
6.4.2 (swiftlang-6.4.2.1.9), Xcode 27.2 (27B52) and Task 3.54.0. The baseline
was `v0.1.0`, and the old host of minor 1 was the released Koine 0.7.0, tag
`v0.7.0`. The run had 55 cases. Each case in the table above passed every check,
and no binary changed during the run.

Five checks failed, all in the input pairs. Those pairs still pin input 1.0.0,
and this tree serves input 1.1.0 since `input-holds-k4`. The new host loads
input 1.1.0 as `ACTIVE`, and the released 0.6.0 host still refuses it before
load. But the pinned rows and the pinned profile differ. The acceptance of held
interactions owns the input pairs.

That acceptance moved the input pairs to input 1.1.0 and the Koine 0.9.0
profile, and it added the released 0.8.0 host. Its run passed 57 cases with no
failed check
([held-interactions-compatibility.md](held-interactions-compatibility.md)).

The two `additional-capabilities-v1` pairs
that this run named "built against 1.1" were built against 1.2. The driver now
names them so.

### What minor 2 costs an older host

Each provider of this tree is compiled against 1.2, so each binds the descriptor
of `grantEnded(_:)`. Input 1.1.0 declares minimum minor 2, so an older host
refuses it before load. The desktop, workspace and menus bundles of this tree
keep their manifests, which declare an older minimum minor. An older host that
receives one of them as a per-user update passes its manifest checks. Then its
dynamic loader refuses the bundle at `dlopen`, and no code of the bundle runs.
A first-party update for an older host must be compiled against the framework of
that host.

## Supported binary baseline

| | Baseline | How established |
|---|---|---|
| CPU architecture | arm64, the only one supported | `lipo -archs` on every host, framework and provider binary. Every pair ran on arm64. `ProviderLoaderTests` holds the refusal of a foreign or mismatched architecture by the loader. |
| Minimum OS | macOS 26.0 | `LC_BUILD_VERSION minos 26.0` in the hosts and the framework images of both revisions, from `platforms: [.macOS(.v26)]` in both packages. The fixture providers are built for 13.0, as test material (below). The supported matrix is macOS 26 on arm64: [latency-and-support-matrix.md](latency-and-support-matrix.md). |
| Swift runtime | The runtime of the OS, at `/usr/lib/swift` | `otool -L`: the framework and the providers link `libswiftCore` and `libswift_Concurrency` from `/usr/lib/swift`, and they embed no runtime. Every macOS 26 runtime is newer than the `minimumSwiftRuntime` of the manifests, 5.7. |
| Compiler | Swift 6.4, language mode 6 | The `swift-compiler-version` line of the emitted `.swiftinterface`. Swift 6.4 built both revisions and every provider. |
| Framework | Major 1, with minor 0 (released, 0.1.0), minor 1 (released, 0.7.0 among others) and minor 2 (this tree). Minor 1 carries the host feature `additional-capabilities-v1`, and minor 2 carries `grant-bound-lifetimes-v1`. | `HostCompatibility`, `koineHostFeatures` and the pairs above. |

<!-- tc: pending because the conversion has not reached this part of the document -->

## Scope of this evidence

The supported matrix is **macOS 26 on Apple Silicon**
([latency-and-support-matrix.md](latency-and-support-matrix.md)). The only
golden image is `testanyware-golden-macos-tahoe` on arm64, and Intel cannot be
virtualized on Apple Silicon at all, so an x86_64 claim would be unfalsifiable
here, not merely untested.

**Out of scope:**

- **x86_64 and universal binaries.** Koine is arm64 only, and says so. Nothing
  is built or run for Intel.
- **macOS 13 to 25.** The floor is macOS 26.0 in every Koine image — the host, the
  framework and the bundled desktop provider — and in both packages' platform
  declarations, `App/Info.plist` and `ProviderAPI/Info.plist`;
  `task check:minimum-os` keeps them together. At that floor
  `libswiftCompatibilitySpan` does not arise, and that is observed rather than
  argued. It is a toolchain back-deployment library for `Span`, and a host built
  for an older floor links it by `@rpath`: both `KoineCompatibilityHost` builds of
  2026-09-19, at `minos 13.0`, carry `@rpath/libswiftCompatibilitySpan.dylib` in
  `otool -L`, resolved through the run path `/usr/lib/swift`. Built at
  `minos 26.0`, `Koine.app`'s executable does not link it at all — the compiler
  has nothing to back-deploy to an OS whose own runtime has `Span` — and on macOS
  26 `/usr/lib/swift/libswiftCompatibilitySpan.dylib` is itself only a symlink to
  `libswiftCore.dylib`. Whether a signed build for an older OS must carry it is
  not a question any supported OS asks.
- **A different compiler on each side.** Both revisions are built by Swift 6.4.
  A provider built by another toolchain than its host is the spec's "building
  with a newer compiler alone does not prove it" case, and it is unproven: out
  of scope, not established. The resilient framework
  (`docs/adr/resilient-provider-framework.md`) is the mechanism meant to make it
  work; promising it would need a pair built by two toolchains.
<!-- tc: on -->

- **Distribution of older framework minors.** Each release ships one framework.
  Koine 0.1.0 shipped 1.0, Koine 0.7.0 shipped 1.1, and this tree has 1.2. The
  pairs above build all three and pair them. But each pair joins a released tree
  and an unreleased tree, on unsigned hosts. Nothing distributes an older minor
  to a plugin author beside 1.2. No run under the signed application spans two
  minors. The rule in "A plugin is compiled against the oldest minor it
  declares" stands, and it binds each release that adds a protocol requirement.

<!-- tc: pending because the conversion has not reached this part of the document -->

**Shown elsewhere:**

- **The signed application.** These hosts are unsigned SwiftPM executables
  without the hardened runtime, so library validation plays no part here. The
  Developer ID signed, hardened `Koine.app` loading an approved same-team provider
  is [signed-app-provider-vm.md](signed-app-provider-vm.md); the notarized build
  loading its bundled desktop provider and a quarantined same-team provider on a
  Gatekeeper-enforcing clone is [notarized-release-vm.md](notarized-release-vm.md).

**Open:**

- **A second real signing identity.** The mismatched identities here are an
  approval record naming another Team ID, an ad-hoc signature and no signature.
  No run in this repository uses a bundle signed by a different Developer ID
  team: it needs a second certificate, and
  [signed-app-provider-vm.md](signed-app-provider-vm.md) records that what the
  kernel does with a foreign-team image "is not exercised, by design". Koine's
  own approval check refuses such a bundle before `dlopen`, which is what the
  cases above show; the kernel's refusal behind it is unobserved.

## Native discovery applicability

Retained action-only and framework captures keep their exact subjects. The
[native discovery identities and posture](native-discovery-acceptance.md#exact-identities-and-posture)
define workspace 1.2.0/schema 1.1.0 and update 1.3.0/schema 1.1.0, independent
of action-only update 1.1.0/schema 1.0.1. New actual multi-image provider/host
loading, source/binary authority and GraphQL profiles remain pending; no older
capture or design SDL validation passes those subjects.
