---
name: auditors
description: Audit pull requests, branches without a PR, or areas of master in GlobalSearchRegression.jl through specialised review profiles (results, numerics, parallel and performance, public API, architecture, tests, repo hygiene). A refuter tries to knock down every finding, and the output is one table with a verdict per target and proposed issues. Use before merging a PR, after a large refactor, or to audit an area of master. It only reads.
---

# Auditors

## Objective

Find what a normal review misses, without crying wolf. Each target is read through every profile
that applies to it; every finding is then handed to a refuter whose only job is to prove it wrong.
What survives is reported. The audit only reads: it never edits code, comments on PRs or files
issues; it proposes them. The one thing it runs is the repo's own gates, in a throwaway worktree.

## Targets

- **A pull request:** `gh pr view <n>` and `gh pr diff <n>`, plus the files around each hunk.
- **A branch without a PR:** `git diff origin/master...<branch>` and its log.
- **An area of `master`:** a path or a concern ("the panel tests", `src/core.jl`), read whole.

"Run the auditors on the open PRs" means every open PR (`gh pr list`).

## Profiles

Apply each profile whose trigger matches the target; for an area of `master`, all of them.

| Profile | Trigger | What it looks for |
|---------|---------|-------------------|
| `results` | Any change under `src/` | A change in a coefficient, criterion, test statistic, best model or default that the PR does not state ([guardrail 1](../../rules/architecture-guardrails.md)); a statistic that departs from its Stata counterpart without saying so ([guardrail 2](../../rules/architecture-guardrails.md)) |
| `numerics` | Kernels, factorizations, `method`, data conversion | A literal or buffer in another float type than `method`'s, silent up/downcasting ([guardrail 4](../../rules/architecture-guardrails.md)); explicit inverses; unhandled collinearity; overflow or loss of precision in `_16` |
| `parallel-performance` | `src/core.jl` or `src/search/`, workers, `SharedArrays`, hot loops, any performance claim | Results that could depend on the number or order of workers ([guardrail 3](../../rules/architecture-guardrails.md)); type instability or allocations in the model loop; a speed-up claimed without a before-and-after benchmark |
| `api` | Exports, `gsreg` keywords and defaults, `GSRegResult`, equation parsing, CSV output | A break the version does not account for ([guardrail 5](../../rules/architecture-guardrails.md)); an error message outside `strings.jl` ([guardrail 6](../../rules/architecture-guardrails.md)); README or docs that no longer match |
| `architecture` | New files under `src/`, moved code, `include`s, the module root | New code outside its target folder, a submodule, or a dependency against the include order ([guardrail 10](../../rules/architecture-guardrails.md)); moved code mixed with a behavior change, or moved before the golden tests exist ([guardrail 11](../../rules/architecture-guardrails.md)); the project structure's table not updated after a move |
| `tests` | Any change | New behavior without a `@test` on its result; expected values without a named source; an engine change tested only serially; a test that writes into `test/` |
| `hygiene` | `Project.toml`, workflows, `.agents/`, `tooling/`, the archives | A dependency without approval or compat ([guardrail 7](../../rules/architecture-guardrails.md)); an edit in `Reproducibility/` or `paper/` ([guardrail 8](../../rules/architecture-guardrails.md)); an unpinned action or broad `permissions`; secrets; tool attribution; agent pointers edited by hand |

## How to run

1. List the targets and, for each, the profiles that apply.
2. For each PR or branch that is not merged, run [the gates](#gates-the-repo-runs-on-its-own).
3. Run each (target, profile) pair as an independent review. In Claude Code, run them as parallel
   subagents, each given the target, its profile row above, the rules files and the
   [finding format](#finding-format); another agent runs them one after the other. Each review
   reads the code itself and returns findings, or none, and lists what it could not verify.
4. Hand every finding to a refuter (a separate subagent in Claude Code) with the
   [refuter rules](#refuter-rules). Keep only the findings it marks `confirmed` or `plausible`.
5. Merge duplicates across profiles, keeping the strongest evidence.
6. Write the [output](#output).

## Gates the repo runs on its own

A review that reads only the diff cannot see a failing hook or a failing test, and an approved
change that breaks the author's next `git push` or the CI of the next PR is a finding the audit
missed. So, for a PR or a branch that is not merged, run the repo's own gates on the target, in a
throwaway worktree, never in the main checkout:

```bash
git fetch -q origin pull/<n>/head:refs/audit/pr-<n>       # a branch with no PR: its own ref
git worktree add --detach "$TMPDIR/audit-<n>" refs/audit/pr-<n>
cd "$TMPDIR/audit-<n>"
uvx pre-commit@4.7.0 run --from-ref "$(git merge-base origin/master HEAD)" --to-ref HEAD
make test            # only when the target changes src/, test/ or Project.toml and CI did not run it
cd - && git worktree remove --force "$TMPDIR/audit-<n>" && git update-ref -d refs/audit/pr-<n>
```

- **Which hooks.** The target's own `.pre-commit-config.yaml`; if the target has none (it branched
  before the hooks existed), the one on `origin/master`, since that is what it meets once it is
  rebased; if neither has one, the gates are not verified. Never borrow a config from another
  branch: its settings and local scripts are not in the target's tree, so every hook fails on old
  files and the noise hides any real failure.
- **Pass the range, never a shell variable holding the file list.** zsh does not split an unquoted
  variable, so every hook gets one nonexistent path, skips, and reports a pass.
- **CI.** For a PR, also read `gh pr checks <n>`. A PR from a fork shows no checks until a
  maintainer approves the workflow run; that is not verified, never a pass.
- **What is a finding.** A hook or test that fails on a file the diff touches is a finding
  (`major`: it blocks the author's next push or CI), with the hook or test and the `path:line` it
  names as **Where**. One that fails only on a file the diff does not touch is pre-existing: not a
  finding for this target.
- **What is not a pass.** A gate that could not run (no network for the hook environments, a
  missing tool, no config) goes to **Not verified** in the output; never report an unrun gate as a
  passing one.

## Finding format

Each finding states:

- **Where**: `path:line` on the target's head.
- **What**: the defect in one sentence.
- **Scenario**: a concrete input or state and what goes wrong, e.g. "`gsreg(\"y x*\", d;
  method = \"qr_16\")` with values above 65504 returns `Inf` coefficients without an error".
- **Rule**: the guardrail, coding standard or Definition of Done item it breaks, if any.
- **Severity**: `blocker` (wrong results, broken API, security), `major` (a missing test or doc
  for a change, a performance regression), `minor` (clarity, naming).

## Refuter rules

- Try to prove the finding wrong: read the code paths around it, the callers, the tests, the
  docs; run the scenario with `julia --project=.` when it is cheap.
- `refuted`: the scenario cannot happen, or the code already handles it. Say why, with the line.
- `confirmed`: the scenario was reproduced, or the code path to it is certain.
- `plausible`: neither proven nor disproven; say what would settle it.
- A finding without a concrete scenario is `refuted` by default.

## Output

One table per run, printed in the chat:

| Target | Verdict | Findings (blocker / major / minor) | Notes |
|--------|---------|------------------------------------|-------|

Verdicts: `ready` (no blocker or major), `needs changes`, `blocked` (a blocker). Below the
table, each surviving finding in the finding format with the refuter's status, then **Not
verified**: per target, the gates that did not run and the checks no one could make, with why.
A target whose gates did not run, or whose review did not come back, is never `ready`; its verdict
says `not verified`. Last, the proposed issues, one line each, for findings outside the target's
scope. Never file them; the user decides and `write-issue` files them.
