# 18. Claims and the PR's text

## Criterion

Every claim holds: each count, each "passes", each "same as Stata", each "no change in results", each
link in the PR body, the commit messages and the changelog. The title and the commit messages, which
become the squash commit, describe the head as it is now.

## When it applies

- `pr` mode: always. For a branch without a PR, the commit messages.
- `master` mode: the docs and workspace area, on the changelog.

## What it reads

- The PR body, the commit messages, and the CI state (`gh pr checks N`).
- Every file, count and command the text cites, on the head.

## Calibration

- **"41/41 tests pass"** for a repository that had two (section 8 of the plan).
- **A sentence older than the branch.** The body of the PR that added this workspace said "No change in
  results", and the branch later gained fixes that change several.

## What not to report

- A plan presented as a plan.
- A difference between the text and the code that a commit message or a comment explains as a decision.
- The text alone never blocks a merge, unless it hides a change in results: otherwise `low`.

## Finding format

As in [the skill](../SKILL.md#finding-format).
