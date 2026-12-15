# 10. Security

## Criterion

No secret, token or personal data reaches the repo, an issue or a log. Each workflow has the least
`permissions` it needs, pins its actions by SHA, keeps no checkout credentials, and never puts text a
stranger wrote (a title, a branch name, a body) inside a `run:` script. The package writes only the
files the user asks for and never touches the network ([guardrail 9](../../../rules/architecture-guardrails.md)).

## When it applies

- `pr` mode: a change in `.github/`, `tooling/`, `.claude/`, `Project.toml`, or code that reads or
  writes files.
- `master` mode: the CI and tooling area.

## What it reads

- `.github/workflows/`, `.claude/settings.json`, `tooling/`.
- Every `open`, `CSV.write` and `eval` in `src/`.
- The source repository of each new dependency.

## Calibration

- **More permission than the job needs.** The TagBot workflow was neither pinned nor limited to the
  permissions it uses.
- **Look for** a PR title or branch name written inside a `run:` script instead of an `env:` value.
- **Look for** a dataset or an issue with someone's real data.

## What not to report

- Hardening with no one who could attack it: this is a library that runs on the user's own data.
- What zizmor and gitleaks already check and pass.

## Finding format

As in [the skill](../SKILL.md#finding-format).
