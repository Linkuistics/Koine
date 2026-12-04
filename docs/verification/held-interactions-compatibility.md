# Input 1.1.0: binary compatibility

This record is the N seam of held interactions. Koine 0.9.0 bundles input
release 1.1.0, which serves the five hold operations. The bundle needs provider
framework 1.2. It also requires the host features `grant-bound-lifetimes-v1`
and `input-disclosures-v1`.

This tree's host supplies framework 1.2 and advertises both features. The
released Koine 0.8.0 host supplies framework 1.1, and it advertises neither
feature. The record shows these results:

- This tree's host loads this tree's input 1.1.0 bundle beside desktop 1.0.2,
  menus 1.0.0 and workspace 1.0.2, and it serves the Koine 0.9.0 profile.
- The released 0.8.0 host refuses the same bundle before it loads, when the
  bundle replaces the host's own input 1.0.0 in its sealed root.
- The released 0.8.0 host also refuses an approved per-user input 1.1.0 before
  it loads. It keeps its bundled input 1.0.0 selected.
- The released 0.6.0 hosts still refuse input 1.1.0 before load, as they
  refused input 1.0.0.

The contract is "Versions and composition" under "Holds" in
[the app input spec](../specs/app-input.md). The framework side is
"Grant-bound lifetimes" in [the machine contract](../specs/machine.md), and
[binary-compatibility.md](binary-compatibility.md) holds the framework pairs of
minor 2. The record of input 1.0.0 is
[app-input-compatibility.md](app-input-compatibility.md).

## Procedure

```sh
task compat                         # compat:build, compat:verify, then compat:workspace-subjects, in debug
task compat:released-0.8.0          # only the released Koine 0.8.0 tree
```

`task compat:released-0.8.0` builds the released Koine 0.8.0 from tag `v0.8.0`.
The pin `scripts/released-0.8.0.json` names the commit. The build extracts that
revision into a tree of its own under `.build/compat/<configuration>/released-0.8.0`.
That revision's own scripts build it. The tree holds the 0.8.0 headless host,
its framework, and its sealed desktop 1.0.2 and workspace 1.0.2 bundles.

`scripts/build-compat-pairs.sh` then builds the input 1.0.0 and menus 1.0.0
bundles of the released tree, with that tree's own build definitions. So the
sealed root of a 0.8.0 case holds the four bundles of the 0.8.0 application.

The script also builds this tree in a copy of its own. It seals and approves
this tree's input 1.1.0 as the application seals it. It also builds a per-user
variant of that bundle. The variant changes one descriptor line and one
manifest entry: both state `first-party-selection-v1`, which a per-user update
must state. Without it, the released host would refuse the per-user bundle by
that rule, before it read the framework minor.

`scripts/verify-compat-pairs.py` puts the pairs together at run time. Each case
starts one host over a temporary data directory. The case drives the host over
loopback HTTP with a grant. The script digests every host, framework and
provider binary before and after the run, and it fails when one changed.

## Why the refusal names the framework

The released 0.8.0 loader checks the manifest before it maps any code. It
checks the framework major, then the framework minor, then the required
features. Input 1.1.0 declares minimum minor 2, so the minor check refuses it
first, with the reason `framework-incompatible`. The missing features would
refuse it too, but that check never runs.

So this run shows the refusal by the framework minor. The refusal by
`input-disclosures-v1` alone is a G case. `InputHoldTests` load the real input
bundle in a host without that feature, and the host refuses it. The pairs
`grant-bound-feature-only` of [binary-compatibility.md](binary-compatibility.md)
show the refusal by `grant-bound-lifetimes-v1` alone in the released 0.7.0
host.

## The cases

| Case | Host | Bundles | Expected result |
|---|---|---|---|
| The new bundle in the new host | This tree's host | This tree's desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2, bundled | The four providers are `ACTIVE`, `BUNDLED` and `SELECTED`. The served schema, digest and candidate rows hold `core-desktop-input-menus-workspace-extension-host`. The schema serves `InputHoldReceipt`. The host maps the input image from its staging. |
| Bundled in the released 0.8.0 | Released 0.8.0 headless host | The 0.8.0 desktop 1.0.2, menus 1.0.0 and workspace 1.0.2. This tree's input 1.1.0 in place of the 0.8.0 input 1.0.0, each with its record | Input 1.1.0 `INCOMPATIBLE`, `framework-incompatible`. The input slot is `UNAVAILABLE`. The host maps no input image, and it offers no input capability. |
| Per-user in the released 0.8.0 | Released 0.8.0 headless host | The four bundles of the 0.8.0 application with their records. The per-user variant of this tree's input 1.1.0, approved per user | Input 1.1.0 `INCOMPATIBLE`, `framework-incompatible`. Input 1.0.0 stays `SELECTED`, with `selected-with-refusals`. The host maps the 0.8.0 input image alone. |
| In the sealed root of the released 0.6.0 | Released 0.6.0 headless host | The 0.6.0 desktop 1.0.2 and workspace 1.0.2 with their records. This tree's input 1.1.0, with no record | Input 1.1.0 `REJECTED`, `unexpected-bundled-candidate`. The host maps no input image. |
| Per-user in the released 0.6.0 | Released 0.6.0 signed selection host | Its own sealed catalogue, desktop 1.0.2 and workspace 1.0.2. This tree's input 1.1.0, approved per user | Input 1.1.0 `REJECTED`, `reserved-only`. The host maps no input image. |

In each refusal by the 0.8.0 host, these checks also hold:

- The candidate rows are exactly the rows of the table.
- The diagnostic of input 1.1.0 names framework 1.2 and the 1.1 that the host
  supplies.
