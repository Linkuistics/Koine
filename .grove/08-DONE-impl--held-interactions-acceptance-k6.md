# held-interactions-acceptance-k6

## Goal

Accept held interactions on the signed input bundle with the N pairs. The new
host loads input 1.1.0, and the released 0.8.0 host refuses it before load.

## Context

- The precedent is the acceptance of app input. See
  `docs/verification/app-input-compatibility.md` and
  `docs/verification/desktop-pointer-media-compatibility.md`. The second shows
  a released host that refuses a bundle for a host feature that it lacks.
- `task compat:released-0.7.0` shows how the pairs build a released host from
  its tag.
- Input 1.1.0 needs framework minor 2. It also requires the host features
  `input-disclosures-v1` and `grant-bound-lifetimes-v1`.
- `hold-lifecycle-k5` left the input pairs of `scripts/verify-compat-pairs.py`
  on input 1.0.0, so five of their checks fail.
- `held-interactions-vm-k10` owns the V run, and `held-interactions-host-k11`
  owns the H test.

## Done when

- The compatibility pairs pass. The new host loads the signed input bundle,
  and the released 0.8.0 host refuses it before load.
- A verification record holds the procedure, the evidence and what the run
  does not claim.
- The trace rows link the evidence.
- The leaf lists each case that the N pairs defer, for the release leaf to
  file.

## Notes

- The released 0.8.0 tree builds from tag `v0.8.0`, never from this working
  tree.

## Decisions (running log)

- **The acceptance splits into three flat siblings.** This leaf keeps the N
  pairs. `held-interactions-vm-k10` takes the V run, and
  `held-interactions-host-k11` takes the H test. Each seam has its own
  instrument and its own verification record, as the acceptance of app input
  had. The V run needs a new VM script for two routes, and the H test waits for
  Antony's schedule. So the three do not fit one session. They share the
  purpose of the root brief, so they stay siblings under it, and no node earns
  its own context.
- **The released 0.8.0 host gets a tree of its own.** `scripts/released-0.8.0.json`
  pins tag `v0.8.0`, and `task compat:released-0.8.0` builds it. The pair
  builder adds its input 1.0.0 and menus 1.0.0, so a 0.8.0 case holds the four
  bundles of the 0.8.0 application. The 0.8.0 catalogue enables input, so the
  headless host reads the bundle, and no selection host is needed.
- **The refusal names the framework, not a feature.** The released loader
  checks the framework minor before the features, so input 1.1.0 is
  `framework-incompatible`. The G test in `InputHoldTests` already holds the
  refusal by `input-disclosures-v1` alone. So the pairs add no variant that
  lies about its minimum minor.
- **The per-user case uses a variant that states `first-party-selection-v1`.**
  A published per-user update must state it. Without it, the released host
  refuses the bundle by the selection rule before it reads the minor.
  `state_feature_in_input` in `scripts/first-party-update-lib.sh` builds the
  variant, as the desktop pairs do.
- **The new-host input pair holds the Koine 0.9.0 profile.** This tree no longer
  ships input 1.0.0, so the 0.7.0 profile cannot hold. The pair bundles the four
  providers of 0.9.0, like the menus pair. Its controls change an input
  description and pin another input release, so it checks the input text.
- **The N pairs pass.** `task compat:verify` ran 57 cases with no failed check,
  and no subject moved. The first `compat:workspace-subjects` failed on a
  timing test of the retained tree, and a second run alone passed. The record
  `docs/verification/held-interactions-compatibility.md` holds both runs.
- **No adversarial review follows this leaf.** It adds evidence and no design.
  The V run and the H test follow with independent witnesses.

## Deferred cases, for the release leaf to file

- `compat:workspace-subjects` can fail on the retained 1.0.0 test
  `anEarlierCoreDeadlineAnswersTheWholeRequestAndNoLaterRevealBegins` under
  load. Its engine gives every request, the grant creation included, a
  deadline of 150 ms. The step runs that tree unedited. The record names the
  run.
