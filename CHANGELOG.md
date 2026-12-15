# Changelog

What changes for users of GlobalSearchRegression.jl, newest version first.

## Unreleased

### Results that were wrong in released versions

If you published results that use one of these, compute them again. The coefficients of each model were
right, except with `outsample` in 1.0.9, which estimated them with one observation less.

| Result | Affected versions | What was wrong |
|--------|-------------------|----------------|
| `bic` | All, up to 1.0.9 | It counted half of the likelihood term, so it could choose a model that is too small |
| `cp` | All, up to 1.0.9 | It was not Mallows's Cp, and could choose another model |
| `hettest` without `panel_id` (White) | All, up to 1.0.9 | It used an uncentered R², so it rejected homoskedasticity too often |
| `r2`, `r2adj` and `F` with `intercept = false` | All, up to 1.0.9 | `F` was infinite and the R² was not the one of a model without a constant |
| `rmseout` | All, up to 1.0.9 | It used one observation more than `outsample`, the last one of the estimation sample; 1.0.9 also left that one out of the estimation |
| `criteria` with `outsample` | All, up to 1.0.9 | `rmseout` ranked the models too, and in 1.0.9 it replaced `criteria = [:aic]` |
| Standard errors, t statistics, `F` and `r2adj` with `ols_fe` | 1.0.9 | The degrees of freedom did not count the fixed effects |
| `anovaftest` | 1.0.9 | It was not the F test that all the fixed effects are zero |
| `corrtest` with `panel_id` (Wooldridge) | 1.0.9 | It did not cluster by panel, as `xtserial` does |
| `_16` methods | 1.0.7 to 1.0.9 | With many models or observations, the best model could be the first one, whatever the data |

### Changed on purpose

- `rmse` divides by the residual degrees of freedom instead of the number of observations, as Stata's
  Root MSE. As a criterion it now ranks the models as `r2adj` does.
- `aic` and `aicc` include the constant of the likelihood, as Stata's `estat ic`. The ranking of the
  models does not change.
- `bplmtest` uses, for each pair of panels, the periods they share. It equals Stata's `xttest2` with
  balanced panels; with unbalanced ones `xttest2` rejects too often.
- Data with perfect collinearity of any kind, `NaN` or infinite values, or too few observations stop
  with an error that says which variable is the problem.

### Added

- `vce = "robust"` and `vce = "cluster"`, with Stata's small-sample adjustments.
- `outsample` with `panel_id`, panel identifiers of any type, and gaps in the time variable.
- The result of `readdlm(...; header = true)` is accepted as it is.

### Fixed

- Equations with spaces around the commas, names with a dot or with `_b`, `_t` or `_bstd` inside, and
  wildcards longer than a variable name.
- `time` and `panel_id` as strings, and `nothing` for any option.
- The arguments of the caller are no longer modified or sorted.
- The search after `rmprocs`, and CSV names without the `.csv` extension.
- The package loads on Julia 1.6 and 1.7; version 1.0.9 needs Julia 1.8, although it did not say so.
