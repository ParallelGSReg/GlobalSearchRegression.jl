---
name: make-release
description: Release a new version of GlobalSearchRegression.jl - pick the version by semver, bump Project.toml and CITATION.cff through a pull request, register the merge commit with the General registry through JuliaRegistrator, and check that TagBot tagged it. Use only when the user asks to release, register or publish a version.
---

# Make Release

## Objective

Publish a version to the Julia General registry. A registered version can never be withdrawn, so
every step that reaches outside the repo waits for the user's explicit go-ahead.

## Workflow

1. **Check the starting point:**
   - `git fetch origin && git switch master && git pull --ff-only origin master`
   - The last Tests and Checks runs on `master` passed: `gh run list --branch master --limit 5`.
   - The last released version: `git tag --sort=-v:refname | head -1`, and the registry's own
     list, `https://github.com/JuliaRegistries/General/blob/master/G/GlobalSearchRegression/Versions.toml`.
2. **List what changed** since that tag: `git log --oneline <last-tag>..origin/master` and the
   merged PRs (`gh pr list --state merged --base master --search "merged:>YYYY-MM-DD"`).
3. **Pick the version** by [guardrail 5](../../rules/architecture-guardrails.md):
   - **patch**: fixes and internal changes that leave every result and the public API as they
     were;
   - **minor**: a new option, estimator, criterion or test whose default keeps the old behavior,
     or a fix that moves a result (the release notes say which results and why);
   - **major**: a changed or removed keyword, default, exported name, `GSRegResult` field read by
     users, equation syntax or CSV column.
   `Project.toml` may already carry an unreleased bump; check it against the rule rather than
   trusting it. Tell the user the version and why, and wait for the go-ahead.
4. **Bump through a pull request** (`create-branch` as `chore/release-vX.Y.Z`, `create-commit` as
   `chore(release): vX.Y.Z`, `make-pr`): `version` in `Project.toml`, and `version` and
   `date-released` in `CITATION.cff`, the date as `YYYY-MM-DD` (the CFF format), and the heading
   of `CHANGELOG.md`. Nothing else goes in this PR. The user merges it.
5. **Write the release notes** from the `Unreleased` section of `CHANGELOG.md`, which becomes the
   section of the version in the release PR: what changed for a user, grouped as breaking changes, new
   features, fixes and results that changed, each with its PR number. Show them to the user.
6. **Register**, only after the user confirms: comment on the merge commit of the release PR with
   the registrator trigger and the notes.

   ```bash
   gh api repos/ParallelGSReg/GlobalSearchRegression.jl/commits/<merge-sha>/comments \
     -f body="$(printf '@%s register\n\nRelease notes:\n\n%s\n' JuliaRegistrator "$(cat release-notes.tmp)")"
   ```

   The registrator bot answers in the same thread with the link to the pull request it opens in
   JuliaRegistries/General. If it does not answer within a few minutes, the JuliaRegistrator app
   may not be installed on the organization: stop and tell the user.
7. **Watch the registry PR** (`gh pr view <n> -R JuliaRegistries/General`): AutoMerge checks it
   and merges it after its waiting period. A failed check is fixed in this repo, never in the
   registry PR; a fix means a new patch version.
8. **Check the tag**: once the registry merges, `tagbot.yaml` creates the tag `vX.Y.Z` and its
   GitHub release (`gh release view vX.Y.Z`). If it did not within a day, run it by hand:
   `gh workflow run tagbot.yaml`.
9. **Report** the version, the registry PR, the tag and the release URL.

## Safety Rules

- Never register without the user confirming the version and the notes in this session.
- Never register a commit that is not on `master` or whose checks are red.
- Never delete or move a tag; never force-push.
- Never edit `Reproducibility/` or `paper/` as part of a release.
- No tool attribution in the release PR, the notes or the comment (see `create-commit`).
