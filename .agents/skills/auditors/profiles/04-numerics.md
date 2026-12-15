# 04. Numerics and precision

## Criterion

Each kernel computes in the float type of `method`, with the factorization it names
([guardrail 4](../../../rules/architecture-guardrails.md)), and stays accurate on data of real scale: no literal or buffer of another type,
no explicit inverse where a solve does, rank and conditioning checked where regressors can be
collinear, no overflow or lost accumulation in `_16` and `_32`.

## When it applies

- `pr` mode: a change in a kernel, a factorization, a data conversion or a test statistic.
- `master` mode: the estimators and diagnostics areas.

## What it reads

- The kernels in `src/` and the [numerics rules](../../../rules/coding-standards.md#numerics).
- The same model estimated with `svd_64`, as the reference for the other methods.

## Calibration

- **Counts and sums in Float16.** The `_16` methods counted models and summed squares in Float16, so
  large searches returned a `NaN` order and the first model as the best one.
- **Rounding noise used as a regressor.** With two fitted values, as with a single dummy, the third
  regressor of the White test was noise.
- **`qr_*` that runs Cholesky.** A proposed faster kernel sent both letters to X'X, which squares the
  condition number the user picked `qr` to avoid (section 8 of the plan).

## What not to report

- Last-digit differences between methods of the same precision.
- A `Float64` statistic whose comment says it is deliberate.

## Finding format

As in [the skill](../SKILL.md#finding-format).
