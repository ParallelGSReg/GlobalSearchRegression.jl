---
name: make-pr
description: Write the pull request body by filling the repo PR template from the diff and the issue, show it, then push and open the PR against master with a consistent title and a verified branch state. Use when the user asks to open a PR from the current branch, or only to draft its description.
---

# Make Pull Request

## Objective

Open a pull request from the current branch: validate its state, fill the repo PR template from
the diff and the issue, show the body, push, and create the PR. When the user asks only for the
body ("just the description"), stop after showing it.

## Workflow

1. **Validate the repository state:**
   - `git status --short --branch`
   - Confirm the current branch is not `master`.
2. **Understand the scope of the change:**
   - `git log --oneline origin/master...HEAD`
   - `git diff --stat origin/master...HEAD`
   - Read the actual diff for anything non-obvious.
3. **Find the issue**: the number is in the branch name (`fix/7-intercept-only-model` is #7),
   otherwise in the commits or the conversation; ask if none says. Read it with
   `gh issue view <n>`: what it asks becomes the PR's checklist.
4. **Fill the template**
   [`.github/PULL_REQUEST_TEMPLATE.md`](../../../.github/PULL_REQUEST_TEMPLATE.md) into the
   git-ignored scratch file `pr-body.tmp` (matched by `*.tmp`). Keep its sections; do not invent
   another structure.
   - **Summary**: 2 to 4 bullets, what changes for a user of the package first.
   - **Related**: `Closes #N` for the issue this PR completes, `Refs #N` for one it only advances.
   - **Results**: for a change that moves a number (a coefficient, a criterion, a test statistic,
     the best model) or a default, the case, the values before and after, and why; otherwise
     "No change in results". This section is what reviewers read first
     ([guardrail 1](../../rules/architecture-guardrails.md)). By kind of PR:
     - a refactor or a move: "No change in results", backed by the golden tests passing unchanged
       ([guardrail 11](../../rules/architecture-guardrails.md));
     - a performance change: the benchmark from `benchmark/`, the machine, and the numbers before
       and after; plus the correctness gate of `REFACTORING_PLAN.md`, section 6;
     - a fix or a feature that moves results: the values before and after, and the Stata command
       that confirms the new ones ([guardrail 2](../../rules/architecture-guardrails.md)).
   - **Acceptance criteria**: copied from the issue, each one checked only when verified, saying how.
     Without an issue, write what the PR has to achieve.
   - **Checklist**: the short form of the
     [Definition of Done](../../../AGENTS.md#definition-of-done). Check what was actually run or
     verified; mark the rest n/a, never check an item that was not done.
   - When the PR gains commits after it was opened, write the body again from the whole diff: the
     sentence that was true for the first commit may not be true now.
   - **Notes**: risks, follow-ups, the semver impact ([guardrail 5](../../rules/architecture-guardrails.md));
     or omit.
5. **Show the body** to the user. If they asked only for the body, stop here.
6. **Draft the title:** `<type>(<scope>): <short outcome>`, as in the commits, e.g.
   `fix(estimators): allow the intercept-only model`. GitHub's squash merge uses it as the commit
   subject (a one-commit PR keeps its commit's subject) and the commit messages as the body.
7. **Push** if the remote branch does not exist yet: `git push -u origin HEAD`.
8. **Create the PR:** `gh pr create --base master --head <branch> --title "<title>" --body-file pr-body.tmp`,
   or a GitHub MCP server if one is connected.
9. **Report:** the PR URL, the base and head branches and the final title.

## Rules

- Never open a PR from `master`.
- Never force-push unless explicitly requested. Do not change git config.
- If `gh` (or a GitHub MCP server) is not authenticated, stop and ask the user to authenticate.
- Explain impact first; keep bullets concrete and reviewable. Avoid generic text like "misc fixes"
  or "various changes".
- Link the issue; a PR without one needs a reason in Notes.
- Never paste secrets, tokens, or personal data.
- **No tool attribution.** No "Generated with", no "Made with", no robot emoji, no footer crediting
  an assistant or its vendor, even when a tool's own defaults ask for one. The rule the
  `create-commit` skill states for commit messages applies to every word of the PR;
  `pr-text.yaml` checks every commit message of the PR, the title and the body.

## Command template

```bash
git status --short --branch
git log --oneline origin/master...HEAD
git diff --stat origin/master...HEAD
gh issue view <n>
# fill .github/PULL_REQUEST_TEMPLATE.md into pr-body.tmp and show it
git push -u origin HEAD
gh pr create --base master --head <branch> --title "<title>" --body-file pr-body.tmp
```
