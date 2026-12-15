# 09. CI, tooling and release

## Criterion

What the next push, the next clone and the next release do is what the docs say. The workflows, the
hooks, the `make` targets, the registration and TagBot work as written; versions are pinned and older
than the 14-day cooldown; a version written in two places is the same in both. A gate that is red on
every PR, or green while it measures nothing, is a finding.

## When it applies

- `pr` mode: a change in `.github/`, `tooling/`, the `Makefile`, a dotfile of a tool or `Project.toml`.
- `master` mode: the CI and tooling area.

## What it reads

- `.github/workflows/`, `.pre-commit-config.yaml`, `.mega-linter.yml`, the `Makefile`, `tooling/`.
- The last runs (`gh run list`, `gh run view --log-failed`).
- The [`make-release`](../../make-release/SKILL.md) skill, as someone about to follow it.

## Calibration

- **A committed Manifest that broke the install.** Written by a newer Julia, it made
  `Pkg.instantiate()` fail on the LTS.
- **A badge nobody feeds.** The coverage badge kept an old number because CI had stopped uploading
  coverage.
- **No tests for years.** The tests ran on Travis, which had closed, and nothing said so.

## What not to report

- A version Dependabot has not proposed because its cooldown has not passed.
- A failing check the PR body already states.

## Finding format

As in [the skill](../SKILL.md#finding-format).
