---
description: Where code and docs go in GlobalSearchRegression.jl, and how they are named
---

# Project structure & conventions

A standard, flat Julia package: one module and five source files, with no submodules. Add a
top-level folder only when an issue says so. The proposed target layout is in section 5 of
[`REFACTORING_PLAN.md`](../../REFACTORING_PLAN.md); until a change implements it, this file
describes what is on `master`, and the PR that moves code updates both. The tooling, hooks
and workflows are described in the [Tooling](../../AGENTS.md#tooling) section of `AGENTS.md`.

```text
AGENTS.md, CLAUDE.md        Agent instructions (CLAUDE.md imports AGENTS.md)
README.md                   What the package does, installation, every option, citation
Project.toml                Name, UUID, version, dependencies and their [compat] bounds
CITATION.cff                How to cite the package; its version follows Project.toml at each release
src/
  GlobalSearchRegression.jl The module: dependencies, defaults (*_DEFAULT), AVAILABLE_* lists, exports
  interface.jl              gsreg(equation, data; ...): parses the equation, validates, prepares the data
  core.jl                   gsreg(depvar, expvars, data; ...): the engine (models, workers, criteria,
                            model averaging) and to_string
  utils.jl                  Estimator kernels, residual and panel tests, data preparation, validation,
                            export_csv
  gsreg_result.jl           GSRegResult, the struct gsreg returns
  strings.jl                Every user-facing error message
test/
  runtests.jl               The test suite, run by Pkg.test(); includes aqua.jl first
  aqua.jl                   Package hygiene (Aqua.jl)
  20x100.jl                 A manual timing script (100 rows, 20 covariates); not part of the suite
docs/
  make.jl, src/             The Documenter site (index.md, api.md renders the docstrings)
Reproducibility/            FROZEN: the code and data behind the published comparison tables
paper/                      FROZEN: the JuliaCon 2019 proceedings paper
tooling/                    The repo's own scripts (Python, stdlib only): sync_agents.py,
                            check_commit_msg.py
.agents/                    Agent skills, rules and context (the one authored copy)
.claude/                    Claude Code settings and the generated skill pointers
.github/                    Workflows, PR and issue templates, CODEOWNERS, Dependabot
Makefile                    Every command of the repo; `make` lists them
TODO                        The maintainers' old wish list; new work goes to GitHub Issues
REFACTORING_PLAN.md         The proposed refactoring, performance and Stata-validation plan
```

## Naming

- Source files in lowercase with underscores (`gsreg_result.jl`); one concern per file. A new
  estimator, test family or output format may get its own file, included from the module file in
  dependency order.
- Benchmarks, when they land, go in `benchmark/` as runnable scripts, never in `src/` or `test/`
  ([guardrail 8](../rules/architecture-guardrails.md)).

## Branches, commits and versions

- The default branch is `master`. Branches are `<type>/<issue-number>-<slug>`, with the types of
  the `create-branch` skill.
- Commits are Conventional Commits (`create-commit` skill). The squash merge takes the PR title.
- The version lives in `Project.toml`; `make-release` bumps it, registers it and keeps
  `CITATION.cff` in step.

## Language

Everything in the repo is written in English: code, comments, docs, issues, PRs and agent
assets.
