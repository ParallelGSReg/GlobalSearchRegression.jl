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
| GUM | General unrestricted model: the equation passed as `gsreg`'s first argument, the dependent variable followed by every candidate covariate. Written Stata-like (`"y x1 x2"`, `"y,x1,x2"`), R-like (`"y ~ x1 + x2"`), as a vector of names, or with a wildcard (`"y x*"`). |
| `depvar` | The dependent variable, the first name of the equation. |
| `expvars` | The candidate covariates (explanatory variables), the rest of the equation. |
| `fixedvars` | Covariates present in every model, outside the combinations. |
| `intercept` | Whether every model has a constant (`_cons` in the output); on by default. |
| Criteria | What ranks the models: `r2adj` (higher is better), `aic`, `aicc`, `bic`, `cp` (Mallows), `rmse`, `sse` (in-sample, lower is better) and `rmseout` (out-of-sample RMSE, lower is better). Defaults: `aic`, or `rmseout` when `outsample` is set. `AVAILABLE_CRITERIA` in `src/GlobalSearchRegression.jl` holds the list. |
| `outsample` | How many observations, from the end (per panel id in panel data), are held out to compute `rmseout`; the rest is the in-sample. |
| `ttest` | Whether each model also stores standard errors and t statistics (`bstd`, `t_test`), not only coefficients (`b`). |
| `orderresults` | Whether `results` is sorted by the criteria. |
| `modelavg` | Model averaging: each model gets a weight from its criteria (`weight`), and `average` holds the weighted coefficients. |

## Estimation

| Term | Meaning |
|------|---------|
| `method` | The factorization and the float precision of every regression: `svd`, `qr` or `cho` (Cholesky) × `64`, `32` or `16` bits, as `"qr_32"` (the default). The data is converted once to that type. |
| `estimator` | `ols` for cross-section and time series; `ols_fe` for panel data with fixed effects (within transformation), which requires `panel_id` and `time`. |
| `vce` | The variance-covariance estimator of the standard errors: default (homoskedastic), `robust` (White) or `cluster` (by panel id, panel data only). |
| `time` | The variable that orders the observations; required for time-series residual tests and for panel data. |
| `panel_id` | The variable that identifies each unit of a panel. |
| `parallel` | How many `Distributed` workers share the models; they must already exist (`addprocs`). |

## Diagnostics

| Term | Meaning |
|------|---------|
| `residualtests` | Residual tests per model, stored as p-values: `normtest` (Jarque-Bera), `hettest` (White), and with `time`, `corrtest` (Breusch-Godfrey); in panel data, the panel Wald heteroskedasticity test (Stata `xttest3`) and the Wooldridge serial correlation test (Stata `xtserial`). |
| `paneltests` | Panel specification tests: the ANOVA F test of the fixed effects and the Breusch-Pagan LM test of cross-sectional independence (Stata `xttest2`). |
| SSB | Sum of squares between groups, precomputed for the ANOVA F test. |

## Output

| Term | Meaning |
|------|---------|
| `GSRegResult` | What `gsreg` returns: the options it ran with, `results` (one row per model), `header` (column name to position), `bestmodelindex`, `bestresult` and `average`. |
| Best model | The top model by the first criterion; `to_string` prints it. |
| OBM | The best model's row, which `export_csv` writes to a second file named after the first with the `_OBM.csv` suffix. |
| `resultscsv`, `summary` | Paths where `gsreg` writes every model's row (CSV, plus its `_OBM.csv`) and the printed summary. |
