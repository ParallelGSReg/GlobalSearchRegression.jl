# Changelog

What changes for users of GlobalSearchRegression.jl, newest version first.

## Unreleased

### Results that were wrong in released versions

If you published results that use one of these, compute them again. The coefficients of each model were
right, except in three cases: with `outsample` in 1.0.9, which estimated them with one observation less;
with `ols_fe` and `intercept = false` in 1.0.9; and with `svd_32` or `svd_16` when a covariate is much
larger than the others.

| Result | Affected versions | What was wrong |
|--------|-------------------|----------------|
| `bic` | All, up to 1.0.9 | It counted half of the likelihood term, so it could choose a model that is too small |
| `aicc` | All, up to 1.0.9 | Its small-sample correction counted one parameter more than `aic` and Stata's `estat ic`, so it penalized larger models more |
| `cp` | All, up to 1.0.9 | It was not Mallows's Cp, and could choose another model |
| `hettest` without `panel_id` (White) | All, up to 1.0.9 | It used an uncentered R², so it rejected homoskedasticity too often |
| `r2`, `r2adj` and `F` with `intercept = false` | All, up to 1.0.9 | `F` was infinite and the R² was not the one of a model without a constant |
| `rmseout` | All, up to 1.0.9 | It used one observation more than `outsample`, the last one of the estimation sample; 1.0.9 also left that one out of the estimation |
| `criteria` with `outsample` | All, up to 1.0.9 | `rmseout` ranked the models too, and in 1.0.9 it replaced `criteria = [:aic]` |
| Standard errors, t statistics, `F` and `r2adj` with `ols_fe` | 1.0.9 | The degrees of freedom did not count the fixed effects |
| `anovaftest` | 1.0.9 | It was not the F test that all the fixed effects are zero |
| `corrtest` with `panel_id` (Wooldridge) | 1.0.9 | It did not cluster by panel, as `xtserial` does |
| Everything with `ols_fe` and `intercept = false` | 1.0.9 | The within transformation added the overall means back with no constant to absorb them. On the Grunfeld data, the coefficient of `value` was 0.0746 instead of 0.1066, the one of `xtreg, fe`; the standard errors, `normtest` and `hettest` changed too |
| `corrtest` without `panel_id` (Breusch-Godfrey) | All, up to 1.0.9 | With a gap in the time variable, it took the row before as the previous period |
| `normtest` and `hettest` with the `_32` and `_16` methods, the default included | All, up to 1.0.9 | With residuals of about 10⁹ or more, the sums of powers overflowed and the p-value was 0 or `NaN` |
| `svd_32` and `svd_16` | All, up to 1.0.9 | With a covariate much larger than the others, such as one in the millions, the fit lost precision and the best model could be another one |
| `results` on Windows, after another search with the same seed | All, up to 1.0.9 | A later search after `Random.seed!` that was not larger reused the shared memory of the earlier one and wrote its own results over them, with no error. `bestresult`, the averages and an ordered `results` were copies, and were right |
| `_16` methods | 1.0.7 to 1.0.9 | With many models or observations, the best model could be the first one, whatever the data |

### Changed on purpose

- `rmse` divides by the residual degrees of freedom instead of the number of observations, as Stata's
  Root MSE. As a criterion it now ranks the models as `r2adj` does.
- `aic` and `aicc` include the constant of the likelihood, as Stata's `estat ic`. This alone does not
  change the ranking of the models.
- The serial correlation tests take a lag only from the previous period: a gap in the time variable, or a
  row dropped for a missing value, leaves the next row without one. With `panel_id`, they need the time
  as whole numbers (a year, or a count of months or quarters), so that a period that every panel misses
  is seen; dates or text stop with an error there.
- `bplmtest` uses, for each pair of panels, the periods they share. It equals Stata's `xttest2` with
  balanced panels; with unbalanced ones `xttest2` rejects too often.
- Data with perfect collinearity of any kind, `NaN` or infinite values (in the covariates, `time` or
  `panel_id`), or too few observations stop with an error that says which variable is the problem.

### Added

- `vce = "robust"` and `vce = "cluster"`, with Stata's small-sample adjustments. With them, `F` is the
  Wald F of that covariance, as `regress` and `xtreg, fe` print it.
- `outsample` with `panel_id`, panel identifiers of any type, and gaps in the time variable.
- The result of `readdlm(...; header = true)` is accepted as it is.

### Fixed

- Equations with spaces around the commas, names with a dot or with `_b`, `_t` or `_bstd` inside, and
  wildcards longer than a variable name.
- `time` and `panel_id` as strings, and `nothing` for any option.
- The arguments of the caller are no longer modified or sorted.
- The search after `rmprocs`, and CSV names without the `.csv` extension.
- On Windows, a search after `Random.seed!`, or in a new `@testset`, could stop with `mmap: Access is
  denied`.
- The package loads on Julia 1.6 and 1.7; version 1.0.9 needs Julia 1.8, although it did not say so.
