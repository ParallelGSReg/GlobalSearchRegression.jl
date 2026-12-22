# 7. Docs, structure and CI

## Criterion

- The code, the docstrings, the README, [`docs/src/`](../../../../docs/src/), the changelog, the
  [ADRs](../../../../docs/adr/README.md), the [plan](../../../../REFACTORING_PLAN.md), `AGENTS.md` and
  `.agents/` say the same. Every option, default, column and command the docs name exists and works as
  described, and the README examples run as written.
- New code is in its target folder, there is one module, and the same concern is not written twice
  (guardrails [10 and 11](../../../rules/architecture-guardrails.md)).
- The next push, clone and release do what the docs say. A gate that is red on every PR, or green while
  it measures nothing, is a finding.

## What it reads

- The docs above, and the code each sentence describes.
- The [project structure](../../../context/project-structure.md), the workflows, the hooks, the `Makefile`
  and the [`make-release`](../../make-release/SKILL.md) skill, as someone about to follow them.

## Found here before

- **A first example that failed.** The README passed `readdlm`'s tuple to `gsreg`, which rejected it.
- **A default that was not.** The docs said adjusted R² chooses the best model; the code used AIC.
- **Copies that must change together.** `GSPR_store_results!` exists four times: a fix in one is a fix in
  four.
- **A committed Manifest that broke the install**, written by a newer Julia.
- **No tests for years.** They ran on Travis, which had closed, and nothing said so.

## What not to report

- What the checks already cover and pass: links, formatting, pinned actions, permissions, secrets, and
  versions written in two files.
- Files that Stage 1 of the plan has not moved yet, or a layout you would prefer.
- History: a changelog entry describes the version it belongs to.
