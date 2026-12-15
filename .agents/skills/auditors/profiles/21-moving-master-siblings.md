# 21. Moving master and sibling PRs

## Criterion

The change is still right against the `master` it will merge into and next to the other open PRs:
nothing relies on code `master` has since changed, no merge of `master` into the branch kept both
sides and broke what one of them guaranteed, and no open PR changes the same behavior another way.
Git does not flag any of those.

## When it applies

- `pr` mode: every open PR and every branch without one. Not in the other modes.

## What it reads

- `git log --oneline $(git merge-base origin/master <head>)..origin/master`, and the files both sides
  changed.
- The merges of `master` into the branch (`git show --remerge-diff <sha>`).
- The open PRs of every author that touch the same files (`gh pr list`, `gh pr diff N --name-only`).

## Calibration

- **A doc written against the old behavior.** A known-issues section described two bugs that other
  branches were already fixing.
- **Look for** two branches that fix the same estimation sample: a merge can keep both corrections.

## What not to report

- Being behind `master` when nothing that moved affects the change.
- A textual conflict: git reports it, and whoever merges second solves it.
- The order in which to merge.

## Finding format

As in [the skill](../SKILL.md#finding-format).
