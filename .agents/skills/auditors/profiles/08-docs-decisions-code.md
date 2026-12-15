# 08. Docs, decisions and code agree

## Criterion

The code, the docstrings, the README, [`docs/src/`](../../../../docs/src/), `CHANGELOG.md`, the ADRs,
the [plan](../../../../REFACTORING_PLAN.md), `AGENTS.md` and `.agents/` say the same. Every option,
default, column and target the docs name exists and behaves as described, and a decision of an ADR is
written the same way everywhere it applies.

## When it applies

- `pr` mode: always.
- `master` mode: the docs and workspace area.

## What it reads

- The docs above, and the code each sentence describes.
- [`docs/adr/`](../../../../docs/adr/README.md), its open decisions included.
- The README examples, run as written.

## Calibration

- **A first example that failed.** The README passed `readdlm`'s tuple to `gsreg`, which rejected it.
- **A default that was not.** The docs said adjusted R² chooses the best model; the code uses AIC.
- **Options that no longer exist.** `docs/src/index.md` was an old copy of the README.

## What not to report

- History: a changelog entry that describes the version it belongs to.
- A bug written in the docs as a known limitation is a finding, but the fix is to repair the code.

## Finding format

As in [the skill](../SKILL.md#finding-format).
