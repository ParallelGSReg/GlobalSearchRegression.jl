---
name: auditors
description: Audit pull requests, branches without a PR, areas of master or the open issues of GlobalSearchRegression.jl with read-only auditors, each applying numbered review profiles (results and Stata parity, numerics, real-world data, parallelism, public API, tests, docs, security, releases...). A strict refuter judges every finding, and the output is one table with a verdict per target. Use before merging a PR, after a large refactor, to audit an area of master or the backlog, when the user asks for the auditors.
---

# Auditors

## Objective

Find what a normal review misses, and only what holds up. Each **auditor** reads one target through a
few numbered **profiles** (one criterion each, in [`profiles/`](profiles/)). A strict **refuter** then
tries to knock down every finding. A **synthesis** says each root cause once and gives a verdict per
target.

The auditors only read. They never edit the repo, comment on GitHub or file issues. The one exception
is the [gates auditor](#gates), which runs the repo's own checks in a throwaway worktree. What a run
finds becomes a change in the PR, an issue written with [`write-issue`](../write-issue/SKILL.md), or a
decision for the user, after the run and only when they ask.

## When to use

- Before merging a PR, or on a branch that has none yet.
- On an area of `master`, or all of it: before a release, and before and after a refactor stage.
- On the open issues: duplicates, testable criteria, what is already fixed.
- Again on a PR after its findings were fixed: a fix can bring a defect of its own.

A run with N auditors takes about 2N + 2 agents. It runs when the user asks, never on every commit.

## How to run

**In Claude Code**, call the `Workflow` tool with [`auditors.js`](auditors.js), and `args` as a JSON
object, never a string:

| The user says | `args` |
|---------------|--------|
| "run the auditors on PR 14" | `{ prs: [14] }` |
| "audit my open PRs" | `{}` |
| "audit the branch fix/7-intercept-only-model" | `{ branches: ["fix/7-intercept-only-model"] }` |
| "audit master", "only the estimators" | `{ mode: "master" }`, `{ mode: "master", only: ["estimators"] }` |
| "audit the open issues" | `{ mode: "issues" }` |
| "only results and numerics on PR 14, in Spanish" | `{ prs: [14], onlyProfiles: [2, 4], language: "Spanish" }` |

```text
Workflow({ scriptPath: ".agents/skills/auditors/auditors.js", args: { prs: [14] } })
```

**In any other tool**, do by hand what the script does, with subagents if the tool has them and one
review after the other if not:

1. List the targets and [what is already known](#what-is-already-known).
2. Pick each target's profiles from the [routing](#routing), at most six per review.
3. Review, reading each profile's file in full first; run the [gates](#gates).
4. Refute every finding with the [refuter rules](#refuter-rules), ideally in a fresh context.
5. Write the [output](#output).

### Arguments

| Argument | Mode | Default | What it does |
|----------|------|---------|--------------|
| `mode` | all | `"pr"` | `"pr"`, `"master"` or `"issues"` |
| `prs`, `branches` | pr | the user's open PRs | The targets; a branch with an open PR is audited as that PR |
| `onlyProfiles` | all | none | Profiles, by number or name, that replace the routing |
| `extraProfiles` | all | none | Profiles added to the routing |
| `areas` | master | the eight of the script | `[{ id, scope, profiles }]`, replacing the default areas |
| `only` | master | none | Keep the areas whose id contains one of these words |
| `transversal` | master | `true` | `false` skips profiles 11, 12 and 13 over the whole package |
| `ref` | master, issues | `"origin/master"` | The ref audited |
| `gates`, `tests` | all | `true` | `false` skips the gates auditor, or only its test suite |
| `groupSize`, `sliceSize` | all | `6`, `20` | Profiles per auditor, issues per slice |
| `focus` | all | none | A text every auditor reads, such as "the degrees of freedom with gaps" |
| `language` | all | `"English"` | The language of the synthesis |

## Routing

In `pr` mode, every target gets profiles 1, 3, 7, 8, 18 and 21, and 22 when someone reviewed it. The
changed paths add the rest:

| Changed path | Profiles |
|--------------|----------|
| `src/` | 2, 4, 5, 6, 12, 14 |
| `src/core.jl`, `src/search/`, `benchmark/` | 11, 13 |
| The interface, messages and summary of `src/` | 17 |
| The module root, or a file in a folder of `src/` or `test/` | 15 |
| `test/reference/` | 2, 19 |
| `Project.toml`, `LICENSE.md`, `CITATION.cff` | 9, 10, 14, 19 |
| `.github/`, `.claude/`, the `Makefile`, the tools' dotfiles | 9, 10 |
| `tooling/` | 6, 9, 10 |
| `README.md`, `docs/src/` | 17, 20 |
| `AGENTS.md`, `.agents/` | 20 |

In `master` mode there is one auditor per area (interface, data, estimators, diagnostics, selection,
output, tests and tooling, docs and workspace) and one over the whole package for each of profiles 11,
12 and 13. In `issues` mode, one per slice with profiles 16 and 1, and one that looks for duplicates.

## What is already known

The most common false finding is an intentional behavior reported as a bug. So each run first builds,
from the repo and GitHub and never from memory, the list of what is decided or tracked: the ADRs, the
deviations from Stata a comment states, the plan, the open issues, the Unreleased section of the
changelog, and the limits each PR states as accepted. An open point of a reviewer is never on that
list: profile 22 checks it.

## Gates

A review that only reads cannot see a failing hook or test. So each target has an auditor that runs the
repo's own checks, in a throwaway worktree and never in the main checkout:

```bash
git fetch -q origin pull/<n>/head:refs/audit/pr-<n>       # a branch with no PR: its own ref
git worktree add --detach "$TMPDIR/audit-<n>" refs/audit/pr-<n>
cd "$TMPDIR/audit-<n>"
uvx pre-commit@4.7.0 run --from-ref "$(git merge-base origin/master HEAD)" --to-ref HEAD
make test            # only when src/, test/ or Project.toml change and CI did not run it on this head
cd - && git worktree remove --force "$TMPDIR/audit-<n>" && git update-ref -d refs/audit/pr-<n>
```

- **Which hooks:** the target's own `.pre-commit-config.yaml`; if it branched before the hooks existed,
  the one of `origin/master`, which it meets once it is rebased; if neither has one, not verified.
- **Pass a range, never a shell variable with a list of files.** zsh does not split it, every hook
  skips, and that reads as a pass.
- **One finding for all the failing hooks**, with the files and lines they name. A failure only on files
  the target does not touch is pre-existing.
- **An unrun gate is never a pass**: no network, a missing tool, or a PR from a fork whose CI waits for
  approval goes to what was not verified.

## Finding format

| Field | What it holds |
|-------|---------------|
| `profile` | The profile, such as `P2 Results and Stata parity` |
| `title` | The defect in one line |
| `where` | A `path:line` the auditor read; `#N` when the finding is about an issue alone |
| `scenario` | An input, then the wrong outcome: "`gsreg(\"y x*\", d; intercept = false)` returns `F = Inf`" |
| `severity` | `high`: a wrong number, lost data, a broken public call, a security hole. `medium`: a failing check that CI runs, a behavior change nobody stated, a changed number without proof. `low`: everything else |
| `confidence` | `high`, `medium` or `low` |
| `action` | `change-in-pr`, `new-issue`, `update-existing-issue`, `decision-needed` or `none` |

- Only `high` and `medium` block a merge.
- A line the target did not write is pre-existing: `low`, `new-issue`, a title that starts with
  "Pre-existing:". It never counts against the target. A wrong number is always reported.
- One root cause is one finding, with every place it shows.
- A suspicion that only a command, Stata or another machine can settle is an **open check**, with how to
  settle it, not a finding and not a footnote.

## Refuter rules

- Open the `path:line`, read the whole function, its callers and whatever pins the behavior. Run the
  scenario when it is cheap. Check a claim about a Stata formula against its manual or its `.ado`.
- `confirmed`; `partly-true`, real but overstated, with a lower severity; `needs-run`, which becomes an
  open check; `refuted`. What cannot be confirmed is refuted.
- A refuter can lower a severity, never raise it. It names each finding by its id.

## Output

The workflow returns `{ synthesis, coverage, merged, checks, unverified, not_audited }`. Show the user
the `synthesis`: the summary, one table of findings, a verdict per target, the open checks, the
decisions needed and the proposed issues. The verdict is computed, not written:

| Verdict | When |
|---------|------|
| `NOT AUDITED`, `PARTLY AUDITED` | Some or all of its auditors returned nothing; never read as clean |
| `fix before merging` (`needs work`) | A `high` or `medium` finding survived |
| `settle the open checks first` | An open check, or a finding no refuter judged, could be `high` or `medium` |
| `awaits the reviewer's re-review` | Nothing else blocks, and a review still asks for changes |
| `ready to merge` (`sound`) | None of the above |

When the user asks to post the findings as a review: one comment per finding; those that are `low` start
with "Optional:"; the pre-existing ones go in the body, not counted; and the review asks for changes
only if something blocks.

## Lessons

- **A soft refuter confirms everything**, so what it cannot confirm is refuted.
- **An auditor with fifteen profiles applies none well**, so each gets at most six.
- **An auditor that died looks like one that found nothing**, so a missing result has its own verdict.
- **Reading is not running.** The audit that found the wrong `bic`, `cp` and White test compared numbers
  with published Stata output; years of reading the code had not seen them.
- **Too strict is also wrong.** When every detail is required, authors stop telling a bug from a comma,
  so only what breaks a result, a call or CI blocks.

After changing the script or a profile, run `make test-tooling`.

## Profiles

In a profile's Calibration, each bold line is a finding of this repo, and each "Look for" is a case to
check that has not been found here.

| # | Profile | Criterion |
|---|---------|-----------|
| 1 | [Issue and premise](profiles/01-issue-premise.md) | The change meets its issue, and the issue's premise is true |
| 2 | [Results and Stata parity](profiles/02-results-stata-parity.md) | Every number equals Stata's, and every change in a number is stated |
| 3 | [Users and upgrades](profiles/03-downstream.md) | Who used the released version can upgrade and knows what changed |
| 4 | [Numerics and precision](profiles/04-numerics.md) | Each method computes what it names, in its precision, accurately |
| 5 | [Real-world data](profiles/05-real-world-data.md) | Missing values, gaps, odd ids and collinear data work or fail clearly |
| 6 | [Honest results](profiles/06-honest-results.md) | An unknown is never reported as a number or as a pass |
| 7 | [Tests](profiles/07-tests.md) | The new test fails without the change, and its expected values have a source |
| 8 | [Docs, decisions and code agree](profiles/08-docs-decisions-code.md) | README, docs, changelog, ADRs, `.agents/` and code say the same |
| 9 | [CI, tooling and release](profiles/09-ci-tooling-release.md) | The next push, clone and release do what the docs say |
| 10 | [Security](profiles/10-security.md) | Secrets, workflow permissions and other people's text |
| 11 | [Parallel equals serial](profiles/11-parallel-equals-serial.md) | Workers never change a result |
| 12 | [End-to-end contracts](profiles/12-end-to-end-contracts.md) | What each step writes is what the next one reads, up to the CSV |
| 13 | [Scale and performance](profiles/13-scale-performance.md) | The model loop, the memory, and claims about speed |
| 14 | [Public API and versions](profiles/14-public-api-semver.md) | Public names, defaults and columns follow semver |
| 15 | [Architecture and layout](profiles/15-architecture-layout.md) | New code in its folder, moves apart from changes |
| 16 | [Issues and backlog](profiles/16-issues-backlog.md) | The open issues are sound |
| 17 | [Visible surface](profiles/17-visible-surface.md) | What a user reads is right and finished |
| 18 | [Claims and the PR's text](profiles/18-status-claims.md) | Every claim in the PR, the commits and the changelog holds |
| 19 | [Licensing and distribution](profiles/19-licensing-distribution.md) | What ships, and under which terms |
| 20 | [Usable by a newcomer](profiles/20-usable-by-a-newcomer.md) | Someone with only the repo can do it |
| 21 | [Moving master and sibling PRs](profiles/21-moving-master-siblings.md) | Still right against today's `master` and the other open PRs |
| 22 | [Review rounds](profiles/22-review-rounds.md) | The blocking points of earlier reviews are solved |
