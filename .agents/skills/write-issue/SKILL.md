---
name: write-issue
description: File or update a GitHub issue (task or bug) for GlobalSearchRegression.jl from the repo's issue templates, after searching for duplicates. Use when the user wants to file work, capture a task or a bug, or a defect turns up while working on something else ($ARGUMENTS optional title, description, or issue number to update).
---

# Write Issue

Work is tracked in the repo's GitHub Issues. $ARGUMENTS is optional: a title hint, a description,
or an existing issue number (`#7`) to **update** instead of duplicating. Issues are written in
English, like everything in the repo.

## Steps

1. **Existing issue?** Search before creating, open and closed:
   `gh issue list --state all --search "<keywords>"`, and read any candidate with
   `gh issue view <n>`. If it exists, update it (step 5) instead of filing another.
2. **Pick the template** from [`.github/ISSUE_TEMPLATE/`](../../../.github/ISSUE_TEMPLATE/):
   - something to build or change → [`task.md`](../../../.github/ISSUE_TEMPLATE/task.md)
   - something that gives a wrong result or fails → [`bug.md`](../../../.github/ISSUE_TEMPLATE/bug.md)
3. **Fill it** into the git-ignored scratch file `issue-body.tmp`, keeping the template's sections
   and dropping its comments:
   - **Context**: the *why*, 1 to 3 sentences, with the evidence (a user report, a Stata
     comparison, a benchmark, a line of code).
   - **Scope** (task): what to build, as short bullets, one idea each.
   - **Reproduction** (bug): the smallest `gsreg` call that shows it, with the data (generated
     with a fixed seed, never a user's real data), the Julia and package versions, what it returns
     and what it should return, and the reference for the right value (Stata's output, an
     analytic case).
   - **Acceptance criteria**: testable; each names an input, an action and an observable outcome,
     so a `@test` can pass or fail it. "Handles errors gracefully" is not a criterion;
     "`gsreg(\"y x1\", data; outsample = 0, criteria = :rmseout)` throws with `OUTSAMPLE_MISMATCH`"
     is.
   - **Results impact**: whether the change moves any published number or default
     ([guardrail 1](../../rules/architecture-guardrails.md)), and its semver class
     ([guardrail 5](../../rules/architecture-guardrails.md)).
4. **Title**: a short statement of the outcome (`Allow the intercept-only model`), or of the
   defect (`ols_fe with fixedvars drops the last panel`), without a type prefix.
5. **Create or update:**
   - `gh issue create --title "<title>" --body-file issue-body.tmp --label <bug|enhancement>`
   - `gh issue edit <n> --body-file issue-body.tmp` to update.
6. **Report** the issue URL and a one-line summary.

## Rules

- Don't duplicate: always search first, closed issues included.
- Never paste secrets, tokens, personal data, or a user's real dataset.
- Keep it concrete and minimal: one issue per outcome; split one that mixes a bug and a feature.
- No tool attribution in the title or the body (see `create-commit`).
