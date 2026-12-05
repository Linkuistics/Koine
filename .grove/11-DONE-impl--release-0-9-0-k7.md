# release-0-9-0-k7

## Goal

Release Koine 0.9.0 with held interactions through the Homebrew cask.

## Context

- The precedent is the commit of `release-0-8-0-k7` (02d73845). It shipped
  Koine 0.8.0 after six release checks on the notarised bundle, and it filed
  the deferred issues.
- The section "Release checks on the notarised bundle" of
  `docs/verification/app-menus-acceptance-vm.md` shows the checks.

## Done when

- The version is 0.9.0, and the bundle is notarised. The release checks pass
  on the notarised bundle.
- The tag and the GitHub release exist, the cask is bumped, and the Homebrew
  check passes.
- The held interactions checkbox in issue 11 is ticked.
- One issue holds declared client presentation. Another holds an acceptance
  run that crashes Koine during a hold. A third holds several open holds at
  once. A fourth holds a chord or a Space switch during a hold, which can
  release the held modifiers while the hold stays open. The limit "Other input
  operations act during a hold" of `docs/specs/app-input.md` states it.
- Each case that acceptance deferred is a GitHub issue. So is each review
  finding that does not break the happy path.
- One issue holds the failure of `MenusProviderTests.aStaleTargetIsUnavailable`
  on a host with Accessibility consent. The menus read refuses the Koine
  process by its process identifier before it checks the start instant. The
  running log of `input-holds-k4` holds the evidence.

## Notes

- Antony approves each public step: the tag, the release, the cask bump and
  each issue.
- Dia's four other rows stay with issue #7.

## Decisions (running log)

**The release commit (2026-12-05).** The release commit is `eba87c8e`,
"Release 0.9.0: Koine holds modifier keys in an app across several calls". It
changes only the two version keys of `App/Info.plist`, as the 0.8.0 commit
did. A search of the code, the scripts and the manifests finds no other pin of
the application version.

**The signed bundle (2026-12-05).** `task app` built and signed the bundle.
`task check:provider-catalogue` passed with desktop, workspace, input and menus
enabled. `task check:minimum-os` passed.

**The notarised bundle (2026-12-05).** Notarisation runs outside the sandbox,
as for 0.8.0. Apple accepted submission
`53684ece-84d3-490b-90b5-086e50a7ce6e`, and the ticket is stapled.
`task app:verify` passed with the assessment "Notarized Developer ID".

The CDHash is `f000ca8e40c8b478e7bf48dd98c868fef3fb5227`. The zip SHA-256 is
`6c5678c6b5b289a933a6917eb4e42c5ebbf3c802142b880fddcdf2d4edc35ecd`. A copy of
the zip is in `.build/release-0.9.0`, because `task app` signs the bundle
again and drops the staple.

**The release checks (2026-12-05).** Six VM checks run on the notarised
bundle, as for 0.8.0. `app:vm-verify-held-interactions` accepts the shipped
build of the new feature, in place of the app menus check. The other five are
`app:vm-verify-release`, `app:vm-verify-grant-workflows`,
`app:vm-verify-notarized`, `app:vm-verify-disclosure` and
`app:vm-verify-menu-bar`.

At most two clones run at once, and the leaf names
each clone `koine-090-<check>`. A runner records the CDHash and both zip
hashes before and after each run. The leaf builds the witness fixtures once
before the first pair, because two checks build the window probe into one
directory.

**The release platform check (2026-12-05).** `task app:vm-verify-release`
(`release-20261205T132703.log`, clone `koine-090-release`) passed on the
notarised bundle in macOS 27.2.1 (26B131), with no NOT RUN step. The bundle
had the recorded CDHash before and after the run, and both zips had the
recorded SHA-256.

**The grant workflow check (2026-12-05).** `task app:vm-verify-grant-workflows`
(`grant-workflows-20261205T133415.log`, clone `koine-090-grant-workflows`)
passed on the notarised bundle in macOS 27.2.1 (26B131), with no NOT RUN
step. The bundle had the recorded CDHash before and after the run, and both
zips had the recorded SHA-256.

