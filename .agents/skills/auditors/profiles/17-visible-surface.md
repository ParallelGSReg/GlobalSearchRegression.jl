# 17. Visible surface

## Criterion

What a user reads is right and finished: the printed summary, the error and warning messages, the
progress messages, the README and the docs page. Labels say what the number is, columns line up, the
units and the sample are stated, names are the user's own, and no internal name or developer note
shows.

## When it applies

- `pr` mode: a change in `to_string`, `show`, `src/strings.jl`, the README or `docs/src/`.
- `master` mode: the output area.

## What it reads

- The output of `gsreg` printed for OLS, fixed effects, averages and each family of tests.
- `src/strings.jl`, as someone who just caused each error.

## Calibration

- **An error that does not name the problem.** Collinear or invalid data failed inside the search; the
  message now says which variable is the problem.
- **Look for** a statistic printed under the name of its pooled or panel counterpart.

## What not to report

- Style you would prefer in a message that says what happened and what to do.
- The wording of internal comments.

## Finding format

As in [the skill](../SKILL.md#finding-format).
