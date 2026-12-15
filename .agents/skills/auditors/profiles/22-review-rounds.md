# 22. Review rounds

## Criterion

Every point a reviewer marked as blocking in an earlier round is changed at the place it cites, or
answered by the author with a reason in the thread, a commit message or the PR body.

## When it applies

- `pr` mode: every PR with at least one review or review comment.

## What it reads

- The reviews and comments (`gh pr view N --json reviews,comments,reviewDecision`, and
  `gh api repos/{owner}/{repo}/pulls/N/comments`).
- The commit messages since each review, and the head at each cited `path:line`.

## Calibration

- **Look for** a point answered "fixed" in the thread whose file a later merge of `master` restored.
- **Look for** a fix of a review point that no one reviewed again.

## What not to report

- A point the reviewer withdrew or moved to an issue.
- A point the author answered with a decision and the reviewer has not answered since: name it in
  `notes`; the PR awaits the reviewer.
- Optional points, unless the author says they are done and they are not.

## Finding format

As in [the skill](../SKILL.md#finding-format).
