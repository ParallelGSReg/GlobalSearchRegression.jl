# 07. Tests

## Criterion

New behavior has a test that asserts its result, and that test fails on `master`. Expected values
name their source: an analytic case, a published dataset, or the Stata command that printed them
([testing rules](../../../rules/coding-standards.md#testing)). A failure path is tested as a failure. An engine change is tested with
and without workers. `tooling/` and the auditors' workflow have tests too.

## When it applies

- `pr` mode: always.
- `master` mode: the tests and tooling area.
- Every mode: the gates auditor, which runs the repo's own gates (below).

## What it reads

- The tests of the diff, and those that already cover the changed code.
- [`test/runtests.jl`](../../../../test/runtests.jl) and [`test/reference/`](../../../../test/reference/).
- The [`results-review`](../../results-review/SKILL.md) checklist, for a change in a statistic.

## Calibration

- **A suite that proves it runs.** The suite called `gsreg` with every option and compared almost
  nothing, so `bic`, `cp`, the White test and the fixed-effects standard errors were wrong with every
  test passing.
- **Look for** an expected value copied from the package's own output: it pins the bug.
- **Look for** random data without a fixed seed: the failure does not reproduce.

## What not to report

- A missing test for code that no one can reach.
- Coverage numbers on their own: report the behavior no test proves.

## Finding format

As in [the skill](../SKILL.md#finding-format).
