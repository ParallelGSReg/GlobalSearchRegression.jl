# `.agents/`: the agent workspace

The one authored copy of the agent skills, rules and context, for every tool. The operating
manual is the repo-root [`AGENTS.md`](../AGENTS.md): Cursor and GitHub Copilot read it natively,
`CLAUDE.md` imports it with `@AGENTS.md`, and
[`.github/copilot-instructions.md`](../.github/copilot-instructions.md) points to it. The hooks
and scripts named below are described in its [Tooling](../AGENTS.md#tooling) section.

```text
.agents/skills/{id}/SKILL.md   one workflow per folder (id == folder name, kebab-case), optional templates/ or profiles/
.agents/rules/                 architecture-guardrails.md, coding-standards.md
.agents/context/               domain-glossary.md, project-structure.md
.agents/retro-log.md           one entry per retro: what was learned and what changed here
```

## Add or change a skill

1. Write `.agents/skills/{id}/SKILL.md` with `name` and `description` frontmatter and the workflow
   body; put any content templates in a subfolder and link them by relative path.
2. Run `make sync-agents`. It writes the pointer in `.claude/skills/{id}/SKILL.md` (Claude Code
   reads skills only from there; Copilot reads `.agents/skills` itself) and prunes the pointer of
   a skill that no longer exists. Commit the pointer; never edit it by hand.
3. Add or update the skill's row in the skills table of [`AGENTS.md`](../AGENTS.md#skills), the one
   list of skills.

## Add or change a rule or context file

- A rule cites its source: the code it protects, the Stata command it follows, or the paper.
  The source keeps the rationale, the rule keeps the checklist.
- Guardrails are numbered for good: other files cite them by number, so a new one goes at the end.
- Rules and context are linked from `AGENTS.md`, so they need no pointer.

## Which rule has a check

| Rule | Check |
|------|-------|
| Agent assets are edited only here; pointers are generated | `check-agents` hook |
| Every dependency has a compat entry, no stale dependencies, no ambiguities or type piracy | Aqua, in the test suite (`make test`, `tests.yaml`) |
| The package works on the LTS and the latest Julia | `tests.yaml` matrix |
| No secrets in the repo | `gitleaks` and `detect-private-key` hooks, the full-history scan in `checks.yaml`; Claude Code may not read `.env` files |
| No tool attribution | `no-tool-attribution` commit-msg hook; `pr-text.yaml` on the PR title and body |
| Workflows pinned by SHA, least privilege | `actionlint` and `zizmor` hooks |
| `Reproducibility/` and `paper/` are not reformatted | excluded from every hook in `.pre-commit-config.yaml` |
| Never `--no-verify` or force-push | Denied in `.claude/settings.json`, for Claude Code only |

Every other rule (the guardrails, the coding standards, the workflow in `AGENTS.md`) is prose:
review catches it, and the `auditors` skill looks for it on purpose.

## Tool settings

[`.claude/settings.json`](../.claude/settings.json) is written by hand and committed, not
generated. It allows the repo's own checks and read-only PR inspection (`make check`, `make test`,
`make sync-agents`, `tooling/*.py`, `gh pr view`, `gh run view`) so agents do not stop to ask, and
denies what the boundaries of `AGENTS.md` forbid (force-push, `--no-verify`, reading `.env`).
Personal permissions go in the git-ignored `.claude/settings.local.json`.

## Getting better

A substantive session ends with the [`retro`](skills/retro/SKILL.md) skill: each correction or
friction becomes an edit of the asset that should have prevented it, preferably a check rather
than a sentence, and the iteration is logged in [`retro-log.md`](retro-log.md).