**The notarised check (2026-12-05).** `task app:vm-verify-notarized`
(`notarized-20261205T134059.log`, clone `koine-090-notarized`) passed in macOS
27.2.1 (26B131), with no NOT RUN step. Gatekeeper accepted the quarantined
0.9.0 bundle at its first start. Its bundled desktop 1.0.2, input 1.1.0, menus
1.0.0 and workspace 1.0.2 were `ACTIVE`. Apple accepted the fixture provider
as submission `552e2a9d-62a2-4e83-b904-e0f752a14c9a` for this run. The bundle
had the recorded CDHash before and after the run, and both zips had the
recorded SHA-256.

**The disclosure check (2026-12-05).** `task app:vm-verify-disclosure`
(`disclosure-20261205T134446.log`, clone `koine-090-disclosure`) passed on the
notarised bundle in macOS 27.2.1 (26B131), with no NOT RUN step. Koine served
eight disclosures, the two input disclosures among them. The bundle had the
recorded CDHash before and after the run, and both zips had the recorded
SHA-256.

**The first menu-bar attempt (2026-12-05).** The first attempt set only
`KOINE_VM_BASE=testanyware-golden-macos-27`. The evidence root refused before
any clone started, because `KOINE_TESTANYWARE_CLI` was not set. So nothing ran
in a VM. The second attempt also sets `KOINE_TESTANYWARE_CLI` and `KOINE_JQ` to
the Cellar paths of TestAnyware 3.0.0 and `jq` 1.8.2, as the 0.8.0 attempt did.

**The menu-bar check (2026-12-05).** `task app:vm-verify-menu-bar`
(`menu-bar-20261205T134917`, clone `koine-090-menu-bar` of
`testanyware-golden-macos-27`) passed on the second attempt. The scenario
exited 0 with "PASSED", and the transcript reports no NOT RUN step. The leaf
stopped the clone after the run. The bundle had the recorded CDHash before and
after the run, and both zips had the recorded SHA-256.

**The held interactions check (2026-12-05).** `task app:vm-verify-held-interactions`
(`held-interactions-20261205T132643.log`, clone `koine-090-held-interactions`)
passed on the notarised bundle, in a clone of `koine-launchers-prepared` with
macOS 27.0.1 (26A434). The guest read Koine 0.9.0 and input 1.1.0. Every
summary line of the accepted run of `held-interactions-vm-k10` holds again,
and only the start tab of Zed differs.

Each of the eight ends left the tab
unchanged and both keyboard states without Control. On the session route, the
key witness again recorded only the release of Control, with Koine's process
as the source. No consent dialog appeared, and the restart kept the grants and
their input disclosures.

The bundle had the recorded CDHash before and after the run, and both zips had
the recorded SHA-256. The repository keeps the transcript in
`docs/verification/held-interactions-vm/`.

So all six release checks pass on the notarised 0.9.0 bundle. The held
interactions check ran on macOS 27.0.1 (26A434). The release, grant workflow,
notarised and disclosure checks ran on macOS 27.2.1 (26B131). The menu-bar
check ran in a clone of `testanyware-golden-macos-27`. Every run used
TestAnyware 3.0.0.

**Publishing (2026-12-05).** Antony saw the eight issue drafts, the comment on
#28, the release notes and the publishing plan. He chose "Publish all
(Recommended)" and added "as well as advancing the bookmark and pushing". The
leaf files the eight issues and the comment. Then it publishes the tag
`v0.9.0` on `eba87c8e`, the GitHub release and the cask update, and it
upgrades the local installation without opening it. After
`task app:vm-verify-homebrew` passes, it ticks "Held interactions" in #11.
The other choices were the release without the cask, the issues alone, or no
publishing yet.

