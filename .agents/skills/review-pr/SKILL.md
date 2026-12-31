---
name: review-pr
description: Triage pull request feedback and failing checks, apply the fixes, and report back with evidence until the PR is merge-ready. Use when the user asks to address review comments, fix a red PR, or get a PR ready to merge ($ARGUMENTS optional PR number; defaults to the current branch's PR).
---

# Review Pull Request

## Objective

Take an open PR from "has feedback or red checks" to "merge-ready": classify every comment, fix
what is clear, ask about what is not, keep `make check` green, and leave reviewers a short update
with evidence. Opening the PR is `make-pr`; this skill owns what happens after.

## Workflow

1. **Load the PR:**
   `gh pr view $ARGUMENTS --json number,title,url,headRefName,baseRefName,reviewDecision,statusCheckRollup`.
   Confirm the local branch is the PR head and up to date (`git status --short --branch`).
2. **Collect feedback:**
   - Review threads: `gh api repos/{owner}/{repo}/pulls/<n>/comments`.
   - Review summaries: `gh api repos/{owner}/{repo}/pulls/<n>/reviews`.
   - Failing checks: `gh pr checks <n>`, then `gh run view <run-id> --log-failed`.
3. **Triage** each item into one bucket:
   - `must-fix`: a bug, regression, failing check, an unexplained change in results, security
     issue, broken guardrail, or something the issue asked for that is not done.
   - `should-fix`: clarity, naming, maintainability.
   - `discussion`: needs a decision from the user. Ask one focused question per item.
4. **Fix** `must-fix` first, then `should-fix`. Group related edits; keep behavior stable unless
   the feedback asks for a change. Re-read the issue and the
   [Definition of Done](../../../AGENTS.md#definition-of-done) against the fix.
5. **Verify** with `make check` and `make test` (and `make test JULIA="julia +lts"` when the
   change touches something version-dependent).
6. **Commit and push** with the `create-commit` skill (one commit per concern; the message
   names the feedback addressed). Never force-push unless the user asks.
7. **Report** on the PR with the update template below, and tell the user what is still open.

## CI recovery loop

1. Open the first failing job and read its log, not just the summary.
2. Reproduce locally with the closest command (`make test`, `make check`, or the single hook:
   `uvx pre-commit@4.7.0 run <hook-id> --all-files`). A test failure only on one Julia version
   or OS reproduces with that channel (`julia +lts`) or in the CI log.
3. Fix the root cause. Never weaken a check, skip a hook, or add a lint suppression to turn it
   green; if the check itself is wrong, say so and propose changing it in its own commit.
4. Re-run, push, and watch the checks again. Repeat until all required checks pass.

## Rules

- Correctness and regressions before style nits.
- Resolve a thread only when the change demonstrably addresses it; link the commit.
- Never dismiss or silently ignore a comment: fix it, answer it, or ask about it.
- Don't touch unrelated files to satisfy one comment; a separate problem becomes an issue via
  `write-issue`.
- Never merge unless the user asks.
- No tool attribution in replies, commits, or the PR body (see `create-commit`).

## Update template

```markdown
## Addressed

- <comment or failing check> → <fix> (<commit sha>)

## Verification

- `make check`: passed
- `make test`: passed
- <other command or manual check, and its result>

## Open

- <question or decision pending, and who owns it>
```
