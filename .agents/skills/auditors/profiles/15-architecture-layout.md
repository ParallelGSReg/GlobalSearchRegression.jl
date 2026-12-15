# 15. Architecture and layout

## Criterion

New code is in its target folder, there is one module, and dependencies go one way
([guardrail 10](../../../rules/architecture-guardrails.md)). Existing code moves only in a PR of its own, with the golden tests passing
unchanged ([guardrail 11](../../../rules/architecture-guardrails.md)). The same concern is not written twice.

## When it applies

- `pr` mode: a new or moved file under `src/` or `test/`, an `include`, or the module root.
- `master` mode: the docs and workspace area.

## What it reads

- The [project structure](../../../context/project-structure.md) and its table of moves.
- The [target structure](../../../../REFACTORING_PLAN.md#5-target-structure) of the plan and
  [ADR 0002](../../../../docs/adr/0002-one-module-organized-in-folders.md).

## Calibration

- **Copies that must change together.** `GSPR_store_results!` exists four times, one per combination of
  two options: a fix in one of them is a fix in four.
- **Look for** a sign, a default or a tolerance changed inside a diff that says it only moves code.

## What not to report

- Today's files that Stage 1 has not moved yet.
- A layout you would prefer: the plan decided it.

## Finding format

As in [the skill](../SKILL.md#finding-format).
