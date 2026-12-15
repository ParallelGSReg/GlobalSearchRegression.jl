# 6. Tests

## Criterion

New behavior has a test that asserts its result and fails without the change. Expected values name their
source: an analytic case, a published dataset, or the Stata command that printed them
([testing rules](../../../rules/coding-standards.md#testing)). A failure path is tested as a failure. An engine change is tested with
and without workers. The scripts of `tooling/` have tests too.

## What it reads

- The tests of the diff, those that already cover the changed code, and
  [`test/reference/`](../../../../test/reference/).
- The [`results-review`](../../results-review/SKILL.md) checklist, for a change in a statistic.

To know if a test proves something, break the line it protects in a copy and run it.

## Found here before

- **A suite that proves it runs.** It called `gsreg` with every option and compared almost nothing, so
  several statistics were wrong with every test passing.
- **Look for** an expected value copied from the package's own output: it pins the bug.
- **Look for** random data without a fixed seed, or a tolerance so wide that the old value passes.

## What not to report

- Coverage on its own: name the behavior no test proves, and what could break unseen.
- A missing test for code no one can reach.
- Tests that fail in CI: the CI already says it.
