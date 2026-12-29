# 3. Docs, structure and CI

## Criterion

The code and every text about it say the same, new code is where the plan puts it, and the next
push, clone and release do what the docs say. It runs when the change touches anything outside
`src/`, `test/` and `benchmark/`.

Ask each question of every changed doc, workflow, hook, script and folder. Each is followed by a
defect it once caught or let through here.

### The texts

- **Do the docstrings, `README.md`, [`docs/src/`](../../../../docs/src/), the changelog, the
  [ADRs](../../../../docs/adr/README.md), the [plan](../../../../REFACTORING_PLAN.md), `AGENTS.md`
  and `.agents/` say what the code does?** Every option, default, column and command they name
  exists and works as described, and the examples run as written. When the code and a text
  disagree, name both sides, not which one is right. *A committed `Manifest.toml`, written by a newer
  Julia, broke the install the README describes.*

### The structure

- **Is new code in its target folder, in one module, with each concern written once?**
  (guardrails [10 and 11](../../../rules/architecture-guardrails.md), and the
  [project structure](../../../context/project-structure.md))

### The process

- **Does each gate check what its name says?** A gate that is red on every PR, or green while it
  measures nothing, is a finding. *The tests ran on Travis for years after it closed, and nothing
  said so.*
- **Do the next clone and release do what the docs say?** Follow the `Makefile`, the hooks, the
  workflows and the [`make-release`](../../make-release/SKILL.md) skill as someone about to use
  them.
- **Would each test of `tooling/` fail with the line it covers reverted?**

## What not to report

What the checks already cover and pass: links, formatting, pinned actions, permissions, secrets,
and versions written in two files. Files Stage 1 of the plan has not moved yet, or a layout you
would prefer. History: a changelog entry describes the version it belongs to.
