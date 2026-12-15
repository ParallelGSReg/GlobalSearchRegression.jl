# 06. Honest results

## Criterion

An unknown is never reported as a number, and a skipped check is never reported as a pass. A test
statistic that cannot be computed is `NaN`, not 0 or 1; rows dropped for missing values are counted
where the user sees them; a model that failed never enters the ranking; a tool in `tooling/` that
could not read its input fails.

## When it applies

- `pr` mode: a change under `src/` or `tooling/`.
- `master` mode: the diagnostics, selection and tooling areas.

## What it reads

- Every place that turns a missing, failed or degenerate input into a value or a message.
- How `NaN` travels through the criteria, the `order` column, the averages and the CSV.
- `tooling/`, and the hooks that run it.

## Calibration

- **An infinite F.** With `intercept = false`, `F` came out `Inf`, next to an R² that was not the one
  of a model without a constant.
- **Memory shown as results.** `average` held uninitialized values in the columns it does not fill.
- **Look for** a gate that checks nothing: a hook that gets its file list through an unquoted zsh
  variable receives one path that does not exist, skips it, and reports a pass.

## What not to report

- A `NaN` the docs explain.
- The wording of a message: that is profile 17.

## Finding format

As in [the skill](../SKILL.md#finding-format).
