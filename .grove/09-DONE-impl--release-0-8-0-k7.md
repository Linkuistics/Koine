# release-0-8-0-k7

## Goal

Release Koine 0.8.0 with the app menu bar through the Homebrew cask.

## Context

- The precedent is the commit of `release-0-7-0-k7`. It shipped Koine 0.7.0
  after six release checks on the notarised bundle, and it filed the deferred
  issues.
- The section "Release checks on the notarised bundle" of
  `docs/verification/app-input-vm.md` shows the checks.

## Done when

- The version is 0.8.0, and the bundle is notarised. The release checks pass
  on the notarised bundle.
- The tag and the GitHub release exist, the cask is bumped, and the Homebrew
  check passes.
- The menu bar checkbox in issue 11 is ticked.
- Each case that acceptance deferred is a GitHub issue. So is each review
  finding that does not break the happy path.

## Notes

- Antony approves each public step: the tag, the release, the cask bump and
  each issue.
- `menu-bar-acceptance-k6` left these for the release:
  - `task app:vm-verify-app-menus` is the V seam of 0.8.0, and
    `docs/verification/app-menus-acceptance-vm.md` holds its accepted run.
  - `scripts/vm-verify-disclosure.sh` and `scripts/vm-verify-app-input.sh`
    now expect the two menus disclosures among the served ones. No run has
    checked either change yet. The release run of the disclosure check is the
    first.
  - Two candidates for issues. In one run, Koine failed a read of Safari in the background
    after one element took more than 2 s, and the read again succeeded.
    Finder titles its path bar item by the front state, so a reference from a
    background read gives `CHANGED` in front.

## Decisions (running log)

**The release commit (2026-11-29).** The release commit is `ea0ef61e`,
"Release 0.8.0: Koine reads the menu bars of apps and presses their items". It
changes only the two version keys of `App/Info.plist`, as the 0.7.0 commit
did. A search of the code, the scripts and the manifests finds no other pin of
the application version.

**The signed bundle (2026-11-29).** `task app` built and signed the bundle.
`task check:provider-catalogue` passed with desktop, workspace, input and menus
enabled. `task check:minimum-os` passed.

**Notarisation stopped at the credential (2026-11-29).** `task app:notarize`
refused before it submitted anything. `xcrun notarytool history
--keychain-profile koine-notary` reports "No Keychain password item found for
profile: koine-notary", inside and outside the sandbox. The login keychain is
the only user keychain in the search list, and no `KOINE_NOTARY_PROFILE`
names another profile. The same profile served 0.7.0 on 2026-11-28. Koine is
never released without notarisation, so the release waits for Antony to store
the credential again.

**The notarised bundle (2026-11-29).** Antony said that the profile was
there, and the same probe then succeeded outside the sandbox. It had failed
outside the sandbox minutes before, so the keychain changed between the two
reads. Notarisation runs outside the sandbox. Apple accepted submission
`25bed2f6-9006-497c-89c7-c073d956dd9d`, and the ticket is stapled.
`task app:verify` passed with the assessment "Notarized Developer ID".

The CDHash is `9194a47a08c8b33b58f983db10aebcacc5e486d5`. The zip SHA-256 is
`4efbce2d33343fc3ced1eb5ce34fa8c85668ad07c81c5c0cedb841a200638bf3`. A copy of
the zip is in `.build/release-0.8.0`, because `task app` signs the bundle
again and drops the staple.

**The release checks (2026-11-29).** Six VM checks run on the notarised
bundle, as for 0.7.0. `app:vm-verify-app-menus` accepts the shipped build of
the new feature, in place of the app input check. The other five are
`app:vm-verify-release`, `app:vm-verify-grant-workflows`,
`app:vm-verify-notarized`, `app:vm-verify-disclosure` and
`app:vm-verify-menu-bar`. At most two clones run at once, and the leaf names
each clone `koine-080-<check>`. A runner records the CDHash and both zip
hashes before and after each run.

**The release platform check (2026-11-29).** `task app:vm-verify-release`
(`release-20261129T203026.log`, clone `koine-080-release`) passed on the
notarised bundle, with no NOT RUN step. The bundle had the recorded CDHash
before and after the run, and both zips had the recorded SHA-256.

**The grant workflow check (2026-11-29).** `task app:vm-verify-grant-workflows`
(`grant-workflows-20261129T203640.log`, clone `koine-080-grant-workflows`)
passed on the notarised bundle, with no NOT RUN step. The bundle had the
recorded CDHash before and after the run, and both zips had the recorded
SHA-256.

**The notarised check (2026-11-29).** `task app:vm-verify-notarized`
(`notarized-20261129T204225.log`, clone `koine-080-notarized`) passed, with no
NOT RUN step. Gatekeeper accepted the quarantined 0.8.0 bundle at first
launch. Its bundled desktop 1.0.2, input 1.0.0, menus 1.0.0 and workspace
1.0.2 were `ACTIVE`. Apple accepted the fixture provider as submission
`3b989c45-9d0e-4c5b-a0bc-8eb7b2a2ebeb` for this run. The bundle had the
recorded CDHash before and after the run, and both zips had the recorded
SHA-256.

**The disclosure check (2026-11-29).** `task app:vm-verify-disclosure`
(`disclosure-20261129T204534.log`, clone `koine-080-disclosure`) passed on the
notarised bundle on the first attempt, with no NOT RUN step. Koine served
eight disclosures, the two menus disclosures among them. So this run is the
first that checks the expected set that `menu-bar-acceptance-k6` widened in
`scripts/vm-verify-disclosure.sh`. The bundle had the recorded CDHash before
and after the run, and both zips had the recorded SHA-256.

