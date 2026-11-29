# Menus 1.0.0: binary compatibility

This record is the N seam of the app menu bar. Koine 0.8.0 bundles menus
release 1.0.0, its first menus provider. The released Koine 0.7.0 seals a
catalogue that keeps the menus slot reserved-only, so it cannot load a menus
bundle from either root. The record shows these results:

- This tree's host loads this tree's menus 1.0.0 bundle beside desktop 1.0.2,
  input 1.0.0 and workspace 1.0.2, and it serves the Koine 0.8.0 profile.
- The released 0.7.0 headless host refuses the same bundle before load when
  the bundle is in its sealed root.
- The released 0.7.0 signed selection host refuses an approved per-user menus
  bundle before load. The menus entry of its sealed catalogue is the entry of
  the 0.7.0 application.

In each refusal, the released host keeps its bundled providers selected, and it
offers no menus capability.

The contract is "Reserved identities" in [the machine contract](../specs/machine.md).
A reserved-only catalogue entry cannot load from either root. The record of
input 1.0.0, which used the same method against Koine 0.6.0, is
[app-input-compatibility.md](app-input-compatibility.md).

## Procedure

```sh
task compat                         # compat:build, compat:verify, then compat:workspace-subjects, in debug
task compat:released-0.7.0          # only the released Koine 0.7.0 tree
```

`task compat:released-0.7.0` builds the released Koine 0.7.0 from tag `v0.7.0`.
The pin `scripts/released-0.7.0.json` names the commit. The build extracts that
revision into a tree of its own under `.build/compat/<configuration>/released-0.7.0`.
That revision's own scripts build it. The tree holds the 0.7.0 headless host,
its framework, and its sealed desktop 1.0.2 and workspace 1.0.2 bundles.

`scripts/build-compat-pairs.sh` builds this tree in a copy of its own. It seals
and approves this tree's menus 1.0.0 as the application seals it. It also runs
three scripts of the released 0.7.0 tree in that tree, unedited:

1. The input build gives the 0.7.0 input 1.0.0 bundle, which the 0.7.0 tree
   seals and approves. So the sealed root of the bundled case holds the three
   bundles of the 0.7.0 application.
2. The selection host build gives the 0.7.0 selection host.
3. The host assembly signs that host as the "production" host of the 0.7.0
   selection acceptance. That host carries the 0.7.0 desktop and workspace
   bundles.

`scripts/verify-compat-pairs.py` puts the pairs together at run time. Each case
starts one host over a temporary data directory. The case drives the host over
loopback HTTP with a grant. The script digests every host, framework, catalogue
and provider binary before and after the run, and it fails when one changed.

## Why two released hosts

The released 0.7.0 headless host builds its catalogue from the approval
records beside its sealed root. The sealed root holds the 0.7.0 desktop, input
and workspace bundles with their records, as the 0.7.0 application designates
them. The case puts the menus bundle beside them with no record. So that
catalogue designates desktop, input and workspace alone, as the catalogue of
the 0.7.0 application does.

That host has no reserved-only menus entry, so it cannot hold the per-user
case. It would treat a per-user menus bundle as an ordinary provider. The
signed selection host reads a sealed catalogue with the reserved-only menus
entry, as the 0.7.0 application reads it. So the per-user case runs there.

## The catalogue of the selection host

The 0.7.0 tree defines its "production" host with the input entry reserved-only.
At 0.7.0, the purpose of that host was the selection of desktop and workspace,
so it holds no input bundle. No host of the 0.7.0 tree carries the shipped
catalogue verbatim, and the released tree stays unedited.

So the per-user case checks the sealed catalogue of the host against
`App/ProviderCatalogue.json` at `v0.7.0`, and two checks hold:

- The menus entry is the shipped entry, with the identifier and the prefix
  alone, which is reserved-only.
- The catalogue is the shipped catalogue with the four enabling fields of the
  input entry removed. No other entry differs.

So the refusal of menus comes from the same menus entry as in the 0.7.0
application. Each check turned red against a mutated copy of the sealed
catalogue. The first copy enabled the menus entry, and the second changed the
prefix of the iTerm entry.

## The cases

| Case | Host | Bundles | Expected result |
|---|---|---|---|
| The new bundle in the new host | This tree's host | This tree's desktop 1.0.2, input 1.0.0, menus 1.0.0 and workspace 1.0.2, bundled | The four providers are `ACTIVE`, `BUNDLED` and `SELECTED`. The served schema, digest and candidate rows hold `core-desktop-input-menus-workspace-extension-host`. The host maps the menus image from its staging. |
| In the sealed root of the released 0.7.0 | Released 0.7.0 headless host | The 0.7.0 desktop 1.0.2, input 1.0.0 and workspace 1.0.2 with their records. This tree's menus 1.0.0, with no record | Menus 1.0.0 `REJECTED`, `unexpected-bundled-candidate`. The host maps no menus image. |
| Per-user in the released 0.7.0 | Released 0.7.0 signed selection host | Its own sealed catalogue, desktop 1.0.2 and workspace 1.0.2. This tree's menus 1.0.0, approved per user | Menus 1.0.0 `REJECTED`, `reserved-only`. The host maps no menus image. |

