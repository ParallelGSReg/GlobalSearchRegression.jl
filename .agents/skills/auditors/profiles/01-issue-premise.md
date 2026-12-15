# 01. Issue and premise

## Criterion

The change does what its issue asks: every acceptance criterion holds on the head, and the PR says
how each was verified. The issue's premise (what its Context says exists, fails or is needed) is
true on the code. The proof the PR cites proves the claim.

## When it applies

- `pr` mode: always. The issue comes from the branch name, the PR body or a `Refs #N` line.
- `issues` mode: every slice, one premise check per issue.

## What it reads

- The issue (`gh issue view N --comments`), its acceptance criteria and the decisions in its comments.
- The diff, and the files on the head that each criterion names.
- The [Definition of Done](../../../../AGENTS.md#definition-of-done).

## Calibration

- **A premise narrower than the defect.** #16 asked to check `vce = "robust"` and `"cluster"` against
  Stata; the fixed-effects standard errors were wrong too.
- **A title that names the symptom.** #6 reads as a failed conversion of `nothing`; the cause was that
  `gsreg` rejected the tuple `readdlm(...; header = true)` returns.
- **Look for** a criterion that passes as soon as the error is gone. `outsample` with `panel_id` stopped
  with a `MethodError`, and fixing only the type gave coefficients that still used the held-out rows.

## What not to report

- Scope the issue leaves out on purpose, or that another issue tracks.
- A criterion you would phrase differently when it is testable as written.

## Finding format

As in [the skill](../SKILL.md#finding-format).
