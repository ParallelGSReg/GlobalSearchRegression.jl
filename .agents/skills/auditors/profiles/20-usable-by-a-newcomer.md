# 20. Usable by a newcomer

## Criterion

Someone with only the repo can do it: install the package and run the README from top to bottom;
clone, run `make setup`, change a statistic, test it and open a PR; release a version with the skill.
Every step works as written, in order, on the Julia versions the README names.

## When it applies

- `pr` mode: a change in the README, `docs/src/`, `AGENTS.md`, `.agents/` or the `Makefile`.
- `master` mode: the docs and workspace area.

## What it reads

- The README and [`AGENTS.md`](../../../../AGENTS.md), read as someone following them.
- The skills, for a command that no longer exists or a file that moved.

## Calibration

- **A first step that failed.** The README's basic example stopped with a `MethodError`.
- **A step that needs rights.** CompatHelper's PRs run no CI until an administrator adds a deploy key,
  and only a person can do that: such a step is said where the tool is described.

## What not to report

- Polish of wording when every step works.
- Knowledge of econometrics or Julia the package can assume.

## Finding format

As in [the skill](../SKILL.md#finding-format).