- The host maps one framework image, its own.
- The schema does not serve `InputHoldReceipt`, a type that input 1.1.0 adds.
- The bundled desktop 1.0.2 and menus 1.0.0 still answer a read.
- In the per-user case, input 1.0.0 still answers a read, and the host offers
  both input capabilities.

The new-host case has two controls of its conformance check. The same check
must fail against a design text with one input description changed. It must
also fail against a profile that pins another input release.

The new-host case is also the control of the image check. The same function
that lists the mapped input images must find one image in the new host. In the
per-user case, it must find the 0.8.0 input image. So an empty list in the
bundled case comes from the refusal and not from a broken instrument.

## Run record

The run took place on 2026-12-05, in debug, on macOS 27.2.1 (26B131), arm64.
The tools were Apple Swift 6.4.2, Xcode 27.2 (27B52) and Task 3.54.0. The
bundles carry the signature of Developer ID Application, Team ID TA43A4RUP3.
The released tree came from tag `v0.8.0`, commit `ea0ef61e626e`.

`task compat:verify` ran 57 cases with no failed check, and no subject binary
changed during the run. The five input cases gave these results:

| Case | Observed |
|---|---|
| The new bundle in the new host | Desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2 were `ACTIVE`, `BUNDLED`, `SELECTED`, with no reason. The host offered `input:read` and `input:control`. An absent process gave a null `inputTarget` with no error, and the schema served `InputHoldReceipt`. The host mapped one input image, from its staging, with the bytes of the sealed bundle. `KoineConformance` reported `CONFORMANT` against `desktop-input-menus-workspace-schema-extension-host.graphql` and the profile. Both controls failed as the check requires. |
| Bundled in the released 0.8.0 | Input 1.1.0 was `INCOMPATIBLE`, `framework-incompatible`: "The provider requires provider framework 1.2 or later; this Koine supplies 1.1." The input slot was `UNAVAILABLE`, `no-eligible-candidate`. The host mapped its own framework image and no input image. It offered no input capability, and `InputHoldReceipt` was null in the schema. Desktop 1.0.2 and menus 1.0.0 answered a read. |
| Per-user in the released 0.8.0 | Input 1.1.0 was `INCOMPATIBLE`, `framework-incompatible`, with the same diagnostic. Input 1.0.0 stayed `ACTIVE`, `BUNDLED`, `SELECTED`, with `selected-with-refusals`. The host mapped one input image, the 0.8.0 input 1.0.0, from its staging. It offered both input capabilities, and `inputTarget` answered. `InputHoldReceipt` was null in the schema. Desktop 1.0.2 and menus 1.0.0 answered a read. |
| In the sealed root of the released 0.6.0 | Input 1.1.0 was `REJECTED`, `unexpected-bundled-candidate`, with the diagnostic of the input 1.0.0 run. The host mapped no input image, offered no input capability, and refused a query of `inputTarget` with HTTP 400. Desktop 1.0.2 answered a read. |
| Per-user in the released 0.6.0 | Input 1.1.0 was `REJECTED`, `reserved-only`: "input is reserved for a provider Koine has not shipped yet; it cannot load from either root." The host mapped no input image, offered no input capability, and refused a query of `inputTarget` with HTTP 400. Desktop 1.0.2 answered a read. |

The new-host case is the control of the refusals. The same bundle is `ACTIVE`
in a host that supplies framework 1.2. So the refusals come from the released
hosts and not from the bundle.

`.build/compat/debug/results.json` holds every observation of the run. The
SHA-256 prefixes of the input subjects are below.

| Subject | SHA-256 prefix |
|---|---|
| This tree's input 1.1.0 image | `5fde1068a33c` |
| This tree's input 1.1.0 manifest | `d3446694baa7` |
| The per-user variant image | `e32d0385646a` |
| The per-user variant manifest | `dc4fa661f2d4` |
| The released 0.8.0 headless host | `4dadfadfb21e` |
| The released 0.8.0 framework | `d15b90ab0cee` |
| The released 0.8.0 input 1.0.0 image | `73e52fcf3b2c` |
| The released 0.8.0 menus 1.0.0 image | `c00b47c71622` |
| The released 0.8.0 desktop 1.0.2 image | `130b23762ad6` |
| The released 0.8.0 workspace 1.0.2 image | `6a078a31c008` |

### The retained workspace subjects

`task compat` runs `compat:workspace-subjects` after the pairs. In the first
run, that step failed. Two tests of the retained 1.0.0 suites failed. The
first, `theSignedBundleLoadsBesideDesktopFromTheInApplicationRoot`, is the one
assertion that names release 1.0.0, and the step expects it to fail. The second
was `anEarlierCoreDeadlineAnswersTheWholeRequestAndNoLaterRevealBegins`.

The second failure was in the grant creation that starts the test. The test
sets an execution deadline of 150 ms for every request of its engine, and the
grant creation did not finish within that deadline. The suite took 8.9
seconds in that run. A second run of `task compat:workspace-subjects` alone
took 4.5 seconds, and only the expected assertion failed. The step then
passed.

So the second failure is a timing flake of the retained tree's own test under
load. The step runs that tree unedited, so this leaf does not change the test.
The release leaf files it as an issue.

## What this does not claim

- **The notarised application.** The hosts here are headless. The release
  checks of 0.9.0 run on the notarised build.
- **A release configuration.** The run used debug builds.
- **The refusal by a host feature alone.** The released 0.8.0 host refuses
  input 1.1.0 by the framework minor before it reads the features. A G test
  holds the refusal by `input-disclosures-v1` alone.
- **Hosts other than 0.8.0 and 0.6.0.** The released 0.7.0 host also supplies
  framework 1.1, and it lacks both features. The run tested 0.8.0, because that
  is the release a user updates from.
- **A hold.** No case starts a hold. The V run and the H test own the walks.
