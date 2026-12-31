# Retro log

One entry per run of the [`retro`](skills/retro/SKILL.md) skill, newest first. Each entry records
what was learned and what changed in the agent workspace as a result.

## 2026-12-15: correct numbers need a reference, not a test that runs

- **Context:** an audit of every reported number found `bic`, `cp`, the White test and the standard
  errors with fixed effects wrong in released versions, with every test passing. The workspace also took
  the pieces other repos had and this one lacked.
- **Changes:**
  - The tests never compared the results → `results-review` skill, `test/reference/` and ADR 0001.
  - "Wrong since 1.0.6" was said without running older versions → the auditors' API profile asks to run them.
  - The README described bugs as known issues → `AGENTS.md`, "Where docs live": a bug is an issue.
  - The auditors grew to 22 profiles that repeated CI and each other, and a second run on the same PR
    started from zero → 7 profiles, one refuter, and a record on the PR that each round follows up.
  - A PR body still said "No change in results" after the fixes came in → `make-pr` writes it again from
    the whole diff.
  - Versions written in two files drift → `check-pins`. Coverage badge stopped → `tests.yaml`.
- **Follow-ups:** the open decisions of section 9 of the plan; a word list, if spelling is to block.
