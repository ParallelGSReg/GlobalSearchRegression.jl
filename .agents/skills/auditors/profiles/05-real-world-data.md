# 05. Real-world data

## Criterion

The data people bring works or stops with an error that names the problem: missing values, `NaN`,
gaps in time, undated rows, unbalanced panels, panels of one or two rows, ids that are strings or
large integers, a constant column, collinear covariates, fewer observations than parameters, a
`Matrix`, a `DataFrame` or the tuple of `readdlm`.

## When it applies

- `pr` mode: a change in data preparation, validation, a panel transform or a test statistic.
- `master` mode: the data and interface areas.

## What it reads

- The data preparation and the validation in `src/`, and the tests in
  [`test/data/`](../../../../test/data/) and [`test/interface/`](../../../../test/interface/).
- The options of the README, crossed with each kind of data above.

## Calibration

- **Ids that had to be 1, 2, 3….** The panel residual tests failed with any other identifier.
- **Differences taken across a gap.** The Wooldridge test paired non-consecutive periods.
- **The caller's data changed.** The user's `DataFrame` came back sorted by panel and time.
- **One row decides the test.** A panel with one or two observations made the p-value of the modified
  Wald test 0.

## What not to report

- Data no option claims to support.
- A clear error for a case that cannot be estimated: that is the right outcome.

## Finding format

As in [the skill](../SKILL.md#finding-format).
