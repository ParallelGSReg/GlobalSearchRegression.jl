# GlobalSearchRegression.jl: agent operating guidelines

Canonical, vendor-neutral instructions for AI agents and humans working in this repo
([agents.md](https://agents.md/) standard). `CLAUDE.md` imports this file, and
`.github/copilot-instructions.md` points here. This file is the one place for the workflow, the
Definition of Done, the tooling (`make` targets, hooks, CI) and the limits.

## What this repo is

**GlobalSearchRegression.jl**, a registered Julia package (General registry) for automatic model
selection by all-subset regression: given a dependent variable and *k* candidate covariates, it
estimates all 2^k − 1 models, in parallel across workers, ranks them by in-sample or out-of-sample
criteria, and reports the best model, model averages, residual and panel diagnostics. It is the
high-performance version of the Stata `gsreg` command, which remains its reference for every
estimator and test ([guardrail 2](.agents/rules/architecture-guardrails.md)).

The public entry point is `gsreg` ([`src/interface.jl`](src/interface.jl)), which parses the
equation and the options and calls the engine in [`src/core.jl`](src/core.jl); the estimators,
tests and data preparation live in [`src/utils.jl`](src/utils.jl). That flat layout is moving to
the folders of the [project structure](.agents/context/project-structure.md) (`data/`,
`estimators/`, `diagnostics/`, `output/`, `selection/`, `search/`, `interface/`), as section 5 of
[`REFACTORING_PLAN.md`](REFACTORING_PLAN.md) decides; the project structure says where each
piece of today's code goes.

Everything in the repo is written in English.

## Read before working

| Concern | Source |
|---------|--------|
| What to build | The GitHub issue, or the user's request when there is none |
| What the package does and its options | [`README.md`](README.md) and the docs in [`docs/src/`](docs/src/) |
| Hard constraints (results, Stata parity, public API, archives) | [`.agents/rules/architecture-guardrails.md`](.agents/rules/architecture-guardrails.md) |
| Code style, tests, numerics, performance | [`.agents/rules/coding-standards.md`](.agents/rules/coding-standards.md) |
| Vocabulary (GUM, criteria, OBM, ols_fe…) | [`.agents/context/domain-glossary.md`](.agents/context/domain-glossary.md) |
| Where things go and how they are named | [`.agents/context/project-structure.md`](.agents/context/project-structure.md) |
| Where the code is heading (stages, target layout, correctness gate) | [`REFACTORING_PLAN.md`](REFACTORING_PLAN.md) |
| The method and its validation | The Stata Journal article on `gsreg` (Gluzmann and Panigo, 2015) and the JuliaCon 2019 paper in [`paper/`](paper/) |
| How the agent workspace is organized | [`.agents/README.md`](.agents/README.md) |

## Workflow

0. **Once per clone:** `make setup` installs the git hooks and instantiates the package
   ([Tooling](#tooling)).
1. **Start from an issue.** Find it in GitHub Issues; if the work has none and is more than a
   one-line fix, file it with the `write-issue` skill first.
2. **Branch, commit, PR** with the `create-branch`, `create-commit` and `make-pr` skills; handle
   review feedback and red checks with `review-pr`. Branches are `<type>/<issue-number>-<slug>`
   (`fix/7-intercept-only-model`), commits are Conventional Commits with `Refs #N` in the body,
   and the PR closes its issue with `Closes #N`.
3. **Change the docs with the code.** A change to an option, a default, an output column or a
   test statistic updates `README.md` and `docs/src/` in the same PR.
4. **Release** with the `make-release` skill, only when the user asks.
5. **Close the loop.** Run `retro` after a substantive session.

## Before you implement

1. Read the issue and the code it touches. Name the piece and its folder in the
   [target layout](.agents/context/project-structure.md): equation parsing or validation
   (`interface/`), data preparation (`data/`), an estimator kernel (`estimators/`), a test
   statistic (`diagnostics/`), the criteria or model averaging (`selection/`), the parallel engine
   (`search/`) or the output (`output/`). New code goes to that folder
   ([guardrail 10](.agents/rules/architecture-guardrails.md)); existing code moves only in a
   refactor PR of its own ([guardrail 11](.agents/rules/architecture-guardrails.md)).
2. Check it against the [guardrails](.agents/rules/architecture-guardrails.md): does it change a
   result, a default, the public API or the CSV layout?
3. Check dependency impact. A new runtime dependency needs approval first
   ([guardrail 7](.agents/rules/architecture-guardrails.md)).
4. Plan the tests: expected values for any numeric change, the parallel run next to the serial
   one, and the error path ([coding standards](.agents/rules/coding-standards.md#testing)).

## Definition of Done

The standing bar for every change, on top of what the issue asks. Review checks it every time.

- `make check` and `make test` pass locally, and the Checks and Tests workflows pass in CI on the
  LTS and the latest Julia.
- New behavior has a test that asserts its result (`@test`), not only that it runs; a numeric
  result is compared with expected values within the tolerance of its precision, and a value
  taken from Stata names the Stata command that produced it.
- A change in a numeric result, a default or the output layout is stated in the PR, with the
  values before and after, and follows the semver rule of
  [guardrail 5](.agents/rules/architecture-guardrails.md).
- A performance claim comes with the benchmark that measured it, before and after, on the same
  machine.
- No [guardrail](.agents/rules/architecture-guardrails.md) is broken.
- `README.md` and `docs/src/` describe the change; an exported name has a docstring.
- No secrets or personal data in the diff, and no tool attribution in commits, the PR or docs.

## Tooling

Every command goes through the root [`Makefile`](Makefile); `make` alone lists the targets. You
need `git`, Julia through [juliaup](https://github.com/JuliaLang/juliaup) with the `release` and
`lts` channels (`juliaup add release`, `juliaup add lts`), [uv](https://docs.astral.sh/uv/), which
runs pre-commit at the pinned version, and `python3` for the scripts in `tooling/` (stdlib only).

| Target | What it does |
|--------|--------------|
| `make setup` | Once per clone: the `pre-commit` and `commit-msg` hooks, and `Pkg.instantiate()` |
| `make check` | Every hook of `.pre-commit-config.yaml` over the whole repo: exactly what `checks.yaml` runs |
| `make test` | The test suite, Aqua included, as `tests.yaml` runs it; `JULIA="julia +lts"` runs it on the LTS |
| `make lint-docs`, `make check-docs` | markdownlint; broken relative links and anchors in the Markdown docs |
| `make lint-workflows` | actionlint and zizmor |
| `make sync-agents`, `make check-agents` | Write, or check, the skill pointers in `.claude/skills/` |

**Hooks.** [`.pre-commit-config.yaml`](.pre-commit-config.yaml) is the single list of checks: the
commit hook, `make check` and CI all run it. It runs file hygiene, gitleaks on the staged change,
actionlint and zizmor on the workflows, markdownlint, `check-docs` (relative links and anchors),
yamllint, Ruff on `tooling/`, and `check-agents`. The `commit-msg` stage rejects tool attribution.
`Reproducibility/` and `paper/` are excluded
([guardrail 8](.agents/rules/architecture-guardrails.md)).

**CI.** `tests.yaml` runs the test suite on the LTS and the latest Julia on Linux, and the latest
on macOS (Apple Silicon). `checks.yaml` runs `make check` and a gitleaks scan of the whole history.
`pr-text.yaml` runs the attribution check on every commit message of the PR, its title and its
body. `tagbot.yaml` tags a release after the registry merges it, and `compat-helper.yaml` proposes
compat bumps for the Julia dependencies; Dependabot proposes updates to the actions and the hooks.

**Versions.** Pinned, adopted after a 14-day cooldown: actions by commit SHA in the workflows,
hook revs in `.pre-commit-config.yaml`, pre-commit itself in the `Makefile`. Julia dependencies
have a `[compat]` entry each in `Project.toml`; the package commits no `Manifest.toml`.

## Escalation

Stop and report, without working around it, on anything that changes published results, breaks
the public API, registers a release, rewrites shared history or exposes a secret. The same applies
when a check can only be made to pass by weakening it.

## Defects found along the way

A defect found while working on something else is not fixed silently if the fix changes
behavior: file it with `write-issue` and leave the call to the user. Fixing it inside the current
change is fine only when the issue in hand already requires it.

## Skills

The skills live in [`.agents/skills/`](.agents/skills/); [`.agents/README.md`](.agents/README.md)
says how to add one.

| Skill | Use it to |
|-------|-----------|
| `write-issue` | File or update a GitHub issue (task or bug) from the repo's templates |
| `create-branch` | Branch from an up-to-date `master` with the naming convention |
| `create-commit` | Commit a scoped change with a Conventional Commit message |
| `make-pr` | Fill the PR template, show the body, push and open the PR against `master` |
| `review-pr` | Triage review comments and failing checks, fix, and report back with evidence |
| `auditors` | Review PRs, branches or areas of `master` through review profiles, each finding challenged by a refuter |
| `make-release` | Bump the version, register it with the General registry and check the tag and release |
| `retro` | Capture lessons and improve this workspace |

## Boundaries

- Never push to `master` directly, force-push, or rewrite shared history unless the user asks
  for that specific action. `master` has no branch protection, so this rule is the guard.
- Never register a release (`@JuliaRegistrator register`) without the user asking for it: a
  registered version cannot be withdrawn.
- Never edit `Reproducibility/` or `paper/` ([guardrail 8](.agents/rules/architecture-guardrails.md)).
- Never commit secrets. Never paste secrets, tokens, or personal data into issues or PRs.
- Never add a runtime dependency without approval.
- Never bypass the hooks (`--no-verify`) or weaken a check to make it pass.
- Never attribute work to an AI tool in commits, PRs, issues, or docs (see `create-commit`).
- Edit agent assets only under `.agents/`, then run `make sync-agents`; never edit the generated
  pointers in `.claude/skills/`.
