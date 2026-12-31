# 2. Numbers and data

## Criterion

Every number `gsreg` returns is Stata's, on the data people bring, in every precision and with any
number of workers, and a test fails when it changes. It runs whenever `src/`, `test/` or
`benchmark/` change, and decides most of what blocks.

Ask each question of every changed function and test. Each is followed by a defect it once caught or
let through here.

### The formula

- **Does each coefficient, standard error, criterion, test statistic and ranking equal its Stata
  counterpart?** Degrees of freedom and small-sample adjustments included: with and without
  intercept, OLS and fixed effects, with and without `outsample`, and each `vce`
  ([guardrail 2](../../../rules/architecture-guardrails.md)). Compute the value by hand, or with a few
  lines of Julia from the "Methods and formulas" of the Stata manual or the `.ado`, and compare it
  with what `gsreg` returns: reading alone missed wrong formulas here for years. *The standard errors
  of `ols_fe` forgot the fixed effects in their degrees of freedom; `bic` used half its likelihood
  and could choose a model that is too small.*
- **Does each hypothesis test reject about 5% of the time at 5% under its null?** Simulate data
  under the null with a fixed seed, balanced and unbalanced: a formula that looks right and rejects
  40% is wrong. *`bplmtest` scaled by the shortest panel and rejected about 90% of the time under
  independence; the Wooldridge test did not cluster by panel, as `xtserial` does.*
- **Does a number that changes say so**, with its value before and after, in the PR and the
  changelog ([guardrail 1](../../../rules/architecture-guardrails.md))?

### Precision

- **Does each kernel compute in the float type of `method`, with the factorization it names**
  ([guardrail 4](../../../rules/architecture-guardrails.md)), and stay accurate on data of real
  scale? No explicit inverse where a solve does, rank checked where regressors can be collinear, no
  overflow or lost sum in `_16` and `_32`. Compare with the same model in `svd_64`. *`qr_*` ran
  Cholesky, which squares the condition number `qr` was picked to avoid; counts and sums in Float16
  gave a `NaN` order and the first model as the best one.*

### The data people bring

- **Does it work, or stop with an error that names the problem?** Missing values, `NaN`, gaps in
  time, undated rows, unbalanced panels, panels of one or two rows, ids that are strings or large
  integers, a constant column, collinear covariates, fewer observations than parameters, a `Matrix`,
  a `DataFrame` or the tuple of `readdlm`. Cross each option of the README with each kind of data,
  and run the doubtful pairs. *The panel tests needed ids 1, 2, 3…; the Wooldridge test took
  differences across a gap in time.*
- **Is an unknown ever shown as a number?** A statistic that cannot be computed is `NaN`, not 0 or
  1; a model that failed never enters the ranking; dropped rows are counted where the user sees
  them. Follow `NaN` through the criteria, the `order` column, the averages and the CSV. *A panel
  with one or two rows made a p-value 0; `average` held uninitialized memory in the columns it does
  not fill; rounding noise entered the White test as a regressor.*
- **Does the caller get the data back as it was passed?** *The `DataFrame` of the user came back
  sorted.*

### The engine

- **Do the results depend on the number of workers, their ids, the order they finish in or the
  system?** ([guardrail 3](../../../rules/architecture-guardrails.md)) Each row of the shared matrix
  is written once, a worker that fails stops the search with its error, and two searches in one
  session give what each gives alone. *The search assumed worker ids 2, 3, 4…, so it failed after
  `rmprocs`; on Windows, a later search with the same seed wrote over the results of an earlier
  one.*
- **Is what each step writes what the next one reads?** From the equation to the CSV: the covariate
  order, the header, the columns of `results`, the model index, the rows dropped and reordered,
  `bestresult`, `average`, the summary and both files. Read the code that writes a column with the
  code that reads it, and change every copy: `GSPR_store_results!` exists four times. *Covariates
  with `_b` or `_t` in their name were taken for the columns of another one; exporting to a name
  without `.csv` wrote both files to one place. Look for residuals exported in the order of the
  sorted panel, not of the rows of the user.*
- **Does the model loop allocate per model, and is the memory for 2^k − 1 rows known before it is
  asked for?** ([performance rules](../../../rules/coding-standards.md#performance)) A claim about
  speed comes with its benchmark, before and after on one machine. *A "980 times faster" compared a
  measured time with a projected one.*

### Tests

- **Would each new test fail with the line it covers reverted?** Break the line in a copy and run
  it. *A suite called `gsreg` with every option and compared almost nothing, so several statistics
  were wrong with every test passing.*
- **Where does each expected value come from?** An analytic case, a published dataset, or the Stata
  command that printed it ([testing rules](../../../rules/coding-standards.md#testing)). A value
  copied from the output of the package pins the bug; random data with no fixed seed, or a tolerance
  the old value passes, proves nothing.
- **Is a failure path tested as a failure, and an engine change with and without workers?**

## Where to look

`src/`, [`test/reference/`](../../../../test/reference/), and the
[`results-review`](../../results-review/SKILL.md) checklist for a statistic that changes.

## What not to report

A deviation from Stata that the code comment and the docs state. Differences within the rounding of
the precision, last digits the BLAS changes, or a `Float64` whose comment says it is deliberate. A
change stated with its before and after, when the new value is the right one. Data no option claims
to support, and a clear error for a case that cannot be estimated. Coverage on its own, a test for
code no one can reach, and tests CI already shows failing. Optimizations outside the loop, or costs
the [plan](../../../../REFACTORING_PLAN.md) already schedules.
