# 3. Data and honest results

## Criterion

- The data people bring works, or stops with an error that names the problem: missing values, `NaN`, gaps
  in time, undated rows, unbalanced panels, panels of one or two rows, ids that are strings or large
  integers, a constant column, collinear covariates, fewer observations than parameters, a `Matrix`, a
  `DataFrame` or the tuple of `readdlm`.
- An unknown is never reported as a number. A statistic that cannot be computed is `NaN`, not 0 or 1; a
  model that failed never enters the ranking; rows that were dropped are counted where the user sees it.

## What it reads

- The data preparation and the validation in `src/`, and the tests in
  [`test/data/`](../../../../test/data/) and [`test/interface/`](../../../../test/interface/).
- Every place that turns a missing, failed or degenerate input into a value, and how `NaN` travels
  through the criteria, the `order` column, the averages and the CSV.

Cross each option of the README with each kind of data above, and run the doubtful pairs.

## Found here before

- **Ids that had to be 1, 2, 3….** The panel tests failed with any other identifier.
- **Differences taken across a gap.** The Wooldridge test paired non-consecutive periods.
- **The caller's data changed.** The user's `DataFrame` came back sorted.
- **One row decides the test.** A panel with one or two observations made a p-value 0.
- **An infinite F** with `intercept = false`.
- **Memory shown as results.** `average` held uninitialized values in the columns it does not fill.

## What not to report

- Data no option claims to support.
- A clear error for a case that cannot be estimated: that is the right outcome.
- A `NaN` the docs explain.
