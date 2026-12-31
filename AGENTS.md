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
| Why it is built this way, and what is still open | The ADRs in [`docs/adr/`](docs/adr/README.md) |
| Where the code is heading (stages, target layout, correctness gate) | [`REFACTORING_PLAN.md`](REFACTORING_PLAN.md) |
| The method and its validation | The Stata Journal article on `gsreg` (Gluzmann and Panigo, 2015) and the JuliaCon 2019 paper in [`paper/`](paper/) |
| How the agent workspace is organized | [`.agents/README.md`](.agents/README.md) |

## Where docs live

Each kind of knowledge has one home, and the others link to it:

- **The issue says what to build** and how to check it.
- **The ADR says why**: one decision, with the options that were weighed
  ([`docs/adr/`](docs/adr/README.md)). A decision that changes is a new ADR.
- **The guardrails and the coding standards say what to respect**, as a checklist that cites its source.
- **The plan says what comes next** and in what order.
- **`README.md` and `docs/src/` say what the package does today**, in the present tense. They describe
  how it works, never a bug: a bug is an issue, and a limit the user will hit is an error message.
- **`CHANGELOG.md` says what changed for a user**, and whether a published result should be computed
  again.

## Workflow

0. **Once per clone:** `make setup` installs the git hooks and instantiates the package
   ([Tooling](#tooling)).
1. **Start from an issue.** Find it in GitHub Issues; if the work has none and is more than a
   one-line fix, file it with the `write-issue` skill first.
2. **Branch, commit, PR** with the `create-branch`, `create-commit` and `make-pr` skills; handle
   review feedback and red checks with `review-pr`. Branches are `<type>/<issue-number>-<slug>`
   (`fix/7-intercept-only-model`), commits are Conventional Commits with `Refs #N` in the body,
   and the PR closes its issue with `Closes #N`.
3. **Decisions first.** A change that decides something new about the method, the API or the layout
   writes its ADR in the same PR, from [`docs/adr/template.md`](docs/adr/template.md).
4. **Prove every number.** A change that can move a result goes through the `results-review` skill
   before it is committed.
5. **Change the docs with the code.** A change to an option, a default, an output column or a
   test statistic updates `README.md` and `docs/src/` in the same PR.
6. **Before closing an issue or merging a PR with several parts**, run `delivery-check`: what was
   delivered is what was asked. The `auditors` run when the user asks for them.
7. **Release** with the `make-release` skill, only when the user asks.
8. **Close the loop.** Run `retro` after a substantive session.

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

**Acceptance criteria are testable.** Each names an input, an action and an observable outcome, so a
`@test` can pass or fail it. Not a criterion: "supports unbalanced panels". A criterion: "with one firm
missing 1935, the standard errors of `ols_fe` equal those of `xtreg, fe`". A criterion on a numeric
result names its reference, and one on bad data states the error.

- Every acceptance criterion of the issue is met, and the PR says how each was verified.
- `make check` and `make test` pass locally, and the Checks and Tests workflows pass in CI on the
  LTS and the latest Julia.
- New behavior has a test that asserts its result (`@test`), not only that it runs; a numeric
  result is compared with expected values within the tolerance of its precision, and a value
  taken from Stata names the Stata command that produced it.
- A change in a numeric result, a default or the output layout is stated in the PR and in
  `CHANGELOG.md`, with the values before and after, and follows the semver rule of
  [guardrail 5](.agents/rules/architecture-guardrails.md).
- A performance claim comes with the benchmark that measured it, before and after, on the same
  machine.
- No [guardrail](.agents/rules/architecture-guardrails.md) is broken.
- `README.md` and `docs/src/` describe the change; an exported name has a docstring; a decision made
  here is in its ADR.
- No secrets or personal data in the diff, and no tool attribution in commits, the PR or docs.

## Tooling

Every command goes through the root [`Makefile`](Makefile); `make` alone lists the targets. You
need `git`, Julia through [juliaup](https://github.com/JuliaLang/juliaup) with the `release` and
`lts` channels (`juliaup add release`, `juliaup add lts`), [uv](https://docs.astral.sh/uv/), which
runs pre-commit at the pinned version, and `python3` for the scripts in `tooling/` (stdlib only).
Node.js is needed only for `make test-tooling`, and Docker only for `make megalinter`.

| Target | What it does |
|--------|--------------|
| `make setup` | Once per clone: the `pre-commit` and `commit-msg` hooks, and `Pkg.instantiate()` |
| `make check` | Every hook of `.pre-commit-config.yaml` over the whole repo: exactly what `checks.yaml` runs |
| `make test` | The test suite, Aqua included, as `tests.yaml` runs it; `JULIA="julia +lts"` runs it on the LTS |
| `make test-tooling` | The tests of `tooling/` and of the auditors' workflow |
| `make lint-docs`, `make check-docs` | markdownlint; broken relative links and anchors in the Markdown docs, and the ADR index |
| `make check-pins` | Fails when a version written in two files (gitleaks, pre-commit, MegaLinter, the package) is not the same in both |
| `make megalinter` | The wider linters of `code-quality.yaml`, run locally |
| `make lint-workflows` | actionlint and zizmor |
| `make sync-agents`, `make check-agents` | Write, or check, the skill pointers in `.claude/skills/` |

**Hooks.** [`.pre-commit-config.yaml`](.pre-commit-config.yaml) is the single list of checks: the
commit hook, `make check` and CI all run it. It runs file hygiene, gitleaks on the staged change,
actionlint and zizmor on the workflows, markdownlint, `check-docs` (relative links, anchors and the ADR
index), yamllint, Ruff on `tooling/`, `check-agents`, `check-pins` and the tests of the tooling. The
`commit-msg` stage rejects tool attribution. `Reproducibility/` and `paper/` are excluded
([guardrail 8](.agents/rules/architecture-guardrails.md)).

**CI.** `tests.yaml` runs the test suite on the LTS and the latest Julia on Linux, and the latest
on macOS (Apple Silicon) and Windows, also every Monday, since a release of a dependency can break
the package with no commit here; one job sends the coverage to Codecov, which never blocks. `code-quality.yaml` runs
MegaLinter on pull requests and blocks only on the linters [`.mega-linter.yml`](.mega-linter.yml) lists.
`checks.yaml` runs `make check` and a gitleaks scan of the whole history.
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
| `create-branch` | Branch from an up-to-date `main` with the naming convention |
| `create-commit` | Commit a scoped change with a Conventional Commit message |
| `make-pr` | Fill the PR template, show the body, push and open the PR against `main` |
| `review-pr` | Triage review comments and failing checks, fix, and report back with evidence |
| `auditors` | Audit a PR, a branch or `main`, and follow up on it: each later round checks what was pending and what changed |
| `make-release` | Bump the version, register it with the General registry and check the tag and release |
| `results-review` | Check a change in a number against its Stata reference, with a checklist that does not accept coverage as proof |
| `delivery-check` | Trace an issue, PR or release back to what was asked, before closing or shipping it |
| `grilling` | Question a plan, a design, an ADR or an RFC in rounds, until the user confirms a shared understanding |
| `retro` | Capture lessons and improve this workspace |

## Boundaries

- Never push to `main` directly, force-push, or rewrite shared history unless the user asks
  for that specific action. `main` has no branch protection, so this rule is the guard.
- Never register a release (`@JuliaRegistrator register`) without the user asking for it: a
  registered version cannot be withdrawn.
- Never edit `Reproducibility/` or `paper/` ([guardrail 8](.agents/rules/architecture-guardrails.md)).
- Never commit secrets. Never paste secrets, tokens, or personal data into issues or PRs.
- Never add a runtime dependency without approval.
- Never bypass the hooks (`--no-verify`) or weaken a check to make it pass.
- Never attribute work to an AI tool in commits, PRs, issues, or docs (see `create-commit`).
- Edit agent assets only under `.agents/`, then run `make sync-agents`; never edit the generated
  pointers in `.claude/skills/`.
