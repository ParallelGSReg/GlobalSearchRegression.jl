---
description: Canonical vocabulary of GlobalSearchRegression.jl (all-subset regression, criteria, panel tests)
---

# Domain glossary

The terms the code, the docs and the issues use. Use exactly these names, as the keyword arguments
and the code spell them; do not invent synonyms (`features` for covariates, `score` for a
criterion). Where this file and the code disagree, the code wins and this file is corrected.

## The search

| Term | Meaning |
|------|---------|
| All-subset regression | Estimating every combination of the candidate covariates: 2^k − 1 models for k of them, each one a row of `results`. |
| GUM | General unrestricted model: the equation passed as `gsreg`'s first argument, the dependent variable followed by every candidate covariate. Written Stata-like (`"y x1 x2"`, `"y,x1,x2"`), R-like (`"y ~ x1 + x2"`), as a vector of names, or with a prefix wildcard (`"y x*"`, or `"y x."`, which means the same). |
| `data` | The dataset: a `DataFrame`, a matrix with its column names in `datanames`, or a tuple `(matrix, names)`. Only the columns the equation, `fixedvars`, `time` and `panel_id` name are kept, and every row with a missing value in them is dropped before the search. |
| `depvar` | The dependent variable, the first name of the equation. |
| `expvars` | The candidate covariates (explanatory variables), the rest of the equation. |
| `fixedvars` | Covariates present in every model, outside the combinations. |
| `intercept` | Whether every model has a constant (`_cons` in the output); on by default. |
| Criteria | What ranks the models: `r2adj` (higher is better), `aic`, `aicc`, `bic`, `cp` (Mallows), `rmse`, `sse` (in-sample, lower is better) and `rmseout` (out-of-sample RMSE, lower is better). Defaults: `aic`, or `rmseout` when `outsample` is set. `AVAILABLE_CRITERIA` in `src/GlobalSearchRegression.jl` holds the list and each one's direction (`index`). `cp` is filled in after the search, because it uses the largest model's `ncoef` and the smallest `rmse` of all the models. |
| `order` | The combined score that ranks the models: each criterion is standardized across all the models (z-score), signed so that higher is better, and the criteria are averaged with equal weights. With one criterion it ranks exactly as that criterion. |
| `outsample` | How many observations are held out at the end of the data to compute `rmseout`; the rest is the in-sample. In panel data they are the last `outsample` of each panel id, and every id needs at least `outsample + 2`; that path does not work yet (it stops with a `MethodError`). The in-sample must keep at least `INSAMPLE_MIN_SIZE` (20) observations plus one per column. |
| `ttest` | Whether each model also stores the standard error and the t statistic of each coefficient, not only the coefficient. |
| `orderresults` | Whether `results` is sorted by `order`, best first. |
| `modelavg` | Model averaging: each model gets `weight` = exp(−Δ/2), normalized to sum 1, where Δ is the distance of its `order` to the best one; `average` holds the weighted coefficients (renormalized over the models that include each covariate) and the weighted `nobs`, `F` and `order`. |

## Estimation

| Term | Meaning |
|------|---------|
| `method` | The factorization and the float precision of every regression: `svd`, `qr` or `cho` (Cholesky) × `64`, `32` or `16` bits, as `"qr_32"` (the default). The data is converted once to that type. |
| `estimator` | `ols` for cross-section and time series; `ols_fe` for panel data with fixed effects (within transformation), which requires `panel_id` and `time`. |
| `vce` | The variance-covariance estimator of the standard errors: default (homoskedastic), `robust` (White) or `cluster` (by panel id, panel data only). |
| `time` | The variable that orders the observations; required for time-series residual tests and for panel data. |
| `panel_id` | The variable that identifies each unit of a panel. |
| `parallel` | How many `Distributed` workers share the models, between 1 and `nworkers()`; they must already exist (`addprocs`). Without workers the search runs serially. |
| `onmessage` | A callback that receives the progress messages (`"Doing N regressions"`, …); a no-op by default. |

## Diagnostics

| Term | Meaning |
|------|---------|
| `residualtests` | Residual tests per model, stored as p-values in three columns: `normtest` (Jarque-Bera), `hettest` (White) and, with `time`, `corrtest` (Breusch-Godfrey, one lag). In panel data the same columns hold the panel Wald heteroskedasticity test (Stata `xttest3`) and the Wooldridge serial correlation test (Stata `xtserial`). |
| `paneltests` | Panel specification tests: `anovaftest`, the ANOVA F test of the fixed effects, stored as the F statistic (not a p-value), and `bplmtest`, the Breusch-Pagan LM test of cross-sectional independence (Stata `xttest2`), stored as a p-value. |
| SSB | Sum of squares between groups, precomputed for the ANOVA F test. |

## Output

| Term | Meaning |
|------|---------|
| `GSRegResult` | What `gsreg` returns: the options it ran with, `results` (one row per model), `header` (column name to position), `bestmodelindex`, `bestresult` and `average`. |
| `results` columns | `index` (the model's number, which encodes its covariates), then per covariate `<name>_b`, and with `ttest` `<name>_bstd` and `<name>_t` (`NaN` when the model leaves it out), then `nobs`, `ncoef`, `sse`, `r2`, `F`, `rmse`, the criteria, `order`, the test columns and, with `modelavg`, `weight`. `header` maps each name to its position. |
| Best model | The model with the highest `order`; `to_string` prints it, and the model average when there is one. |
| OBM | The best model's row, which `export_csv` writes to a second file named after the first with the `_OBM.csv` suffix. |
| `resultscsv`, `summary` | Paths where `gsreg` writes every model's row (CSV, plus its `_OBM.csv`) and the printed summary. |
