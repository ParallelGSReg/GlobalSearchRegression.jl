---
description: Coding standards for AI agents and humans working in GlobalSearchRegression.jl (Julia 1.10 LTS and later)
---

# Rules: coding standards

Binding checklist. Where a rule protects a guardrail, it names it; the guardrail keeps the reason.
The Julia rules follow the manual of the LTS release, Julia 1.10: the
[Style Guide](https://docs.julialang.org/en/v1.10/manual/style-guide/), the
[Performance Tips](https://docs.julialang.org/en/v1.10/manual/performance-tips/) and the
[Documentation](https://docs.julialang.org/en/v1.10/manual/documentation/) chapters. Where this
file is silent, the manual decides.

**Scope.** New and changed code follows every rule. Much of the existing code predates them
(untyped `GSRegResult` fields, non-`const` globals in `src/strings.jl`, `[]` containers, `@simd`
on non-numeric loops): it is brought in line when the refactor of
[`REFACTORING_PLAN.md`](../../REFACTORING_PLAN.md) moves it, not in drive-by edits to a PR about
something else.

## Versions and dependencies

- The package supports the Julia versions `tests.yaml` runs: the LTS (1.10) and the latest
  release. Code must run on 1.10, so do not use what arrived later; the manual marks each such
  feature with a `compat` note. The usual traps:

  | Not on 1.10 | Since | Use instead |
  |-------------|-------|-------------|
  | `public` declarations | 1.11 | Export the name, or document it as public in its docstring and `docs/src/api.md` |
  | `Memory{T}` | 1.11 | `Vector{T}` |
  | `Base.ScopedValues` | 1.11 | Pass the value as an argument |
  | `@main` | 1.11 | Not needed in a package |
  | `Threads.@threads :greedy` | 1.11 | `:static` or `:dynamic` |
  | `Base.Lockable` | 1.11 | A `ReentrantLock` next to the data |

  A change that needs a newer Julia raises `julia` in `[compat]` in the same PR and says so.
- Dependencies and their bounds live only in `Project.toml`, with a `[compat]` entry each,
  standard libraries included. Test-only packages go in `[extras]` and `[targets]`, never in
  `[deps]`. Never commit a `Manifest.toml` ([guardrail 7](architecture-guardrails.md)).
- A new runtime dependency needs approval ([guardrail 7](architecture-guardrails.md)). An
  optional integration with another package is a package extension (`[weakdeps]` and
  `[extensions]`), not a dependency.

## Layout and formatting

- Four spaces per indent level, no tabs. The older files mix tabs and spaces: do not reindent
  lines you are not changing, so a diff shows only what changed.
- Lines up to 92 characters where it reads well; a long formula may run longer rather than break
  at an odd place.
- One concern per file; `src/GlobalSearchRegression.jl` lists the `include`s in dependency order
  and the exports, and holds no logic. The folders are those of
  [project structure](../context/project-structure.md); no submodules.
- `using` lists what the file needs from each package (`using LinearAlgebra: qr, cholesky`) in new
  files; `import` only to extend a function of another module (`import Base: show`), or write
  the qualified name (`Base.show(io::IO, ...)`).
- No parentheses around `if` and `while` conditions; no semicolons at line ends; spaces around
  binary operators and after commas; `x === nothing` (or `isnothing(x)`), not `x == nothing`.
- Comments say why, not what. Remove commented-out code instead of committing it; git keeps the
  history.

## Naming

- Modules and types in CamelCase (`GSRegResult`); functions and variables in lowercase, with
  underscores where the words would run together (`select_criteria`, `in_sample_mask`);
  constants in UPPER_CASE.
- A trailing `!` on every function that mutates any of its arguments, and the mutated argument
  first, after a function argument if there is one, as in Base (`map!(f, dest, src)`).
- Argument order as in Base: function, IO stream, mutated input, type, other inputs, then
  keywords.
- Names are the domain's: the [glossary](../context/domain-glossary.md) gives them. No
  abbreviations that the glossary does not use.

## Types and functions

- Write functions, not scripts: no work at module top level beyond constant definitions.
- Module-level globals are `const`. An untyped global in a hot path is a type instability in
  every function that reads it.
- Struct fields have concrete types, or type parameters (`struct PanelContext{T<:AbstractFloat}`);
  never an abstract or missing field type in a type the engine reads. Prefer immutable `struct`s;
  `mutable struct` only for state that changes after construction.
- Containers have a concrete element type: `Symbol[]`, `Vector{Int}()`, `Float64[]`, never `[]`
  (a `Vector{Any}`).
- Argument annotations are for dispatch, not for documentation: accept the abstract type the
  function needs (`AbstractMatrix{<:Real}`, `AbstractVector`), not `Matrix{Float64}`, so views
  and other array types work. Handle argument diversity in the caller (convert once), not in
  every method.
- Avoid odd type unions in signatures. `Union{Nothing, T}` is for an argument whose absence means
  something; a new keyword takes a real default instead (`outsample::Int = 0`). The existing
  public keywords keep their types until a major release ([guardrail 5](architecture-guardrails.md)).
- No type piracy: extend a Base or stdlib function only for a type this package owns. No method
  ambiguities. Aqua fails the tests on either.
- Constructors return an instance of their own type.
- `Val` dispatch only for a few values known at the outer call (whether to run the residual
  tests), resolved once per search; never build a `Val` from runtime data inside the model loop.
- No trivial anonymous functions (`x -> f(x)` is `f`); no `try`/`catch` for control flow; no
  macros where a function does the job.

## Errors, output and logging

- A user error is detected in validation, before any work, and thrown with a message constant
  from `src/strings.jl` ([guardrail 6](architecture-guardrails.md)). New checks throw the
  specific exception type (`throw(ArgumentError(MESSAGE))`, `DomainError`, `DimensionMismatch`);
  the existing ones throw `ErrorException` through `error(...)`, and changing that type is a
  change of the public behavior ([guardrail 5](architecture-guardrails.md)).
- `src/` does not print. Progress goes through the `onmessage` callback; warnings through
  `@warn`; the summary through `to_string` and `Base.show`. A new display method defines
  `Base.show(io::IO, ::MIME"text/plain", x)` for the rich form and keeps `show(io, x)` compact.
- The package writes files only where an option asks for them (`resultscsv`, `summary`)
  ([guardrail 9](architecture-guardrails.md)), and closes them on every path (`open(f, "w") do
  io ... end`).

## Documentation

- Every exported name has a docstring; `docs/src/api.md` renders them. A docstring opens with the
  signature in an indented code block, then one sentence in the imperative ("Estimate every
  model of ..."), then the details. Keyword arguments go in a `# Arguments` list only when there
  are several; `# Examples` use `jldoctest` blocks with small generated data and a fixed seed.
- A change to an option, a default, an output column or a test statistic updates `README.md` and
  `docs/src/` in the same PR.
- A removed or renamed public name goes through `Base.@deprecate` for at least one minor release
  before it disappears.

## Numerics

- Estimate each model in the type `method` selected; never mix `Float64` literals into a
  `Float32` or `Float16` kernel (write `one(T)`, `zero(T)`, `T(0.5)`), and write generic code over
  `T<:AbstractFloat` ([guardrail 4](architecture-guardrails.md)). Code that deliberately
  computes a statistic in `Float64`, or accumulates in a wider type, says so in a comment.
- `method` names the algorithm: `qr_*` computes a QR factorization, `cho_*` a Cholesky
  factorization of X'X, `svd_*` an SVD. A faster kernel may replace the implementation, never
  the algorithm the user chose.
- A statistic that follows a Stata command says which one in a comment, with the formula's degrees
  of freedom when they differ from the textbook ([guardrail 2](architecture-guardrails.md)).
- Prefer a factorization to an explicit inverse (`F \ y`, not `inv(X'X) * X'y`); check rank and
  conditioning where a regressor set can be collinear, and fail with
  `NON_LINEARLY_INDEPENDENT_EXPVARS` rather than return garbage.
- Compare floats with `isapprox` and a tolerance, never `==`, except to check exact sentinels
  (`isnan`, `iszero`).

## Performance

- The model loop runs millions of times: keep it type-stable (`@code_warntype` clean; JET's
  `@report_opt` locally if available) and allocation-free in steady state.
- Put the hot loop behind a function barrier: the outer function sorts out types and options,
  then calls a kernel whose argument types are concrete.
- Preallocate buffers outside the loop and reuse them; use views (`@view`, `@views`) for slices
  you only read, and copy into a contiguous buffer when a factorization reads it many times.
- Traverse arrays in memory order: Julia is column-major, so the first index varies fastest in
  the inner loop.
- Fuse vectorized expressions with dots (`@. r = y - yhat`) instead of creating temporaries.
- Closures in hot code must not capture a variable that is reassigned (it is boxed); pass it as an
  argument or bind it with `let`.
- `@inbounds` only where the indices are provably in range. `@simd` only on innermost loops over
  an index range with independent iterations, and `@fastmath` not at all in estimators: both let
  the compiler reorder floating-point operations, which changes results and must pass the
  correctness gate of the plan ([guardrail 1](architecture-guardrails.md)).
- Under `Distributed`, the code the workers run lives in the package (not closures over large
  data); shared results go through `SharedArray`; set BLAS to one thread per worker
  (`BLAS.set_num_threads(1)`) when the workers run factorizations, or they oversubscribe the
  cores. Results are identical with and without workers ([guardrail 3](architecture-guardrails.md)).
- Measure before claiming: BenchmarkTools (`@btime`, `@benchmark`) after a warm-up run, the same
  machine before and after, the numbers in the PR. A speed-up that changes a result is not a
  speed-up ([guardrail 1](architecture-guardrails.md)).
- Code that only measures lives in `benchmark/`, never in `src/` or the test suite.

## Testing

- Tests live in `test/`, run by `test/runtests.jl`; group them in `@testset`s named after the
  feature, one test file per source file as the code moves into folders.
- Assert results, not only that the code runs: `@test` on coefficients, criteria and the selected
  model, with `isapprox(...; rtol = ...)` at a tolerance that fits the precision (looser for
  `_16` and `_32` than for `_64`).
- Expected values come from a source the test names: an analytic case, a known dataset, or Stata
  (the command and its options in a comment) ([guardrail 2](architecture-guardrails.md)). A known
  difference is `@test_broken` with its issue number, never a deleted assertion.
- Random data uses a seeded generator (`Random.seed!(n)`, or `rand(Xoshiro(n), ...)`), so a
  failure reproduces. Reference datasets are stored as files, because Julia's random streams can
  change between versions.
- An engine change runs the same case with and without workers and asserts the same results
  ([guardrail 3](architecture-guardrails.md)).
- A validation change tests the error with `@test_throws` and the message constant.
- Files a test writes go to a temporary directory (`mktempdir()`), not to `test/`.
- Aqua ([`test/aqua.jl`](../../test/aqua.jl)) runs first; never disable one of its checks to make
  it pass.

## Tooling scripts

- `tooling/*.py` is Python 3.10 or later, stdlib only, so CI and a fresh clone run it with the
  system `python3`; Ruff lints and formats it (`ruff.toml`).

## Security

- No secrets in the repo; gitleaks runs on every commit and on the whole history in CI.
- Workflows pin every action by commit SHA, declare the least `permissions` they need, and never
  persist checkout credentials (zizmor checks them).
