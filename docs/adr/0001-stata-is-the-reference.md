# 0001. Stata is the reference for every number

**Status:** Accepted · **Date:** 2026-12-15

## Context

The package is the high-performance version of the Stata command `gsreg`, and its users compare both.
Textbooks differ in degrees of freedom, small-sample adjustments and the constant of the likelihood, so
"the right formula" is not one formula.

Without a fixed reference, errors stay unseen. `bic`, `cp`, the White test and the standard errors with
fixed effects were wrong in released versions while every test passed, because the tests ran the options
and compared almost none of the results with a known value.

## Decision

- Every estimator, variance-covariance option, criterion and test gives the number of its Stata
  counterpart: `regress`, `xtreg, fe`, `estat ic`, `xttest2`, `xttest3`, `xtserial`.
- A difference with Stata is a bug, until Stata's documentation or source shows that it comes from a
  choice of ours. Then a comment next to the code and a line in the docs say so.
- Expected values in the tests name the command that printed them. Published Stata output is enough when
  Stata is not at hand ([`test/reference/`](../../test/reference/)).

## Options considered

- **R as the reference:** free and scriptable, but its packages disagree with each other on the same
  adjustments, and the users come from Stata.
- **Our own formulas from a textbook:** nothing outside the package could say they are wrong.

## Consequences

- A user can move a study from Stata and get the same numbers.
- Checking a new statistic needs a Stata licence, or published output of the same data.
- Where Stata itself is questionable we depart from it in writing: `xttest2` with unbalanced panels
  rejects too often, so `bplmtest` uses the periods each pair of panels shares.
