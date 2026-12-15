# 13. Scale and performance

## Criterion

The search fits the machine and is as fast as before. The model loop is type-stable and does not
allocate per model ([performance rules](../../../rules/coding-standards.md#performance)); memory for 2^k − 1 rows is known before it is
asked for; a claim about speed comes with the benchmark, the machine and the numbers before and
after.

## When it applies

- `pr` mode: a change in the model loop, the storage of results, or any claim about speed.
- `master` mode: one transversal auditor over the whole package.

## What it reads

- The loop in `src/core.jl` and everything it calls.
- The [benchmark protocol](../../../../REFACTORING_PLAN.md#7-benchmark-protocol) of the plan.
- Realistic sizes: 15 to 25 covariates, 100 to 10,000 observations.

## Calibration

- **A projected baseline.** A "980 times faster" compared a measured time with a projected one, and the
  new kernel ran another algorithm (section 8 of the plan).
- **A string per model.** `get_selected_cols` finds the covariates of each model by printing its index in
  binary (section 3 of the plan; Stage 2 replaces it).

## What not to report

- Micro-optimizations outside the loop.
- Slower code that computes the right number, when the PR measures it.

## Finding format

As in [the skill](../SKILL.md#finding-format).
