---
name: results-review
description: Review a change that touches a number gsreg reports (a coefficient, standard error, criterion, test statistic, ranking or average) against a checklist that asks for proof by reference values, not by coverage. Use before committing or approving any change under src/ that can move a result, and when adding an estimator, a vce or a test.
---

# Results review

## Objective

Confirm that a change to a number is proven by a comparison with a value from outside the package. The
suite once called `gsreg` with every option and passed while `bic`, `cp`, the White test and every
fixed-effects standard error were wrong: the code ran, and nothing said what it had to return.

This is one criterion in depth. The [auditors](../auditors/SKILL.md) cover the rest of a PR.

## When to use

When a diff can change what any of these report: an estimator or a factorization, a `vce`, a criterion
or the composite order, a residual or panel test, the averages, the estimation sample, the data
preparation before the estimation, or the precision of any of them. If it cannot, say why in one line
and stop.

## Workflow

1. Read the diff, and list each statistic it can move.
2. For each one, walk the checklist. Each item is a pass with its evidence (the test, the command and
   its output) or a fail with what is missing.
3. Run the case on `master` and on the branch, and write both numbers.
4. Report. One failed item blocks.

## Checklist

1. **The reference is named.** The Stata command and its options, the published table or the closed-form
   result, in the test. A value copied from the package's own output is not a reference.
2. **The formula is the source's.** Read it in the Stata manual ("Methods and formulas") or in the
   `.ado`, and compare the degrees of freedom, the small-sample adjustment, the constant of the
   likelihood and what counts as a parameter.
3. **The test fails on `master`.** Run it there. A test that passes before the change proves nothing about
   it.
4. **Every path to the number is covered**: OLS and fixed effects, with and without intercept, each `vce`
   that applies, with `outsample`, serial and parallel ([guardrail 3](../../rules/architecture-guardrails.md)).
5. **Every copy of the code changed.** `grep` for the old expression: some functions exist once per
   combination of options.
6. **The methods agree.** `svd`, `qr` and `cho` give the same number in `_64`, and `_32` and `_16` agree
   within the tolerance of their precision.
7. **Degenerate data has a defined outcome**: gaps, unbalanced panels, panels of one row, collinear
   auxiliary regressors, a perfect fit. `NaN` or a clear error, never a finite wrong number.
8. **The size of a test is right**, for a new or changed hypothesis test: simulate under the null with a
   fixed seed, and about 5% of the samples reject at 5%.
9. **The best model is checked**, not only the statistic: a criterion off by a constant ranks the same,
   and one off by a factor may not.
10. **The change is stated**: the values before and after in the PR, the affected versions in
    [`CHANGELOG.md`](../../../CHANGELOG.md), and the docs ([guardrail 1](../../rules/architecture-guardrails.md)).

## Report

```text
Results review: <branch or PR>
Statistic: standard errors with ols_fe
  master 0.0175973 -> branch 0.0179505; Stata: xtreg invest value capital, fe -> .0179505
  1. Reference named ......... PASS  test/estimators/vce.jl
  2. Formula ................. PASS  nobs - ncoef - (groups - 1), xtreg manual
  7. Degenerate data ......... FAIL  no case with a panel of one row
Verdict: BLOCK (item 7)
Needed: a test with a one-row panel.
```

Coverage is never evidence here, and "the same as before" is not the same as right.

## Rules

- If Stata is not at hand, use its published output or derive the value by hand, and say which. If
  neither exists, the item is open and the PR says so: never mark it as passed.
- A deliberate difference with Stata needs its comment in the code and its line in the docs
  ([guardrail 2](../../rules/architecture-guardrails.md)).
