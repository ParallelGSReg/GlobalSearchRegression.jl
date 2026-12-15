# 4. Engine

## Criterion

- The results never depend on the number of workers, their ids or the order they finish in
  ([guardrail 3](../../../rules/architecture-guardrails.md)). Each row of the shared matrix is written once. A worker that fails stops
  the search with its error. Running twice in one session gives the same answer.
- What each step writes is what the next one reads, from the equation to the CSV: the covariate order,
  the header, the columns of `results`, the model index, the rows dropped and reordered, `bestresult`,
  `average`, the summary and both files.
- The model loop does not allocate per model, and memory for 2^k − 1 rows is known before it is asked for
  ([performance rules](../../../rules/coding-standards.md#performance)). A claim about speed comes with its benchmark.

## What it reads

- The partition of the models, the writes to the `SharedArray`, and what each worker needs loaded.
- The code that writes a column together with the code that reads it.
- Sessions that added and removed workers, searches with fewer models than workers, and one run per
  family of options reading the CSV back.

## Found here before

- **Workers found by counting.** The search assumed ids 2, 3, 4…, so it failed after `rmprocs`.
- **Two files with one name.** Exporting to a name without `.csv` wrote both files to the same place.
- **A name that looks like a suffix.** Covariates with `_b` or `_t` in their name were mistaken for the
  columns of another one.
- **A projected baseline.** A "980 times faster" compared a measured time with a projected one.
- **Look for** residuals exported in the order of the sorted panel, not of the user's rows.

## What not to report

- Last-digit differences caused by the BLAS.
- Micro-optimizations outside the loop, or costs the [plan](../../../../REFACTORING_PLAN.md) already
  schedules.
