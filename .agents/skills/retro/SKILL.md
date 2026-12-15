---
name: retro
description: "Run a session retrospective: detect lessons learned and friction, then propose or apply concrete improvements to the agentic workspace (rules, skills, AGENTS.md, docs, settings) and log the iteration. Treats each session as one turn of a self-improvement loop. Use when wrapping up a substantive session, or whenever the user asks to capture lessons / improve the workspace."
---

# Retro

## Objective

Turn what happened in this session into a durable improvement of the workspace, so the next
session starts better. One retro is one iteration of the loop, recorded in
[`.agents/retro-log.md`](../../retro-log.md).

## Workflow

1. **Collect signals** from the session, concretely (quote the moment, not a paraphrase):
   - Corrections: the user said "no", "that's wrong", or redid something by hand.
   - Friction: repeated questions, failed commands, missing context that had to be dug up.
   - Wins: an approach the user explicitly confirmed and that should become the default.
   - Drift: a rule, skill, or doc that turned out stale, contradictory, or missing.

2. **Diagnose each signal** to the asset that should have prevented it:

   | Signal was about | Fix goes in |
   |------------------|-------------|
   | How to work in this repo | `AGENTS.md` |
   | A recurring workflow | a skill under `.agents/skills/` |
   | A constraint on code | `.agents/rules/` |
   | Vocabulary or layout | `.agents/context/` |
   | A decision and its reasons | an ADR in `docs/adr/` |
   | A defect a review should have seen | the Calibration of an auditor profile |
   | The bar for "done" | the Definition of Done in `AGENTS.md` |
   | What the package does, an option or an output | `README.md` and `docs/src/` |
   | A check that should have caught it | a hook in `.pre-commit-config.yaml`, a check in `tooling/`, or a test in `test/` |
   | A command the agent kept asking permission for | `.claude/settings.json` (shared) or `.claude/settings.local.json` (personal) |
   | A personal preference of the user, not a repo rule | the agent's own memory, not the repo |
   | Work still to do | an issue via the `write-issue` skill |

   Drop signals that only mattered to this session. Prefer editing an existing asset over
   adding a new one; prefer deleting a stale line over adding a correcting one.

3. **Propose** the changes as a short list: signal → asset → exact edit. Ask the user which
   to apply. Apply directly only what the user already asked for in this session.

4. **Apply** the approved edits on a branch (`create-branch`, type `chore`), never on `master`.
   Edit only canonical files under `.agents/`, then run `make sync-agents` so the skill pointers
   stay in sync, and `make check` before committing.

5. **Log the iteration** at the top of `.agents/retro-log.md`:

   ```markdown
   ## YYYY-MM-DD: <one-line theme>

   - **Context:** what the session was about.
   - **Changes:** what was edited, and why (signal → asset).
   - **Follow-ups:** what was proposed but not applied, or issues filed.
   ```

6. **Report** the list of applied changes and follow-ups. Do not commit unless asked.

## Rules

- Evidence over opinion: every change traces to a concrete moment of the session.
- No signals, no changes: if the session had none, log a one-line "no changes" entry. Never
  invent a lesson to fill the log.
- Prefer a check over a sentence: when a rule was broken, ask first whether a hook or a
  `tooling/` check could have caught it.
- Keep assets terse; a rule cites its source instead of repeating the rationale.
- Never weaken a guardrail or the Definition of Done in a retro without the maintainers'
  agreement in an issue.
- No tool attribution in any edited file (see `create-commit`).
