# 1. Request and claims

## Criterion

- The change does what its issue asks, or what the PR says it has to achieve when there is no issue.
  Every acceptance criterion holds on the head, and the premise (what the Context says fails or is
  needed) is true on the code.
- Every claim of the PR body, the commit messages and the changelog holds on the head: each count, each
  "passes", each "same as Stata", each "no change in results". The proof cited proves the claim.

## What it reads

- The issue with its comments, the PR body, the commit messages and the state of CI.
- The files, counts and commands the text cites, on the head.

## Found here before

- **A premise narrower than the defect.** #16 asked to check two `vce` options against Stata; the
  fixed-effects standard errors were wrong too.
- **A sentence older than the branch.** A PR body said "No change in results", and the branch later
  gained fixes that change several.
- **"41/41 tests pass"** for a repository that had two.
- **Look for** a criterion that passes as soon as the error is gone. `outsample` with `panel_id` stopped
  with a `MethodError`; fixing only the type gave coefficients that still used the held-out rows.

## What not to report

- Scope the issue leaves out on purpose, or that another issue tracks.
- Wording. A text that is wrong is a finding only if it hides a change in results or says that something
  was proven when it was not.