**The bookmark (2026-12-05).** The only bookmark that GitHub tracks is `main`,
at `finish-k10`. The leaf reads Antony's addition as this step: after the leaf
commit is sealed, `main` moves to that commit, and the leaf pushes it. The tag
already publishes each commit up to the release commit, so the push adds only
the leaf commit.

**The issues (2026-12-05).** The leaf filed eight issues. #41 holds the
declared client presentation, and #42 holds a crash of Koine during a hold.
#43 holds several open holds, and #44 holds a chord or a Space switch during a
hold (R2). #45 holds the failure of `MenusProviderTests.aStaleTargetIsUnavailable`
with consent. #46 holds an effect of the app at an end that the receipt does
not show, in Dia and in Zed. #47 holds four parts of the hold ends that the VM
run leaves untested. #48 holds two gaps of the host test: the registrations
that it does not save, and the bundle that it ran. A comment on #28 adds the deadline failure that the N
pairs met in the retained workspace tree.

**Published (2026-12-05).** `jj tag set` and `jj git push --tag v0.9.0`
published a lightweight tag on `eba87c8e`, as for 0.8.0. The GitHub release
"Koine 0.9.0" has the zip, and GitHub reports the recorded SHA-256 for it. Its
notes link #41, #42, #43, #44 and #46 for the limits. The cask commit
`f76a1c2` in `Linkuistics/homebrew-taps` changes only the version and the
SHA-256. The fetch and the push passed `gh` as the credential helper for those
commands only.

`brew upgrade --cask linkuistics/taps/koine` replaced 0.8.0 with 0.9.0 in
`/Applications`. The installed bundle has the recorded CDHash, and Gatekeeper
accepts it as "Notarized Developer ID". Koine was not running, so the upgrade
quit nothing, and the leaf did not open it.

**The published cask (2026-12-05).** `task app:vm-verify-homebrew`
(`homebrew-20261205T165755.log`, clone `koine-090-homebrew`) passed on the
published cask, with no NOT RUN step. Homebrew installed 0.9.0 with its
quarantine intact, Gatekeeper accepted it as notarised, and Koine started and
served. The uninstall and `--zap` removed it.

**Issue 11 (2026-12-05).** The leaf ticked "Held interactions" in #11 and
changed nothing else in the body. The first write also added a final newline,
because the body came from the `-q` output of `gh`, which adds one. The second
write removed that byte. The stored body now equals the intended body byte for
byte.

**The documents (2026-12-05).** `docs/verification/held-interactions-vm.md`
gains the section "Release checks on the notarised bundle" and keeps the
0.9.0 release transcript. Its opening links the new section. Its non-claims
link #42, #46 and #47, and the non-claim of a notarised bundle is gone.
`held-interactions-host.md` keeps its non-claim of the notarised bundle,
because no test on Antony's Mac ran that bundle. It now links the release
runs and #48, and its other non-claims link #42 and #46.

The README names 0.9.0 as the notarised release for its six release checks.
It gains the sentence that links the three records of holds, as for app input
and the app menu bar. It also states the end on a revocation, which
`hold-lifecycle-k5` delivered, in place of a sentence that placed that end
before the release. The authority row of held modifiers in
`docs/specs/workflow-providers.md` had the same stale sentence, and the leaf
corrects it. The trace rows "Dia" and "Interruption and
cleanup" name the notarised run and link #42, #46 and #47. The app input spec
links #41, #43 and #44 from its limits and from "Out of scope".

The trace and authority rows sit in `pending` regions of
`workflow-providers.md`. The leaf edits them as the earlier leaves of this
grove did, and it checks the new row text with the checker. A sweep for a
stale claim of the 0.8.0 release finds only the true statements of the 0.8.0
app menus runs. The same sweep found the stale sentences before the edits,
so the pattern matches. `task check:docs` reports only the missing `.grove`
target in `ORDERING-PROVENANCE-RESULTS.md`, which #22 holds.

**No review leaf follows.** This leaf publishes a release from accepted work,
and it changes no code. The adversarial read of the design is
`held-interactions-k8`. So this leaf cuts no `review-impl` step.
