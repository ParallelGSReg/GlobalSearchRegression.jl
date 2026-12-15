# 02. Results and Stata parity

## Criterion

Every coefficient, standard error, criterion, test statistic, best model and default is the same as
before, or the PR states the change with the values before and after
([guardrail 1](../../../rules/architecture-guardrails.md)). Each statistic equals its Stata counterpart, degrees of freedom and small-sample
adjustments included, or the code and the docs say where it departs and why ([guardrail 2](../../../rules/architecture-guardrails.md)).

## When it applies

- `pr` mode: any change under `src/`.
- `master` mode: the estimators, diagnostics and selection areas.

## What it reads

- The formula in the code, next to the Stata manual's "Methods and formulas" or the `.ado` source.
- [`test/reference/`](../../../../test/reference/): the datasets and the published Stata values.
- [`CHANGELOG.md`](../../../../CHANGELOG.md), for what is already known to change.

## Calibration

- **Degrees of freedom that forget the fixed effects.** `ols_fe` did not count them, so its standard
  errors were too small (0.0175973 where Stata gives 0.0179505, on the Grunfeld data).
- **A criterion with half its likelihood.** `bic` counted half of the likelihood term and could choose a
  model that is too small. It ran, it ranked, and no test compared it with anything.
- **An R² without its centre.** The White test used an uncentered R², so it rejected homoskedasticity too
  often.

## What not to report

- A deviation the code comment and the docs state (the White test is the special form, on ŷ and ŷ²).
- Differences within the rounding of the precision `method` selects.
- A change the PR states with its before and after, when the new value is the right one.

## Finding format

As in [the skill](../SKILL.md#finding-format).
