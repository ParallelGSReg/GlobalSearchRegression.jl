---
description: Binding constraints for AI agents and humans changing GlobalSearchRegression.jl
---

# Rules: architecture guardrails

Hard constraints. A change that breaks one needs the maintainers' agreement in its issue first,
not a workaround. Each rule cites what it protects. Rules are numbered for good: other files cite
them by number, so a new rule goes at the end.

1. **Results are the contract.** The same data and options give the same models, coefficients,
   criteria and best model, within the rounding of the precision `method` selects. A change that
   moves a published number is a behavior change, never a refactor: the PR states it with the
   values before and after, and a test pins the new values. Protects: what users cite in papers
   (the `results` matrix of `GSRegResult`, `to_string`, `export_csv`).
2. **Stata is the reference.** Every estimator, variance-covariance option and test follows its
   Stata counterpart: OLS (`reg`), fixed effects (`xtreg, fe`), White and Jarque-Bera residual
   tests, Breusch-Godfrey, the panel Wald test (`xttest3`), Wooldridge (`xtserial`) and the
   Breusch-Pagan LM test (`xttest2`); the three panel tests name their Stata package in a comment
   in [`src/utils.jl`](../../src/utils.jl). A deliberate deviation is written in a comment next to the code and in the docs. Source:
   the Stata `gsreg` command and its Stata Journal article (Gluzmann and Panigo, 2015), and
   [ADR 0001](../../docs/adr/0001-stata-is-the-reference.md).
3. **Parallel equals serial.** `parallel = n` distributes the models across `Distributed` workers
   and `SharedArrays`; the results never depend on the number of workers or the order they finish
   in. A change to the engine ([`src/core.jl`](../../src/core.jl) today, `src/search/` after the
   refactor) is tested with and without workers.
4. **Precision is the user's choice.** `method` names the factorization and the float type
   (`svd`, `qr`, `cho` × `64`, `32`, `16`; default `qr_32`) and the data is converted once to that
   type. Never upcast or downcast against it inside a kernel; a new kernel is a new `method` value,
   and an existing value keeps its meaning: `qr_*` computes a QR factorization, `cho_*` a Cholesky
   factorization of X'X, `svd_*` an SVD. A faster implementation may replace the code, never the
   algorithm the user chose.
5. **The public API follows semver.** The public API is: the exported `gsreg`, `export_csv` and
   `to_string`; every keyword argument of `gsreg` and its default; the fields of `GSRegResult`
   users read (`results`, `header`, `bestresult`, `average`, `bestmodelindex`); the equation
   syntaxes the README documents (Stata, R, Julia); and the columns of the CSV and `_OBM.csv`
   files. A new keyword whose default keeps the old behavior is a minor version; changing or
   removing anything listed here is a major version. Protects: every script that calls `gsreg`.
6. **User errors come from one place.** Validation lives in `validate_parameters`
   ([`src/utils.jl`](../../src/utils.jl) today, `src/interface/validation.jl` after the refactor)
   and its messages are the constants of
   [`src/strings.jl`](../../src/strings.jl); never `error("…")` with a literal message elsewhere.
7. **Few runtime dependencies.** A new runtime dependency needs both maintainers' approval in its
   issue; a standard library is preferred. Every dependency has a `[compat]` entry in
   `Project.toml` (Aqua checks it) and the package commits no `Manifest.toml`.
8. **The archives are frozen.** [`Reproducibility/`](../../Reproducibility/) holds the code and
   data behind the published comparison tables, and [`paper/`](../../paper/) the JuliaCon 2019
   paper. They reproduce published results, so they are never edited or reformatted; new
   benchmarks go in a `benchmark/` folder.
9. **The package writes only what it is asked to.** Files are written only at the paths the user
   passes (`resultscsv`, `summary`); nothing else touches the disk, and nothing reaches the
   network.
10. **One module, one layout.** The package is a single module, without submodules, organized in
    the folders of [project structure](../context/project-structure.md), which follows section 5
    of [`REFACTORING_PLAN.md`](../../REFACTORING_PLAN.md). New code goes into its target file;
    dependencies go one way, in include order (`interface/` last, nothing calls it). A change to
    the layout itself updates the plan and the project structure in the same PR, with the
    maintainers' agreement. Source: [ADR 0002](../../docs/adr/0002-one-module-organized-in-folders.md).
    Protects: a codebase each contributor can find their way in, and
    `@everywhere using GlobalSearchRegression` staying enough for the workers.
11. **A PR keeps every result or changes results on purpose, never both.** Moving code,
    refactoring and speeding it up leave the results matrix unchanged within the tolerances of
    the plan's correctness gate (section 6), checked by the golden tests; a fix or a feature
    that changes results is its own PR, under rule 1. No existing code moves before the golden
    tests exist. Source: [ADR 0003](../../docs/adr/0003-keep-results-or-change-them-on-purpose.md).
    Protects: that a reviewer can tell a refactor from a behavior change.
