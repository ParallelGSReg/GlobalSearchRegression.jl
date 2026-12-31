---
name: grilling
description: Interview the user in rounds of numbered questions, each with a recommended answer, to stress-test a plan, a design, an ADR or an RFC before anything is built. The agent looks up the facts and the user makes the decisions. Nothing is done until the user confirms the shared understanding. Use when the user asks to be grilled, interviewed or challenged on a plan, a design, an ADR or an RFC, or to put one to the test; not for a plain request to implement something.
---

# Grilling

Adapted from
[`grilling`](https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md)
by Matt Pocock, under the MIT License ([`LICENSE`](LICENSE)).

Interview the user until you both understand the plan the same way. Map it as a **decision tree**:
each decision branches into the decisions that hang off it.

## Rounds

The **frontier** is every decision whose prerequisites are settled: what you can ask now without
guessing at answers you have not heard yet. Ask the whole frontier in one round, then wait for the
answers.

```text
**Q1. <title>.** <the question, with the options when there are several>

Recommended: <your answer>
```

Word each question so that "yes" accepts your recommendation. A question that depends on another one
still open in this round goes to a later round. The answers move the frontier: compute it again and
ask the next round.

Ask in the user's language, short and plain. Size it to the topic: for something small, one round is
enough.

## Facts are yours, decisions are theirs

- Never ask the user what you can look up. Read the code, the [ADRs](../../../docs/adr/README.md),
  [`docs/`](../../../docs/), the [glossary](../../context/domain-glossary.md) and the GitHub issues,
  read-only. Use a subagent only when the search is broad.
- Put each decision to the user, and wait for the answer.
- When an answer contradicts an ADR, the code or an earlier answer, say so, with the source.
- Question the plan itself too: when there is a simpler option, or no need to do it at all, say so.

## Closing

The interview ends when the frontier is empty: every branch visited, every fact looked up, nothing
assumed in silence. Close with a summary: the decisions, what was discarded and why, and what was left
out. Act on nothing until the user confirms it. Then offer, when it fits, an ADR from
[the template](../../../docs/adr/template.md) or an issue with [`write-issue`](../write-issue/SKILL.md),
and create neither unless the user asks.
