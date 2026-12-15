# GlobalSearchRegression.jl: refactoring, performance and Stata-validation plan

**Status:** proposal, open for discussion. Nothing in it is implemented on `master`.

**Origin:** Demian Panigo's plan of 2026-09-29 (commit `9231d91`, branch
`bench-apple-silicon-fp16`, which also holds his benchmark scripts and a pure-Julia Cholesky
kernel). This version was checked against `master` on 2026-12-14: it reorders the stages, fixes
the claims that did not hold against the code, and revises the target structure.
[Section 10](#10-changes-from-the-original-plan) lists every change.

## 1. Goals and non-goals

**Goals**, in order of priority:

1. **Every number is right**, and proven right against Stata, the package's reference.
2. **The search is faster**, with every speed-up measured before and after on the same machine.
3. **The code is safe to change**: no function with 28 positional arguments, no four copies of
   the same function, and each concern in its own file.

**Non-goals:**

- A machine-learning pipeline (feature extraction, Lasso screening, cross-validation). That was
  ModelSelection.jl, now archived; parts of it can come back later as separate, optional work.
- A graphical interface.
- Breaking the public API (`gsreg`'s keywords, the `method` values, the `results` columns, the
  CSV layout) outside a major release.

## 2. Principles

These restate the [architecture guardrails](.agents/rules/architecture-guardrails.md) for this
plan.

- **A PR either keeps every result or changes results on purpose, never both.** Refactors and
  speed-ups must leave the results matrix unchanged within the tolerances of
  [section 6](#6-the-correctness-gate). Bug fixes and new estimators change results, each in its
  own PR, with the values before and after.
- **Stata decides.** A difference with Stata is a bug until the Stata source (`.ado`) shows it is
  a documented, intentional choice.
- **No claim without a measurement.** Speed-ups are reported with the benchmark, the machine, and
  the numbers before and after. Projected or extrapolated baselines are not baselines.
- **`method` is a promise.** `qr_*` computes a QR factorization, `cho_*` a Cholesky factorization
  of X'X, `svd_*` an SVD, in the precision the suffix names. A faster kernel may replace the
  implementation, not the algorithm the user picked.
- **One module.** Folders organize the code; there are no submodules. ModelSelection.jl's
  submodules cost more in plumbing than they bought, and a single module keeps
  `@everywhere using GlobalSearchRegression` simple for the workers.

## 3. Where we start

Facts from `master` that shape the plan:

| Fact | Where | Consequence |
|------|-------|-------------|
| The engine's inner function takes 28 positional arguments | `gsreg_single_proc_result!`, `src/core.jl` | Any new option touches every call site; the structs of [section 5](#5-target-structure) fix it |
| `GSPR_store_results!` takes 29 positional arguments and exists in four copies, one per combination of `residualtests` and `paneltests` being `Nothing` or `Bool` | `src/utils.jl` | Outer dispatch with `Val` collapses them into one |
| `src/utils.jl` holds 1,200 lines: parsing, validation, data preparation, kernels, tests and output | `src/utils.jl` | The new layout splits it |
| Each model's columns are found by printing its index as a binary string | `get_selected_cols`, `src/utils.jl` | Allocates per model; bit operations do it without allocating |
| `var(y)` is recomputed for every model | `r2 = 1 - var_er / var(depvar_data)`, `src/utils.jl` | A loop invariant to hoist |
| Beyond Aqua, the test suite checks results only for `outsample` without `panel_id` and for the `readdlm` input; everywhere else it checks that `gsreg` runs | `test/runtests.jl` | It cannot act as a correctness gate yet: Stage 0 builds one |
| Known defects: `outsample` with `panel_id` stops with a `MethodError` (`in_sample_mask_func` types `id_count` as a vector), and correcting the type alone gives wrong coefficients, because `within_transformation` uses group means that include the held-out rows; `vce = "robust"` is HC0 where Stata uses HC1 (#16, to confirm). #6 and #15 are fixed | `src/utils.jl`, issues | They are fixed in Stage 3, after the gate exists |
| The White test regresses e² on ŷ and ŷ² with an uncentered R² (Wooldridge's special form), not the full cross-product test of `estat imtest, white` | `GSPR_residual_tests`, `src/utils.jl` | The Stata reference must be the same special form; the uncentered R² needs checking |
| Parallelism is `Distributed` + `SharedArrays`, chosen by the public `parallel` option | `src/core.jl` | Switching to threads is an API decision, not only a performance one |

## 4. Roadmap

Each stage has an exit condition. A stage starts when the previous one has met it, except that
Stage 4 can overlap Stage 2.

### Stage 0: the safety net (no change under `src/`)

1. **Golden results.** Generate a set of datasets with fixed seeds (cross-section, time series,
   balanced and unbalanced panels, with and without missing values) and store them in
   `test/reference/data/`. Run `master` over a matrix of configurations (each `estimator` and
   `method`, with and without `ttest`, `vce`, `outsample`, `residualtests`, `paneltests`,
   `fixedvars`, `modelavg`) and store each `results` matrix and `average` in
   `test/reference/golden/`. The tests compare the full matrices with the tolerances of
   [section 6](#6-the-correctness-gate).
2. **Stata reference values** for what `master` already implements. Each value comes with the
   `.do` file that produced it, in `test/reference/stata/`, and is stored as TOML (a standard
   library, so no new test dependency):
   - `regress`, `regress, vce(robust)`, `xtreg, fe`, `xtreg, fe vce(cluster id)`;
   - the residual tests: Jarque-Bera, White in its special form, Breusch-Godfrey (`estat
     bgodfrey, lags(1)`, checking the `nomiss0` choice), `xttest3`, `xtserial`;
   - the panel tests: the ANOVA F of `xtreg, fe` and `xttest2`.

   A value that differs today is recorded as `@test_broken` with its issue number, so the gap is
   visible and the fix in Stage 3 flips it to `@test`.
3. **The benchmark suite** in `benchmark/`, with its own `Project.toml` (BenchmarkTools is not a
   package dependency) and the protocol of [section 7](#7-benchmark-protocol). Demian's scripts on
   `bench-apple-silicon-fp16` are the starting point. The first run records the baseline in
   `benchmark/RESULTS.md`.

**Exit:** the tests assert results against the golden files and Stata; the baseline is recorded.

### Stage 1: structural refactor, results unchanged

1. Introduce `SearchConfig` and `PanelContext` ([section 5.3](#53-the-structs)) and pass them
   instead of the positional arguments.
2. Collapse the four `GSPR_store_results!` copies with outer dispatch: `Val` flags resolved once
   per search, so the compiler drops the unused diagnostics from the inner loop.
3. Move the code into the layout of [section 5](#5-target-structure), one folder per PR.
4. Replace the binary-string column selection with bit operations.

**Exit:** the golden tests pass unchanged; no benchmark slows down by more than 5%.

### Stage 2: performance, results unchanged within tolerance

Every experiment follows the loop below and gets a row in `benchmark/RESULTS.md`, accepted or
not:

```text
baseline (fixed data and seed) → one hypothesis, one diff → correctness gate (section 6)
   → fails: discard
   → passes: benchmark → faster beyond noise: keep, record → slower or noise: discard, record
```

| ID | Hypothesis | Notes |
|----|------------|-------|
| E1 | Pinning BLAS to one thread per worker (`BLAS.set_num_threads(1)`) removes oversubscription | Cheap and probably large: today every worker may also start BLAS threads. Run it first, since it changes every other measurement |
| E2 | Hoisting loop invariants (`var(y)`, the in-sample slice of the data) out of the per-model loop | |
| E3 | Giving each worker contiguous blocks of models instead of interleaved ones reduces false sharing on `SharedArray` rows | Check the load balance too: model size grows with the index's bit count |
| E4 | A preallocated, contiguous per-worker workspace for the selected columns speeds up the factorizations | |
| E5 | **Gram-matrix search:** compute X'X, X'y and y'y once for all candidate columns; each model's normal equations are a principal submatrix, so a model costs O(k³) instead of O(N·k²), and SSE = y'y − b'X'y | New in this revision, and likely the largest win for large N. It is exactly the `cho_*` algorithm, so it applies to `cho_*` only. Residuals are still computed when `residualtests`, `vce` or `outsample` need them |
| E6 | Visiting models in Gray-code order and updating the factorization instead of recomputing it | Only after E5, which removes most of the gain for `cho_*`. For `qr_*` it needs periodic refactorization to bound the drift in Float32, and the `index` column must keep its meaning |
| E7 | Pure-Julia kernels for small k beat LAPACK's call overhead | Demian's smoke tests. Apply them to `cho_*`; for `qr_*` write a pure-Julia Householder QR, not Cholesky ([section 8](#8-findings-on-the-current-kernel-branch)) |
| E8 | Threads instead of `Distributed` | Measure first. Adopting it changes what `parallel` means: either a new option or a major release |
| E9 | Float16 storage with Float32 accumulation, on hardware with native FP16 | See the Float16 audit below. Decides whether the `*_16` methods stay |

**The Float16 audit (E9).** Float16 has an 11-bit significand and a maximum of 65,504.
Standardizing the data removes the overflow risk only while N stays below that maximum, and it
does not fix the precision: a running sum in Float16 stops changing once it is about 2,048 times
larger than the terms it adds, so X'X over a few thousand rows is wrong if accumulated in
Float16. The kernel must accumulate in Float32 at least, and the audit compares against the
Float64 results: the maximum relative error of the coefficients and the criteria, whether the best
model is the same, and the rank correlation of the top 100 models. If standardization is used, the
coefficients are mapped back to the original scale before they are stored.

**Exit:** `benchmark/RESULTS.md` holds every experiment; the accepted ones pass the gate.

### Stage 3: fixes that change results

One PR per issue, each a patch release with the change stated in the release notes: `outsample`
with `panel_id`, #16 (HC1, if Stata confirms it), and every `@test_broken` that Stage 0 found. #15
(`outsample` without `panel_id`) and #6 (the `readdlm` tuple) were fixed ahead of the gate, with
their own result tests (#17, #18). The golden files are regenerated in the same PR, and the PR
shows the values before and after.

### Stage 4: new econometrics

Each one is a minor release, validated against Stata before it merges, and lands as its own PR:

| Feature | Stata reference |
|---------|-----------------|
| Random effects (FGLS, Swamy-Arora) | `xtreg, re` |
| Sosa-Escudero and Bera tests (random effects, serial correlation) | `xttest1` |
| Mundlak test | Auxiliary regression with group means, then `test` |
| Pesaran CD test of cross-sectional dependence | `xtcsd, pesaran` |
| Joint significance (F or Wald) | `testparm` |

The original plan cites files that are not in this repository (`src/estimators.jl`,
`src/residualtests.jl`, `src/specificationtests.jl`) and an `estimator = "re"` option, with
notes on known differences from Stata. They seem to come from a local development copy that has
some of this work done; see [section 9](#9-decisions-needed).

### Stage 5: output and documentation

The summary gets one block for residual tests and one for specification tests; every new
`results` column is documented in the README with its meaning and whether it holds a statistic or
a p-value; `gsreg` and `to_string` get docstrings; the Documenter site deploys from GitHub
Actions.

## 5. Target structure

### 5.1 The layout

```text
src/
├── GlobalSearchRegression.jl   Module root: using, the include order, exports. Nothing else
├── constants.jl                Defaults (*_DEFAULT), AVAILABLE_* lists, the criteria table
├── strings.jl                  Every user-facing error message
├── types.jl                    SearchConfig, PanelContext, GSRegResult
├── data/
│   ├── samples.jl              In-sample and out-of-sample masks
│   ├── panel.jl                Group ranges, within and first-difference transforms, SSB
│   └── prepare.jl              Column filter, missing rows, sorting, conversion to the method's type
├── estimators/
│   ├── factorizations.jl       The qr, cho and svd kernels per precision, small-k kernels
│   ├── vce.jl                  Homoskedastic, robust and cluster covariance
│   ├── ols.jl                  One model: ols and ols_fe
│   └── fgls.jl                 Random effects (Stage 4)
├── diagnostics/
│   ├── residual_tests.jl       Jarque-Bera, White, Breusch-Godfrey, xttest3, xtserial
│   └── specification_tests.jl  ANOVA F, xttest2; later xttest1, Mundlak, Pesaran CD
├── output/
│   ├── layout.jl               The results columns and the header: the CSV contract
│   ├── summary.jl              to_string and show
│   └── export.jl               export_csv and the _OBM.csv file
├── selection/
│   ├── criteria.jl             aic, aicc, bic, cp, r2adj, rmse, rmseout, sse; the composite order
│   └── averaging.jl            Model weights and averages
├── search/
│   ├── combinations.jl         Model index ↔ covariate set, with bit operations
│   ├── kernel.jl               Evaluates one model and writes its row
│   └── parallel.jl             Work partition across workers (SharedArrays), best model
└── interface/
    ├── equation.jl             Equation parsing, wildcards, datanames
    ├── validation.jl           validate_parameters, and resolving defaults (criteria, datatype)
    └── gsreg.jl                The public gsreg methods (equation form and symbol form)
```

The order is the include order and the direction of the dependencies: a file calls only what
comes before it. `output/layout.jl` comes early because `selection/` and `search/` write rows
through its header; `interface/` comes last because it calls everything, and nothing calls it.

```text
test/
├── runtests.jl, aqua.jl
├── interface/, data/, estimators/, diagnostics/, search/, selection/, output/
│                               One test file per source file, in the same folders
└── reference/
    ├── data/                   Generated datasets (fixed seeds) and the script that makes them
    ├── golden/                 Results of master per configuration (Stage 0)
    └── stata/                  Stata values as TOML, with the .do files that produced them

benchmark/
├── Project.toml                BenchmarkTools and friends; not package dependencies
├── suite.jl                    The fixed benchmark matrix (section 7)
├── experiments/                One script per experiment that needs its own driver
└── RESULTS.md                  Every run: experiment, machine, numbers, decision
```

### 5.2 Why this layout and not the original one

| Change from the original | Reason |
|--------------------------|--------|
| `validation.jl` moves from `preprocessing/` to `interface/` | It checks what the user passed, and its messages are part of the public behavior (guardrail 6); data preparation is internal |
| New `selection/` with `criteria.jl` | The original layout had no place for the criteria or the composite `order`, which decide the best model: the core of the package |
| `model_averaging.jl` moves from `engine/` to `selection/` | Averaging runs after the search, on the ranking; it has nothing to do with workers |
| New `search/combinations.jl` | The mapping between a model's index and its covariates is part of the contract (the `index` column) and is where a Gray-code order would live |
| New `output/layout.jl` | The order and names of the results columns are the CSV contract (guardrail 1); today they are spread across `get_result_header` and `get_data_position` |
| `display/` becomes `output/` | It also writes files, not only displays |
| `constants.jl` leaves the module root | The root file stays a table of contents |
| The list is in dependency order, with `output/` before `selection/` and `search/`, and `interface/` last; inside a folder too (`prepare.jl` after `samples.jl` and `panel.jl`, `ols.jl` after `vce.jl`) | `selection/` and `search/` write rows through `output/layout.jl`'s header, `preprocess_data` calls the masks and transforms, a model's estimate computes its covariance, and `interface/` calls everything; a one-way order keeps the folders from tangling |
| `panel.jl` sits in `data/`, not in `estimators/` | `ols_fe` and the future random-effects estimator share the transforms, and so do the panel tests |
| `test/` mirrors `src/`, plus `reference/` | A change to a source file points to its test file; reference values live next to the code that produces them |
| `benchmark/` gets its own `Project.toml` | Benchmark tools must not become dependencies of the package (guardrail 7) |

The folders are created as code moves into them, in Stage 1, not up front.

### 5.3 The structs

```julia
# Immutable search configuration, built once by the interface after validation.
struct SearchConfig
    estimator::Symbol                 # :ols, :ols_fe (later :re)
    method::Symbol                    # :qr, :cho, :svd
    datatype::Type{<:AbstractFloat}   # Float64, Float32, Float16
    intercept::Bool
    ttest::Bool
    vce::Union{Nothing, Symbol}       # nothing, :robust, :cluster
    outsample::Int
    criteria::Vector{Symbol}
    residualtests::Bool
    paneltests::Bool
end

# Precomputed panel state, built once by data/panel.jl.
struct PanelContext{T<:AbstractFloat}
    id_column::Vector{Int}
    time_column::Vector{Int}
    group_ranges::Vector{UnitRange{Int}}   # Contiguous rows of each id after sorting
    id_count::Int
    datadiff::Matrix{T}                    # First differences, for xtserial
    datadiff_id_column::Vector{Int}
    SSB::T                                 # Between sum of squares, for the ANOVA F test
end
```

Two choices differ from the original: `residualtests` and `paneltests` are plain `Bool` fields
(the `Val` flags are built from them once, at the outer call, so the struct itself is not
parameterized), and the fields for Stage 4 (the between matrix, group means for Mundlak,
harmonic T) are added with the features that use them.

## 6. The correctness gate

The original gate compared the results with an absolute tolerance of 10⁻⁶. In Float32 that
cannot pass: an AIC around 1,000 carries an absolute rounding error near 10⁻⁴. The gate compares
the full `results` matrix, column by column, with a tolerance relative to each precision:

| Precision | Relative tolerance | Also required |
|-----------|--------------------|---------------|
| Float64 | 1e-10 | Same `NaN` positions; same best model; same `average` within tolerance |
| Float32 | 1e-4 | Same `NaN` positions; same best model |
| Float16 | 1e-2 | Same best model; rank correlation of the top 100 models above 0.99 |

These are starting points: Stage 0 measures how far two correct implementations drift (for
example, by changing only the summation order) and adjusts them. A refactor in Stage 1 should
reproduce Float64 results exactly, and a difference there is investigated, not tolerated.

## 7. Benchmark protocol

- **Matrix:** K ∈ {10, 15, 20} covariates (1,023 to 1,048,575 models), N ∈ {100, 1,000,
  10,000}, methods `qr_32`, `cho_32`, `cho_64`, `svd_64`; plain, and with
  `ttest = true, residualtests = true`; 1 worker and P workers.
- **Measurement:** after a warm-up run, the median of at least 5 runs; models per second,
  allocated memory and GC time. BLAS threads are set explicitly on every worker.
- **Record:** in `benchmark/RESULTS.md`, one row per run with the commit, the experiment, the
  machine (CPU, cores, memory), the Julia version and the numbers. A speed-up compares two rows
  on the same machine.
- **Hardware for Float16 (E9):** native FP16 arithmetic exists on Apple Silicon (ARMv8.2 FP16),
  AWS Graviton 3 and 4, Intel Sapphire Rapids and later (AVX-512 FP16) and AMD Zen 5; Zen 4 only
  converts (F16C). The `macos-latest` runners in CI are Apple Silicon, so a manual
  (`workflow_dispatch`) benchmark workflow can cover that case; Demian's
  `bench_apple_silicon.yml` is the starting point, pinned and least-privilege like the other
  workflows.

## 8. Findings on the current kernel branch

The branch `bench-apple-silicon-fp16` changes `ols` in `src/utils.jl`. Before any of it moves to
`master`:

- **`qr_*` now runs Cholesky.** The new kernel sends both `met == 'q'` and `met == 'c'` to a
  Cholesky factorization of X'X, and only falls back to `qr` when Cholesky fails. That changes
  what `qr_*` computes and loses its numerical advantage: X'X squares the condition number, which
  matters most in Float32 and Float16, the precisions this work targets.
- **The ~980× figure for `qr_32` has no measured baseline.** The log compares 6.69 s against
  "~6,560 s projected". A projection is not a baseline, and the speed-up mostly reflects that
  `qr_32` now runs Cholesky. It must be re-measured against `master`, and against a pure-Julia
  QR for a fair comparison.
- **The 2.91× for `cho_32` (18.74 s to 6.44 s, 500 × 21, 8 workers) is the solid result.** It
  comes from the pure-Julia kernel on small matrices, which is a sound idea. It needs the protocol of
  section 7 (repeated runs, BLAS threads pinned) and the gate of section 6 (the full results
  matrix, not only the best model's AIC).
- **The Float16 kernel accumulates in Float16** (`s = zero(T)` in the Gram loop), with the
  precision loss described in the Float16 audit.
- **"41/41 unit tests pass"** does not match this repository, which had 2 `@test` plus Aqua; it
  likely refers to the local development copy.

## 9. Decisions needed

| Question | Options | Recommendation |
|----------|---------|----------------|
| The local development copy with random effects and specification tests | Bring it in as Stage 4 PRs, or rewrite from this plan | Bring it in, one feature per PR, each validated against Stata |
| Keep the `*_16` methods | Keep, keep only with native-FP16 hardware, or deprecate | Decide with the E9 audit |
| Threads or `Distributed` | Keep `Distributed`, add a threads option, or switch in a major release | Decide with E8's numbers |
| The minimum Julia version | Keep `julia = "1"`, or declare `1.10` (what CI tests) | Declare `1.10` in the next minor release |
| Golden files after an intentional change | Regenerate in the same PR, or in a follow-up | Same PR, with the before and after in the description |

## 10. Changes from the original plan

- **Order of the stages.** The safety net (golden results and Stata values) comes first, before
  any optimization: the current suite cannot tell whether a speed-up changed a result.
- **Refactors, fixes and features are separate stages,** so no PR mixes "same results" with
  "different results".
- **Correctness gate:** relative tolerances per precision and the full results matrix, instead
  of an absolute 10⁻⁶ that Float32 cannot meet and a check of the best model's AIC only.
- **New experiments:** BLAS thread pinning (E1) and the Gram-matrix search (E5); Gray-code
  updating (E6) is evaluated after E5.
- **Float16:** accumulate in Float32 at least; standardization does not fix precision; an
  explicit audit decides the methods' future.
- **`method` keeps its meaning:** `qr_*` stays a QR factorization.
- **Structure:** `selection/` for the criteria and averaging, `interface/` for validation,
  `output/layout.jl` for the column contract, `search/combinations.jl` for the model index,
  `test/` mirroring `src/`, and `benchmark/` with its own environment.
- **Stata references:** the White test is the special form the code computes, not
  `estat imtest, white`; Breusch-Godfrey needs the `nomiss0` choice checked; reference values
  are stored as TOML with their `.do` files.
- **Removed:** the copy of the kernel code (it lives on the branch), the links to local paths on
  a personal machine, and the per-machine notes; the hardware table is condensed into
  section 7.
- **Facts corrected against `master`:** the largest signatures take 28 and 29 positional
  arguments, not 34; the test suite
  had 2 `@test`; the estimators are `ols` and `ols_fe` (`fe` and `re` do not exist yet); the
  panel tests are stored as `anovaftest` (the F statistic) and `bplmtest` (a p-value).
