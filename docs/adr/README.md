# Architecture decision records

An ADR says why the package is built the way it is: one decision, the options that were weighed and
what follows from it. The [guardrails](../../.agents/rules/architecture-guardrails.md) turn decisions
into a checklist and the [plan](../../REFACTORING_PLAN.md) says what is built next; both link here for
the reasons.

## How ADRs work here

- One decision per file, `NNNN-<kebab-slug>.md`, whose first line is `# NNNN. Title`, numbered in
  sequence and never renumbered. Start from [`template.md`](template.md).
- A PR proposes an ADR, and merging it accepts it, so it needs the maintainers' review. A decision that
  changes results, the public API or the dependencies is discussed in its issue first.
- A typo is fixed in place. A decision that changes is a new ADR: its Status line names the one it
  replaces, and the old one's says `Replaced by`.
- An ADR cites only earlier ADRs, except in its Status line.
- Write one when the next person would ask "why not the other way?". A change that a guardrail already
  decides does not need one.

`make check-docs` fails on a gap in the numbers, a title that does not match its file, an ADR missing
from the index and a citation of a later ADR.

## Index

| ADR | Decision |
|-----|----------|
| [0001](0001-stata-is-the-reference.md) | Stata is the reference for every number |
| [0002](0002-one-module-organized-in-folders.md) | One module, organized in folders by concern |
| [0003](0003-keep-results-or-change-them-on-purpose.md) | A change keeps every result or changes it on purpose |
| [0004](0004-one-gate-and-one-agent-workspace.md) | One list of checks and one agent workspace |

## Open decisions

They are in [section 9 of the plan](../../REFACTORING_PLAN.md#9-decisions-needed), with their options
and a recommendation. Each becomes an ADR when the maintainers decide it, and leaves that table.
