---
description: Coding standards for AI agents and humans working in GlobalSearchRegression.jl
---

# Rules: coding standards

Binding checklist. Where a rule protects a guardrail, it names it; the guardrail keeps the reason.

## Julia

- The package supports the Julia versions `tests.yaml` runs: the LTS and the latest release. A
  change that needs a newer Julia raises `julia` in `[compat]` in the same PR and says so.
- Dependencies and their bounds live only in `Project.toml`. Test-only packages go in `[extras]`
  and `[targets]`, never in `[deps]`. Never commit a `Manifest.toml`
  ([guardrail 7](architecture-guardrails.md)).
- Four spaces per indent level in new code. The older files mix tabs and spaces: do not reindent
  lines you are not changing, so a diff shows only what changed.
- Julia naming: functions and variables in lowercase (`select_criteria`), types in CamelCase
  (`GSRegResult`), constants in UPPER_CASE, a trailing `!` on a function that mutates its
  argument.
- Every exported name has a docstring; `docs/src/api.md` renders them.
- No type piracy and no method ambiguities (Aqua fails the tests on either).
- A user-facing error message is a constant in `src/strings.jl`
  ([guardrail 6](architecture-guardrails.md)).

## Numerics

- Estimate each model in the type `method` selected; never mix `Float64` literals into a
  `Float32` or `Float16` kernel (write `one(T)`, `T(0.5)`) ([guardrail 4](architecture-guardrails.md)).
  Code that deliberately computes a statistic in `Float64` says so in a comment.
- A statistic that follows a Stata command says which one in a comment, with the formula's degrees
  of freedom when they differ from the textbook ([guardrail 2](architecture-guardrails.md)).
- Prefer a factorization to an explicit inverse; check rank and conditioning where a regressor set
  can be collinear, and fail with `NON_LINEARLY_INDEPENDENT_EXPVARS` rather than return garbage.

## Performance

- The model loop runs millions of times: keep it type-stable (`@code_warntype` clean) and
  allocation-free in steady state; preallocate buffers outside it and use views, not copies.
- Measure before claiming: BenchmarkTools (`@btime`, `@benchmark`) after a warm-up run, the same
  machine before and after, the numbers in the PR. A speed-up that changes a result is not a
  speed-up ([guardrail 1](architecture-guardrails.md)).
- Code that only measures lives in `benchmark/`, never in `src/` or the test suite.

## Testing

- Tests live in `test/`, run by `test/runtests.jl`; group them in `@testset`s named after the
  feature.
- Assert results, not only that the code runs: `@test` on coefficients, criteria and the selected
  model, with `isapprox(...; rtol = ...)` at a tolerance that fits the precision (looser for
  `_16` and `_32` than for `_64`).
- Expected values come from a source the test names: an analytic case, a known dataset, or Stata
  (the command and its options in a comment) ([guardrail 2](architecture-guardrails.md)).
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
