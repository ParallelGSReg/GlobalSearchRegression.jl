#!/usr/bin/env python3
"""commit-msg hook: reject tool attribution in a commit message.

The commit author owns the change; no tool is credited in it (see the create-commit skill).
Only attribution patterns are matched, so a message that mentions `.claude/`, `CLAUDE.md`,
"cursor pagination" or a CSS cursor is fine; a `Co-Authored-By:` trailer naming an assistant, or
"Generated with Claude Code", is not. A "made with" line counts only when the tool's name follows
it with its capital letter.

CI runs the same check on every pull request (pr-text.yaml): on each commit message of the PR,
which is what a merge, a rebase or this repo's squash (built from the commit messages) puts on
master, and on the title and body, again whenever they are edited.

Usage (wired by pre-commit at the commit-msg stage, and by pr-text.yaml on pull requests):
    python3 tooling/check_commit_msg.py <commit-message-file>
    python3 tooling/check_commit_msg.py --all-lines <file>   # text that is not a git message

Stdlib only.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

TOOLS = (
    r"\b(claude|anthropic|cursor|copilot|chatgpt|openai|codex|gemini|bard|llm|aider|windsurf|codeium"
    r"|tabnine|devin-ai-integration)\b"
)
# Names as products write them: "Made with Cursor" credits a tool, "made with cursor pagination"
# does not.
PRODUCTS = (
    r"(Claude|Anthropic|Cursor|Copilot|ChatGPT|OpenAI|Codex|Gemini|Bard|LLM|Aider|Windsurf|Codeium|Tabnine)\b"
)

FORBIDDEN = [
    re.compile(rf"^\s*co-authored-by:.*{TOOLS}", re.IGNORECASE),
    re.compile(rf"^\s*signed-off-by:.*{TOOLS}", re.IGNORECASE),
    re.compile(
        r"(?i:\b(generated|made|created|written|assisted)\s+(with|by|using|via)\s+(an?\s+|the\s+)?)\[?"
        + PRODUCTS
    ),
    re.compile(r"noreply@(anthropic|openai|cursor|aider)\.", re.IGNORECASE),
    re.compile("\N{ROBOT FACE}"),
]


def offending_lines(text: str, *, skip_comments: bool = True) -> list[str]:
    """Lines that credit a tool. In a git message, git's own '#' comment lines are skipped; in a PR
    title and body ('--all-lines') a '#' starts a Markdown heading, which is checked."""
    return [
        line
        for line in text.splitlines()
        if not (skip_comments and line.startswith("#")) and any(p.search(line) for p in FORBIDDEN)
    ]


def main() -> int:
    args = sys.argv[1:]
    all_lines = args[:1] == ["--all-lines"]
    if all_lines:
        args = args[1:]
    if len(args) != 1:
        print(__doc__)
        return 2
    offenders = offending_lines(Path(args[0]).read_text(encoding="utf-8"), skip_comments=not all_lines)
    if not offenders:
        return 0
    print(
        "Commit rejected: remove the tool attribution from the message (see create-commit).", file=sys.stderr
    )
    for line in offenders:
        print(f"  {line}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
