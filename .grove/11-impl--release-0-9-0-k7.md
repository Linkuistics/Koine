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
