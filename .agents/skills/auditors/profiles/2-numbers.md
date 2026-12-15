# 2. Numbers

## Criterion

- Each coefficient, standard error, criterion, test statistic and ranking equals its Stata counterpart,
  degrees of freedom and small-sample adjustments included, or the code and the docs say where it
  departs and why ([guardrail 2](../../../rules/architecture-guardrails.md)).
- A number that changes is stated with its value before and after
  ([guardrail 1](../../../rules/architecture-guardrails.md)).
- Each kernel computes in the float type of `method`, with the factorization it names
  ([guardrail 4](../../../rules/architecture-guardrails.md)), and stays accurate on data of real scale: no explicit inverse where a
  solve does, rank checked where regressors can be collinear, no overflow or lost accumulation in `_16`
  and `_32`.

## What it reads

- Each formula in the code, next to the "Methods and formulas" of the Stata manual or the `.ado`. Go
  through them one by one: every criterion, every `vce`, every test, with and without intercept, OLS and
  fixed effects, with and without `outsample`.
- [`test/reference/`](../../../../test/reference/), and the same model with `svd_64` as the reference of
  the other methods.

Compute the value by hand, or with a few lines of Julia from the textbook formula, and compare it with
what `gsreg` returns. Reading alone has missed wrong formulas here for years.

For each hypothesis test, simulate data under its null with a fixed seed, balanced and unbalanced: about 5%
of the samples reject at 5%. A formula that looks right and rejects 40% is wrong.

## Found here before

- **Degrees of freedom that forget the fixed effects.** The standard errors of `ols_fe` were too small.
- **A criterion with half its likelihood.** `bic` ran, ranked, and could choose a model that is too small.
- **An R² without its centre.** The White test rejected homoskedasticity too often.
- **A panel test that did not cluster.** The Wooldridge test used plain standard errors, where `xtserial`
  clusters by panel.
- **A test that rejects with unbalanced panels.** `bplmtest` scaled by the shortest panel, as `xttest2`
  does, and rejected about 90% of the time under independence.
- **Counts and sums in Float16.** Large searches with `_16` gave a `NaN` order and the first model as the
  best one.
- **Rounding noise used as a regressor**, in the White test with only two fitted values.
- **`qr_*` that runs Cholesky**, which squares the condition number `qr` was picked to avoid.

## What not to report

- A deviation from Stata that the code comment and the docs state.
- Differences within the rounding of the precision, or a `Float64` whose comment says it is deliberate.
- A change the PR states with its before and after, when the new value is the right one.