**The menu-bar check (2026-11-29).** The attempt sets
`KOINE_VM_BASE=testanyware-golden-macos-27` and the Cellar paths of
TestAnyware 3.0.0 and `jq` 1.8.2, as the second 0.7.0 attempt did.
`task app:vm-verify-menu-bar` (`menu-bar-20261129T204910`, clone
`koine-080-menu-bar`) passed on the first attempt. The scenario exited 0
with "PASSED", and the transcript reports no NOT RUN step. The leaf stopped
the clone after the run. The bundle had the recorded CDHash before and after
the run, and both zips had the recorded SHA-256.

**The app menus check (2026-11-29).** `task app:vm-verify-app-menus`
(`app-menus-acceptance-20261129T203007.log`, clone `koine-080-app-menus`)
passed on the notarised bundle, in a clone of `koine-launchers-prepared` with
macOS 27.0.1 (26A434). The six app reads and the Apple menu read agreed with
the probe, and all 23 witnessed calls were passive. Eight presses acted. The
refusals gave `DISABLED`, `HAS_SUBMENU`, `CHANGED`, HTTP 403 and
`APPLE_MENU_ITEM` with no effect. About This Mac opened System Information
under both grants.

No permission dialog appeared, and the restart kept the
grants and their menus disclosures. The bundle had the recorded CDHash before
and after the run, and both zips had the recorded SHA-256. The repository
keeps the transcript in `docs/verification/app-menus-acceptance-vm/`.

The two candidates of acceptance recurred. The first background read of
Safari failed after 4,115 ms with "The app did not answer in time. Read
again." So this time the walk reached its deadline of 4 s. The read again
succeeded after 1,075 ms, and the run recorded the failure, as the script
allows. Finder listed a disabled "Hide Path Bar" in the background and "Show
Path Bar" in front, and the background reference gave `CHANGED` in front.

So all six release checks pass on the notarised 0.8.0 bundle. The app menus
check ran on macOS 27.0.1 (26A434), and the other five on macOS 27.2.1
(26B131), with TestAnyware 3.0.0.

**Publishing (2026-11-29).** Antony saw the two issue drafts, the release
notes and the publishing plan, and he chose "Publish all (Recommended)". The
leaf files the two issues. Then it publishes the tag `v0.8.0` on `ea0ef61e`,
the GitHub release and the cask update, and it upgrades the local
installation without opening it. After `task app:vm-verify-homebrew` passes,
it ticks "Menu bar" in #11. The other choices were the release without the
cask, the issues alone, or no publishing yet.

**The issues (2026-11-29).** The leaf filed two issues. #39 holds the read
that one slow element fails, with both Safari failures. #40 holds the path bar
item that Finder titles by the front state.

**Published (2026-11-29).** `jj tag set` and `jj git push --tag v0.8.0`
published a lightweight tag on `ea0ef61e`, as for 0.7.0. The GitHub release
"Koine 0.8.0" has the zip, and GitHub reports the recorded SHA-256 for it. Its
notes link #39 and #40 for the limits. The cask commit `3a26cbb` in
`Linkuistics/homebrew-taps` changes only the version and the SHA-256. The
fetch and the push passed `gh` as the credential helper for those commands
only.

`brew upgrade --cask linkuistics/taps/koine` replaced 0.7.0 with 0.8.0 in
`/Applications`. The installed bundle has the recorded CDHash, and Gatekeeper
accepts it as "Notarized Developer ID". Koine was not running, so the upgrade
quit nothing, and the leaf did not open it.

**The published cask (2026-11-29).** `task app:vm-verify-homebrew`
(`homebrew-20261129T223911.log`, clone `koine-080-homebrew`) passed on the
published cask, with no NOT RUN step. Homebrew installed 0.8.0 with its
quarantine intact, Gatekeeper accepted it as notarised, and Koine launched and
served. The uninstall and `--zap` removed it.

**Issue 11 (2026-11-29).** The leaf ticked "Menu bar" in #11 and changed
nothing else in the body. It sent the body through the API, and the stored
body equals the intended body byte for byte.

**The documents (2026-11-29).** `docs/verification/app-menus-acceptance-vm.md`
gains the section "Release checks on the notarised bundle" and keeps the
0.8.0 app menus transcript. Its non-claims name #39 and #40, and the
non-claim of a notarised bundle is gone. Its opening links the new section.

The README names 0.8.0 as the notarised release for its six release checks.
It also gains the sentence that links the two menus records, as for app
input. The trace row "Application menu bar" in
`docs/specs/workflow-providers.md` names the notarised run and links #39 and
#40.

`app-menus-compatibility.md` keeps its non-claim of the notarised build,
because the compatibility pairs did not run on it. The 0.7.0 leaf left the
same non-claim in `app-input-compatibility.md`. A sweep for a stale claim of
the 0.8.0 release checks finds only those two non-claims. The same sweep
finds the 0.7.0 non-claim of `app-input-host.md`, so the pattern matches.
`task check:docs` reports only a missing `.grove` target in
`ORDERING-PROVENANCE-RESULTS.md`, which `56bd78e0` wrote and this leaf did
not touch.

**No review leaf follows.** This leaf publishes a release from accepted work,
and it changes no code. The adversarial read of the design is `menu-bar-k8`.
So this leaf cuts no `review-impl` step.
