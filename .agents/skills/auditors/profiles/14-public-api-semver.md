# 14. Public API and versions

## Criterion

The exported names, the keywords of `gsreg` and their defaults, the fields of `GSRegResult`, the
equation syntaxes and the columns of the files change only as the version allows
([guardrail 5](../../../rules/architecture-guardrails.md)). A new keyword keeps the old behavior by default. Every error the user can cause
comes from `src/strings.jl` and says what to change ([guardrail 6](../../../rules/architecture-guardrails.md)).

## When it applies

- `pr` mode: a change in an export, a keyword, a default, a column, a field or a message.
- `master` mode: the interface area.

## What it reads

- `src/interface.jl`, the module root, `src/gsreg_result.jl`, `src/strings.jl`, `Project.toml`.
- The same call, on the last registered version and on the head.

## Calibration

- **An option that replaces another.** With `outsample`, `criteria = [:aic]` was replaced by `rmseout`.
- **`nothing` as a value.** Options documented with a default of `nothing` failed when someone passed
  `nothing`.

## What not to report

- Internal functions, even if someone could call them.
- Deprecations announced with `Base.@deprecate`.

## Finding format

As in [the skill](../SKILL.md#finding-format).
