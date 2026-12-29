# 1. Request and users

## Criterion

The change does what its issue asks, its text says only what is true, and someone with scripts for
the released version can upgrade and understand what they read. It runs on every target. This
auditor reads the issue and the text of the PR; the others read the code.

Ask each question of the issue, the PR body, the commit messages and the changelog. Each is followed
by a defect it once caught or let through here.

### The request

- **Does each acceptance criterion hold on the head?** Read the issue with its comments, not its
  copy in the PR, or what the PR says it achieves when there is no issue. A criterion is met by the
  result it names, not by the error going away. *`outsample` with `panel_id` stopped with a
  `MethodError`; fixing only the type gave coefficients that still used the held-out rows.*
- **Is the premise true in the code?** What the issue says fails, or is needed, may be narrower than
  the defect. *#16 asked to check two `vce` options against Stata; the standard errors of fixed
  effects were wrong too.*
- **Does the proof prove it?** Each count, "passes", "same as Stata" and "no change in results"
  holds on this head, and the command it cites fails without the change. *A body said "No change in
  results" after the branch gained fixes that change several; "41/41 tests pass" was written for a
  repository that had two.*

### The upgrade

- **Does a call written for the released version still run and give the same answer?** Run it on
  the last registered tag (`git show v<version>:src/...`) and on the head. Exported names, keywords,
  defaults, fields of `GSRegResult`, equation syntaxes and file columns change only as the version
  allows ([guardrail 5](../../../rules/architecture-guardrails.md)). *With `outsample`,
  `criteria = [:aic]` was replaced by `rmseout`; options documented with a default of `nothing`
  failed with `nothing`.*
- **Does the [changelog](../../../../CHANGELOG.md) say what changed, since which version the old
  number was wrong, and whether to compute published results again?** Each "since" needs the old
  code read or run. *Two criteria were first said to be wrong since 1.0.6; older tags showed they
  always were.*
- **Does it load where `Project.toml` says it does?** *1.0.9 needed Julia 1.8 and did not declare
  it.*

### What the user reads

- **Are the summary, the labels and the messages right and finished?** Print the output for OLS,
  fixed effects, averages and each family of tests. An error comes from `src/strings.jl` and says
  what to change ([guardrail 6](../../../rules/architecture-guardrails.md)).
- **Does a doc make a user get a wrong number or a failed call?** *The first example of the README
  passed the tuple of `readdlm`, which `gsreg` rejected; the docs said adjusted R² chooses the best
  model, and the code used AIC.*

## What not to report

Scope the issue leaves out on purpose, or that another issue tracks. Internal functions, even if
someone could call them, and a break a major version announces. Wording, and a message that says
what happened and what to do in words you would choose otherwise: a text is a finding only when it
hides a change in results or says that something was proven when it was not. Points people raised on
the PR: they are in the record, and another agent follows them.
