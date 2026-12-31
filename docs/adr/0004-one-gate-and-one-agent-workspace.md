# 0004. One list of checks and one agent workspace

**Status:** Accepted · **Date:** 2026-12-15

## Context

The tests ran on Travis, which closed, and nothing noticed for years. Several people contribute, each
with their own editor and their own AI tool, and each tool looks for its instructions in its own file.
Copies of the same rules drift from the first edit.

## Decision

- [`.pre-commit-config.yaml`](../../.pre-commit-config.yaml) is the only list of blocking checks. The
  commit hook, `make check` and CI run it, so what passes locally passes in CI. The test suite runs apart
  because it takes minutes.
- MegaLinter adds a wider set of linters in CI and blocks only on the ones that report zero today.
- Every tool is pinned, and a version is taken 14 days after its release, so a compromised release is
  noticed by others first.
- [`AGENTS.md`](../../AGENTS.md) and [`.agents/`](../../.agents/README.md) hold the only copy of the
  instructions, rules and skills. A tool that cannot read them gets a generated pointer, never a copy.
- What people and agents do is in issues and pull requests on GitHub, not in files of the repo.

## Options considered

- **Checks written in the workflows:** they can only fail after a push.
- **One set of instructions per tool:** works until someone edits one.
- **The backlog as files in the repo:** reviewable and offline, but the users of the package report in
  GitHub Issues, so there would be two lists.

## Consequences

- Contributing needs `uv`, besides Julia, and one `make setup`.
- A rule without a check depends on review; the
  [workspace guide](../../.agents/README.md#which-rule-has-a-check) lists which is which.
- Updates arrive two weeks late on purpose.
