---
name: auditors
description: Audit a pull request, a branch or the whole of main with a few read-only auditors and one strict refuter, and follow up on it - the first round reads everything, and each later round of the same PR checks what was pending and looks only at what changed since. The record is one comment on the PR. Use when the user asks for the auditors, before merging a PR, or to see whether the findings of an audit were solved.
---

# Auditors

## Objective

Find what neither CI nor a quick review sees: a number that is not Stata's, data that breaks a search, a
test that proves nothing, a PR that does not do what it says. Then follow it until it closes, without
bringing up something new each time.

## Rounds

The record of a PR is one comment on it, with numbered findings (A1, A2…). `tooling/audit.py` reads it
before each round and updates it after.

| | First round | Each later round |
|---|---|---|
| Reads | The whole change | What changed since the last round |
| Pending findings | | Checked one by one: fixed, accepted or still open. One for an issue is checked when the change touches its files, and stays for an issue unless it is fixed |
| A new finding counts | When it is high or medium | Only if a line changed since then causes it, or if it is high |
| Comments | Not repeated | Read again: a maintainer can close a finding with a reply |
| Nothing changed | | No agent runs, and the record is shown |

- **Only what should stop the merge is reported.** A typo, a name or a preference is not.
- **What was refuted or accepted does not come back.**
- **A high finding in code already audited is shown and marked as missed.** Silence about a wrong number
  would be worse than a late finding.

## How to run

It runs when the user asks, never on each push. The target is a PR number, a branch, or `main`.

1. **Start.** It prints the arguments of the workflow, or the record when nothing changed:

   ```bash
   python3 tooling/audit.py start 14
   ```

   `--full` reads the whole change again, for a branch that was rewritten. The record stays.
2. **Run the auditors.** In Claude Code, call the `Workflow` tool with
   `scriptPath: ".agents/skills/auditors/auditors.js"` and what `start` printed as `args`, unchanged. In
   any other tool, do what the script says by hand: one review per entry of `auditors`, one for the items
   of `follow`, and then a refuter in a fresh context for all the findings. Write the result with the
   fields that [`auditors.js`](auditors.js) returns.
3. **Finish**, with the brief that `start` named and the file with the result:

   ```bash
   python3 tooling/audit.py finish <brief> <result>
   ```

   It prints the report and what was left out. `--post` also updates the comment of the PR. It is public,
   so the first time on a PR it needs the user's go-ahead.
4. **Tell the user** the verdict and the pending findings, with the ones that change a number first. Do
   not fix or file anything until they ask. A finding "for an issue" goes through
   [`write-issue`](../write-issue/SKILL.md).

A PR takes one to four auditors, depending on what it touches and how much, and one refuter if they find
something. A branch and `main` have no record, so each run on them is a first round.

## What is left to CI

The hooks, the test suite, links, formatting, pinned versions, workflow permissions and secrets. The
audit reads the result of CI and does not run it again: with a failing or missing check, the verdict is
never "Ready to merge". For a branch without a PR, run `make check` and `make test` first.

## Verdicts

| Verdict | When |
|---------|------|
| Partly audited | An auditor gave no answer. The next round covers the same change again |
| Fix before merging | A finding is open |
| Settle the open checks first | Only Stata or another machine can settle a finding |
| Nothing pending here; the checks of CI: … | CI failed, is running or did not run |
| Ready to merge | Nothing is pending and CI passed |

## To close a finding

- Fix it and run the next round, which checks that the scenario no longer happens.
- Or reply on the PR with its number and the reason: "A3 stays, the plan removes that file in Stage 1".
  Only the reply of someone with write access closes it.

## Profiles

Each one has the criterion, what to read, what was found here before and what not to report. `route` in
[`tooling/audit.py`](../../../tooling/audit.py) says which paths need which.

| # | Profile | Looks for |
|---|---------|-----------|
| 1 | [Request and claims](profiles/1-request-and-claims.md) | A PR that does not do what was asked, or says what is not so |
| 2 | [Numbers](profiles/2-numbers.md) | A statistic that is not Stata's, or that loses precision |
| 3 | [Data and honest results](profiles/3-data-and-honest-results.md) | Real data that breaks it, or an unknown shown as a number |
| 4 | [Engine](profiles/4-engine.md) | Workers, columns and files that do not match |
| 5 | [API and users](profiles/5-api-and-users.md) | An upgrade that breaks a script, or a message that does not help |
| 6 | [Tests](profiles/6-tests.md) | A test that passes with the bug |
| 7 | [Docs, structure and CI](profiles/7-docs-structure-and-ci.md) | Docs, code and process that disagree |

When an audit misses a defect that shows up later, add it to "Found here before" of its profile. A new
profile has to find what the others cannot: fewer of them are read better.
