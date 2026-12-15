# 19. Licensing and distribution

## Criterion

What ships, and under which terms, is known: the licence of each new dependency
([guardrail 7](../../../rules/architecture-guardrails.md)), the source and terms of each dataset and each piece of code adapted from someone
else, and what `Pkg.add` downloads. Formulas can be followed from a Stata `.ado`; its code cannot be
copied without its licence.

## When it applies

- `pr` mode: a change in `Project.toml`, a new dataset, or code that names an outside source.
- `master` mode: the CI and tooling area.

## What it reads

- `Project.toml`, `LICENSE.md`, `CITATION.cff`.
- The README of [`test/reference/stata/`](../../../../test/reference/stata/) and the headers of the
  datasets.

## Calibration

- **Look for** a dataset in `test/` without a source: it cannot be redistributed, and it cannot be
  checked either.
- **Look for** lines translated one by one from an `.ado` whose licence nobody read.

## What not to report

- Licences of tools that only run in CI.
- A licence you could not read: put it in `not_verified`.

## Finding format

As in [the skill](../SKILL.md#finding-format).