In each refusal, these checks also hold:

- The candidate rows are exactly the rows of the table.
- The menus row carries a diagnostic.
- The host offers no menus capability.
- The schema rejects a query of `menusTarget`, a read that menus 1.0.0 adds.
- The bundled desktop 1.0.2 still answers a read.
- In the sealed root case, the bundled input 1.0.0 still answers a read.

The new-host case has two controls of its conformance check. The same check
must fail against a design text with one menus description changed. It must
also fail against a profile that pins another menus release.

The new-host case is also the control of the image check. The same function
that lists the mapped menus images must find one image in the new host. So an
empty list in a refusal comes from the refusal and not from a broken
instrument.

## Run record

The run took place on 2026-11-29, in debug, on macOS 27.2.1 (26B131), arm64.
The tools were Apple Swift 6.4.2, Xcode 27.2 (27B52) and Task 3.54.0. The
bundles and the selection host carry the signature of Developer ID Application,
Team ID TA43A4RUP3. The released tree came from tag `v0.7.0`, commit
`fd0686960a16`.

`compat:verify` ran 48 cases with no failed check, and no subject binary
changed during the run. `compat:workspace-subjects` also passed, and the whole
`task compat` took 9 minutes. The three menus cases gave these results:

| Case | Observed |
|---|---|
| The new bundle in the new host | Desktop 1.0.2, input 1.0.0, menus 1.0.0 and workspace 1.0.2 were `ACTIVE`, `BUNDLED`, `SELECTED`, with no reason. The host offered `menus:read` and `menus:control`. An absent process gave a null `menusTarget` with no error. The host mapped one menus image, from its staging, with the bytes of the sealed bundle. `KoineConformance` reported `CONFORMANT` against `desktop-input-menus-workspace-schema-extension-host.graphql` and the profile. Both controls failed as the check requires. |
| In the sealed root of the released 0.7.0 | "Menus.koineprovider is not a bundle this Koine's catalogue designates. The application's sealed root holds the designated bundles only, and an unexpected one never replaces a designated bundle." The host mapped no menus image, and it offered no menus capability. A query of `menusTarget` got HTTP 400: "Cannot query field "menusTarget" on type "Query". Did you mean "inputTarget"?" Desktop 1.0.2 and input 1.0.0 answered a read. |
| Per-user in the released 0.7.0 | "menus is reserved for a provider Koine has not shipped yet; it cannot load from either root." The host mapped no menus image, and it offered no menus capability. The schema rejected `menusTarget`. Desktop 1.0.2 answered a read. Both catalogue checks held. |

The new-host case is the control of the refusals. The same bundle is `ACTIVE`
in a host whose catalogue enables menus. So the refusals come from the 0.7.0
catalogue and not from the bundle.

`.build/compat/debug/results.json` holds every observation of the run. The
SHA-256 prefixes of the menus subjects are below.

| Subject | SHA-256 prefix |
|---|---|
| This tree's menus 1.0.0 image | `bedcb81e0c2e` |
| This tree's menus 1.0.0 manifest | `35e2ba4bac1b` |
| The released 0.7.0 headless host | `2670c293faf3` |
| The released 0.7.0 framework | `d1c6988e7cf9` |
| The released 0.7.0 selection host | `819f91c858f5` |
| The sealed catalogue of that selection host | `2f605b69c1f4` |
| The released 0.7.0 desktop 1.0.2 image | `5f81eb0f4885` |
| The released 0.7.0 input 1.0.0 image | `1d26fedbc2a4` |
| The released 0.7.0 workspace 1.0.2 image | `fd29f3c0a564` |

## What this does not claim

- **The notarised application.** The hosts here are headless. The selection
  host carries a catalogue and a signature of the 0.7.0 tree, but it is not
  the notarised 0.7.0 download. The release checks of 0.8.0 run on the
  notarised build.
- **The shipped catalogue verbatim.** The selection host keeps input
  reserved-only, unlike the 0.7.0 application. The check above shows that
  this is the only difference.
- **A release configuration.** The run used debug builds.
- **Hosts before 0.7.0.** Every earlier release also keeps menus
  reserved-only. The run tested the released 0.7.0 alone, because that is the
  release a user updates from.
