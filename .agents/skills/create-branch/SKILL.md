---
name: create-branch
description: Create and validate git branches safely with consistent naming, master synchronization, and optional upstream setup. Use when the user asks to create a branch, start a feature/fix/chore branch, or prepare a branch before commits or PRs.
---

# Create Branch

## Objective

Create a git branch in a safe, repeatable way, following naming conventions and verifying readiness for upcoming commits or PR creation.

## Workflow

1. Confirm branch intent from user input:
   - Type: `feature`, `fix`, `perf`, `refactor`, `docs`, `test`, `chore`
   - Issue number: from the user or the issue being worked on (see `write-issue`)
   - Slug: short lowercase words separated with `-`
2. Build branch name with the pattern of [`AGENTS.md`](../../../AGENTS.md#workflow):
   - `<type>/<issue-number>-<slug>`, or `<type>/<slug>` only for work without an issue
   - Examples: `fix/15-outsample-off-by-one`, `refactor/22-move-output-folder`
3. Validate repo state before creating the branch:
   - Run `git status --short --branch`
   - If there are unrelated changes, warn and continue only if user agrees.
4. Sync `master` before branching:
   - `git fetch origin master`
   - `git switch master`
   - `git pull --ff-only origin master`
5. Create the branch:
   - `git switch -c <branch-name>`
   - If branch already exists locally, use `git switch <branch-name>`.
6. Verify current branch:
   - Run `git branch --show-current`
7. Optional remote tracking when requested:
   - `git push -u origin <branch-name>`
8. Report outcome:
   - Branch created/switched
   - Current branch name
   - Whether `master` was synchronized successfully
   - Whether upstream was configured

## Naming Rules

- Use lowercase only.
- Use `-` as separator.
- Avoid spaces, underscores, and special characters.
- Keep names short but descriptive.
- Include the issue number first when there is one:
  - `feature/12-random-effects` (issue #12)

## Safety Rules

- Never delete or overwrite branches unless explicitly requested.
- Never use force push unless explicitly requested.
- Never change global git config.
- Use fast-forward only when updating `master`; if it fails, stop and report next action.
- If branch creation fails, show exact error and propose next command.

## Command Template

```bash
git status --short --branch
git fetch origin master
git switch master
git pull --ff-only origin master
git switch -c <type>/<issue-number>-<slug> || git switch <type>/<issue-number>-<slug>
git branch --show-current
```
