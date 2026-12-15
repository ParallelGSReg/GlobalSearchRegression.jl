# 0003. A change keeps every result or changes it on purpose

**Status:** Accepted · **Date:** 2026-12-15

## Context

People publish what `gsreg` returns. A number that moves without notice between two versions cannot be
told apart from an error in their work. The plan moves all the code and then makes it faster: two kinds
of change that are only safe if a reviewer can see that no number moved.

## Decision

- A change is of one kind: it moves, cleans or speeds up code and every result stays within the
  tolerances of the [correctness gate](../../REFACTORING_PLAN.md#6-the-correctness-gate), or it changes
  results and says so with the values before and after.
- The golden tests that check it come before any code moves.
- A change in a released result goes in [`CHANGELOG.md`](../../CHANGELOG.md) with the affected versions
  and whether published results should be computed again.
- Known wrong results are fixed before the refactor, so the golden tests do not pin a bug
  ([ADR 0001](0001-stata-is-the-reference.md)).

## Options considered

- **Fix while moving:** less work, but a diff of hundreds of moved lines hides the one that changes a
  number.
- **Refactor first, fix later:** the golden tests would keep wrong values, and each fix would have to
  regenerate them.

## Consequences

- More and smaller pull requests.
- Someone who only wants to upgrade reads one table to know if it affects them.
