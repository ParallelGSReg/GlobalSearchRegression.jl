# 11. Parallel equals serial

## Criterion

The results never depend on the number of workers, their ids or the order they finish in
([guardrail 3](../../../rules/architecture-guardrails.md)). Every row of the shared matrix is written once, by one worker. A worker that
fails stops the search with its error. Running twice in the same session gives the same answer.

## When it applies

- `pr` mode: a change in `src/core.jl`, `src/search/`, or anything that uses `Distributed` or
  `SharedArrays`.
- `master` mode: one transversal auditor over the whole package.

## What it reads

- The partition of the models, the writes to `SharedArray`, and what each worker needs loaded.
- [`test/search/parallel.jl`](../../../../test/search/parallel.jl).
- Sessions that added and removed workers (`addprocs`, `rmprocs`).

## Calibration

- **Workers found by counting.** The search assumed worker ids 2, 3, 4…, so it failed after `rmprocs`.
- **Look for** fewer models than workers, and a worker left with an empty range.
- **Look for** a test of the engine that only runs without workers.

## What not to report

- Last-digit differences caused by the BLAS, when the docs say so.
- Threads: the engine does not use them.

## Finding format

As in [the skill](../SKILL.md#finding-format).
