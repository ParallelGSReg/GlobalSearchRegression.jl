# 12. End-to-end contracts

## Criterion

What each step produces is what the next one expects, from the equation to the CSV: the covariate
order, the header and the columns of `results`, the model index, the rows dropped and reordered, the
`bestresult` and `average` arrays, the text summary and both CSV files. Names, positions, types and
`NaN` all match, for every combination of options.

## When it applies

- `pr` mode: a change in two or more steps of the search, in the header, or in the output.
- `master` mode: one transversal auditor over the whole package.

## What it reads

- The code that writes a column and the code that reads it, together.
- `get_result_header`, `GSPR_store_results!`, `to_string`, `export_csv`.
- One run per family of options, reading the CSV back.

## Calibration

- **Two files with one name.** Exporting to a name without `.csv` wrote every model and the best one to
  the same file.
- **A name that looks like a suffix.** Covariates with `_b`, `_t` or `_bstd` inside their name were
  mistaken for columns of another one.
- **Look for** residuals or fitted values exported in the order of the sorted panel, not of the user's
  rows.

## What not to report

- A mismatch inside one step: that step's own profile covers it.
- Internal names no one outside the step reads.

## Finding format

As in [the skill](../SKILL.md#finding-format).
