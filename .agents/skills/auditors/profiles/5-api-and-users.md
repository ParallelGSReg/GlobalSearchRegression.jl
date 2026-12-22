# 5. API and users

## Criterion

- Someone with scripts for the released version can upgrade: their call runs and gives the same answer,
  or the [changelog](../../../../CHANGELOG.md) says what changed, since which version the old number was
  wrong, and whether to compute published results again.
- Exported names, keywords, defaults, fields of `GSRegResult`, equation syntaxes and file columns change
  only as the version allows ([guardrail 5](../../../rules/architecture-guardrails.md)).
- What the user reads is right and finished: the summary, the messages, the labels. An error comes from
  `src/strings.jl` and says what to change ([guardrail 6](../../../rules/architecture-guardrails.md)).

## What it reads

- `src/interface.jl`, the module root, `src/gsreg_result.jl`, `src/strings.jl` and `Project.toml`.
- The same call on the last registered version (`git show v<version>:src/...`) and on the head.
- The output printed for OLS, fixed effects, averages and each family of tests.

## Found here before

- **The wrong "since".** Two criteria were first said to be wrong since 1.0.6; older tags showed they
  always were. Each "affected versions" needs the old code read or run.
- **An option that replaces another.** With `outsample`, `criteria = [:aic]` was replaced by `rmseout`.
- **`nothing` as a value.** Options documented with a default of `nothing` failed with `nothing`.
- **A version that does not load where it says.** 1.0.9 needs Julia 1.8 and did not declare it.

## What not to report

- Internal functions, even if someone could call them.
- A break a major version announces.
- Style you would prefer in a message that says what happened and what to do.
