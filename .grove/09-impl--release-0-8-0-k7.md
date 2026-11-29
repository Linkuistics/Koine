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
