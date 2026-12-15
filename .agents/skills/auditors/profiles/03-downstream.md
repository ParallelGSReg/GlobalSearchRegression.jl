# 03. Users and upgrades

## Criterion

Someone with scripts written for the released version can upgrade: their call still runs and gives
the same answer, or the [changelog](../../../../CHANGELOG.md) tells them what changed, since which
version the old number was wrong, and whether to compute published results again. The CSV and
`_OBM.csv` files are still read by what reads them.

## When it applies

- `pr` mode: always.
- `master` mode: the interface and output areas.

## What it reads

- The diff, and every caller or reader of what it changes (`grep` for names, options and columns).
- The last registered version (`git show v<version>:src/...`), to run the same call on both.
- `CHANGELOG.md`, the README and [`docs/src/`](../../../../docs/src/).

## Calibration

- **The wrong "since".** `bic` and `cp` were first said to be wrong since 1.0.6; the older tags showed
  they were wrong from the first version. Each "affected versions" needs the old code read or run.
- **A version that does not load where it says.** 1.0.9 needs Julia 1.8 and did not declare it.

## What not to report

- Code outside the documented API that a script could have reached into.
- A break a major version announces.

## Finding format

As in [the skill](../SKILL.md#finding-format).
