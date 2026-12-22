# 0002. One module, organized in folders by concern

**Status:** Accepted · **Date:** 2026-12-15

## Context

The code lives in six files, and `src/utils.jl` holds parsing, validation, data preparation, kernels,
tests and output. A change in one concern touches a file that holds all of them.

ModelSelection.jl, an earlier attempt to grow the package, split it into submodules. They cost more in
plumbing than they gave.

## Decision

- The package stays one module. Folders organize it: `data/`, `estimators/`, `diagnostics/`, `output/`,
  `selection/`, `search/` and `interface/`, as
  [section 5 of the plan](../../REFACTORING_PLAN.md#5-target-structure) lays out.
- Dependencies go one way, in the order the files are included; `interface/` is last and nothing calls
  it.
- New code goes to its target folder. Existing code moves in PRs of its own.

## Options considered

- **Submodules:** real namespaces, but every shared name is imported and exported by hand, and the
  workers of `Distributed` have to load each one.
- **Separate packages:** each with its version and its registration, for code nobody uses apart.
- **The six files as they are:** no work today, and every later change stays as hard to review.

## Consequences

- `@everywhere using GlobalSearchRegression` is still all the workers need.
- Julia does not enforce the one-way order between folders: review does.
- Until the move ends, the same concern can live in two places; the
  [project structure](../../.agents/context/project-structure.md) says where each piece goes.
