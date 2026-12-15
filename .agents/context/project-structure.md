---
description: The architecture of GlobalSearchRegression.jl (target layout, where each piece of code goes) and its naming conventions
---

# Project structure & conventions

The package is moving from six flat files to the layout below, as decided in section 5 of
[`REFACTORING_PLAN.md`](../../REFACTORING_PLAN.md) ([guardrail 10](../rules/architecture-guardrails.md)).
**This layout is binding for new code** from now on; the existing code moves into it in the
Stage 1 refactor PRs. The tooling, hooks and workflows are described in the
[Tooling](../../AGENTS.md#tooling) section of `AGENTS.md`.

## Repository

```text
AGENTS.md, CLAUDE.md        Agent instructions (CLAUDE.md imports AGENTS.md)
README.md                   What the package does, installation, every option, citation
REFACTORING_PLAN.md         The stages, the target layout, the correctness gate, open decisions
Project.toml                Name, UUID, version, dependencies and their [compat] bounds
CITATION.cff                How to cite the package; its version follows Project.toml at each release
src/                        The package (layout below)
test/                       The test suite (layout below)
benchmark/                  Benchmarks, with their own Project.toml (created in Stage 0)
docs/
  make.jl, src/             The Documenter site (index.md mirrors README.md, api.md renders the docstrings)
Reproducibility/            The code and data behind the published comparison tables (frozen, guardrail 8)
paper/                      The JuliaCon 2019 proceedings paper (frozen, guardrail 8)
tooling/                    The repo's own scripts (Python, stdlib only): sync_agents.py,
                            check_docs.py, check_commit_msg.py
.agents/                    Agent skills, rules and context (the one authored copy)
.claude/                    Claude Code settings and the generated skill pointers
.github/                    Workflows, PR and issue templates, CODEOWNERS, Dependabot
CHANGELOG.md                What changed for users in each version, and which versions a defect affects
Makefile                    Every command of the repo; `make` lists them
TODO                        The maintainers' old wish list; new work goes to GitHub Issues
```

## `src/`: the target layout

One module, no submodules: the folders organize the files, and
`src/GlobalSearchRegression.jl` includes them in dependency order (the order below).

```text
src/
├── GlobalSearchRegression.jl   Module root: using, the include order, exports. No logic
├── constants.jl                Defaults (*_DEFAULT), AVAILABLE_* lists, the criteria table
├── strings.jl                  Every user-facing error message (guardrail 6)
├── types.jl                    SearchConfig, PanelContext, GSRegResult
├── data/
│   ├── samples.jl              In-sample and out-of-sample masks
│   ├── panel.jl                Group ranges, within and first-difference transforms, group sums
│   └── prepare.jl              Column filter, missing rows, sorting, conversion to the method's type
├── estimators/
│   ├── factorizations.jl       The qr, cho and svd kernels per precision (method's promise)
│   ├── vce.jl                  Homoskedastic, robust and cluster covariance
│   ├── ols.jl                  Estimating one model: coefficients, residuals, SSE, R², rmseout
│   └── fgls.jl                 Random effects (Stage 4 of the plan)
├── diagnostics/
│   ├── residual_tests.jl       Jarque-Bera, White, Breusch-Godfrey, xttest3, xtserial
│   └── specification_tests.jl  ANOVA F, xttest2; later xttest1, Mundlak, Pesaran CD
├── output/
│   ├── layout.jl               The results columns and the header: the CSV contract (guardrail 5)
│   ├── summary.jl              to_string and Base.show
│   └── export.jl               export_csv and the _OBM.csv file
├── selection/
│   ├── criteria.jl             aic, aicc, bic, cp, r2adj, rmse, rmseout, sse; the composite order
│   └── averaging.jl            Model weights and averages
├── search/
│   ├── combinations.jl         Model index ↔ covariate set, with bit operations
│   ├── kernel.jl               Evaluates one model and writes its row
│   └── parallel.jl             Work partition across workers (SharedArrays), best model
└── interface/
    ├── equation.jl             Equation parsing (Stata, R, vector forms), wildcards, datanames
    ├── validation.jl           validate_parameters, and resolving defaults (criteria, datatype)
    └── gsreg.jl                The public gsreg methods: build SearchConfig, run, export
```

Dependencies go one way, up this list: a file may call what is included before it, never what comes
after. Inside a folder the order holds too: `data/prepare.jl` comes after `samples.jl` and
`panel.jl` because `preprocess_data` calls their masks and transforms, and `estimators/ols.jl`
comes after `vce.jl` because estimating a model computes its covariance. `output/layout.jl` comes
early because `selection/` and `search/` write rows through its header; `interface/` comes last
because it calls everything (it validates, prepares the data, runs the search and exports); nothing
calls `interface/`. Julia itself only needs types and constants defined before use; the one-way
rule is a design rule, and a piece of code that seems to need the other direction belongs in a
different folder.

## Where today's code goes

Until Stage 1 moves it, the code lives in the six files of `master`; `strings.jl` keeps its name
and place. This table says where each piece belongs, so a change knows its future home and a move
knows its target.

| Today | Moves to |
|-------|----------|
| `GlobalSearchRegression.jl`: the `*_DEFAULT`, `AVAILABLE_*` and `AVAILABLE_CRITERIA` definitions | `constants.jl` (as `const`) |
| `gsreg_result.jl`: `GSRegResult` | `types.jl`, with typed fields |
| `utils.jl`: `preprocess_data`, `data_column`, `select_complete_data`, `check_observations`, `check_variation`, `gsregsortrows`, `get_data_column_pos` | `data/prepare.jl` |
| `utils.jl`: `in_sample_mask_func`, `all_ids_have_at_least_outsample` | `data/samples.jl` |
| `utils.jl`: `within_transformation`, `firstdiff_transformation`, `number_panels`, `number_periods`, `period_length` | `data/panel.jl` |
| `utils.jl`: `ols`, `ols_small`, `bread` | `estimators/factorizations.jl` |
| `utils.jl`: `GSPR_main_estimation_block` | `estimators/ols.jl` |
| `utils.jl`: `compute_beta_std*`, `robust_covariance`, `clustered_covariance` | `estimators/vce.jl` |
| `utils.jl`: `GSPR_residual_tests` | `diagnostics/residual_tests.jl` |
| `utils.jl`: `GSPR_panel_tests` | `diagnostics/specification_tests.jl` |
| `utils.jl`: `get_result_header` | `output/layout.jl` |
| `core.jl`: `to_string`, `Base.show` | `output/summary.jl` |
| `utils.jl`: `export_csv` | `output/export.jl` |
| `utils.jl` (`GSPR_store_results!`) and `core.jl` (`proc!`): the criteria, `cp` and the composite `order` | `selection/criteria.jl` |
| `core.jl` (`proc!`): the model weights and averages | `selection/averaging.jl` |
| `utils.jl`: `get_selected_cols` | `search/combinations.jl`, with bit operations |
| `core.jl`: `gsreg_single_proc_result!`; `utils.jl`: `GSPR_data_preparation`, `GSPR_store_results!` (one copy) | `search/kernel.jl` |
| `core.jl`: `gsreg_proc_result!`, the partition and best-model search of `proc!` | `search/parallel.jl` |
| `utils.jl`: `equation_str_to_strarr`, `equation_strarr_to_symarr`, `get_datanames` | `interface/equation.jl` |
| `utils.jl`: `validate_parameters`, `in_vector`, `select_criteria`, `select_datatype` | `interface/validation.jl` |
| `interface.jl`: `gsreg(equation, data; ...)`; `core.jl`: `gsreg(depvar, expvars, data; ...)` | `interface/gsreg.jl` |

## How code gets there

- **New code goes straight to its target file.** A PR that needs a target folder creates it, adds
  the `include` to the module root in dependency order, and puts only its own code there.
- **Moving existing code is a refactor PR of its own**: one folder per PR, no behavior change, the
  golden tests of Stage 0 passing unchanged ([guardrail 11](../rules/architecture-guardrails.md)).
  It updates the table above (the moved rows disappear) in the same PR.
- **Never move code inside a PR about something else**; a bug fix in `utils.jl` stays a fix in
  `utils.jl` until its move.
- Before Stage 0's golden tests exist, no code moves: the current suite cannot tell whether a move
  changed a result.

## `test/` and `benchmark/`

```text
test/
├── runtests.jl, aqua.jl        Entry point; Aqua runs first
├── <folder>/<file>.jl          One test file per source file, in the same folders as src/
└── reference/
    ├── data/                   Generated datasets (fixed seeds) and the script that makes them
    ├── golden/                 Results of master per configuration (Stage 0)
    └── stata/                  Stata values as TOML, with the .do files that produced them

benchmark/
├── Project.toml                BenchmarkTools and friends; never package dependencies
├── suite.jl                    The fixed benchmark matrix of the plan's section 7
├── experiments/                One script per experiment that needs its own driver
└── RESULTS.md                  Every run: experiment, machine, numbers, decision
```

`test/20x100.jl` is an old manual timing script, not part of the suite; it moves to
`benchmark/experiments/` in Stage 0.

## `docs/` and `tooling/`

```text
docs/
├── src/                        The documentation site (Documenter): what the package does
└── adr/                        The decisions, one file each, with their index; not part of the site

tooling/
├── *.py                        The repo's checks, run by the hooks and by make
└── tests/                      Their tests, and those of the auditors' workflow
```

## Naming

- `Reproducibility/` keeps its capital letter on purpose: the published JuliaCon 2019 paper
  links to `tree/master/Reproducibility`, GitHub does not redirect a renamed path, and a
  case-only rename breaks existing clones on macOS and Windows. Every new folder is lowercase.
- Source files in lowercase with underscores (`residual_tests.jl`), named after their concern;
  one concern per file.
- Function and type names follow the [coding standards](../rules/coding-standards.md#naming) and
  the [glossary](domain-glossary.md). The `GSPR_` prefix of today's engine helpers disappears as
  they move: the folder says what they are.
- Benchmarks go in `benchmark/` as runnable scripts, never in `src/` or `test/`
  ([guardrail 8](../rules/architecture-guardrails.md)).

## Branches, commits and versions

- The default branch is `master`. Branches are `<type>/<issue-number>-<slug>`, with the types of
  the `create-branch` skill.
- Commits are Conventional Commits (`create-commit` skill). The squash merge takes the PR title
  as its subject and the commit messages as its body, so every commit message reaches `master`.
- The version lives in `Project.toml`; `make-release` bumps it, registers it and keeps
  `CITATION.cff` in step.

## Language

Everything in the repo is written in English: code, comments, docs, issues, PRs and agent
assets.
