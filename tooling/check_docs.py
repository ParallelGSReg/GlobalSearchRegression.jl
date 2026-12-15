#!/usr/bin/env python3
"""Fail when a Markdown link or the index of the ADRs stops matching the repo.

Every relative Markdown link (inline or reference-style) in the maintained docs must point at a
file or folder that exists, and a `#anchor` into a Markdown file must match one of its headings
(GitHub slugs). External URLs are not checked. Markdownlint does not catch either failure, and
the agent workspace, the guardrails and the refactoring plan cite each other by path and anchor.

The ADRs of docs/adr/ are named NNNN-<slug>.md with the title "# NNNN. ...", numbered from 0001 with
no gaps, listed in the index of docs/adr/README.md, and cite only earlier ADRs, except in their Status
line, which can name the one that replaced them.

The frozen archives (Reproducibility/, paper/) and skill templates full of <placeholders> are
skipped.

Usage:
    python3 tooling/check_docs.py

Stdlib only.
"""

from __future__ import annotations

import re
import sys
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADR_DIR = ROOT / "docs" / "adr"

SKIP_DIRS = {".git", "node_modules", ".venv", "build"}
# Frozen archives and templates: not maintained as links.
SKIP_PATHS = ("Reproducibility/", "paper/", "docs/build/")
SKIP_PARTS = {"templates"}

FENCE_RE = re.compile(r"^(```|~~~).*?^\1", re.M | re.S)
CODE_RE = re.compile(r"`[^`\n]*`")
COMMENT_RE = re.compile(r"<!--.*?-->", re.S)
INLINE_LINK_RE = re.compile(r"\]\(<?([^)\s>]+)>?(?:\s+\"[^\"]*\")?\)")
REF_LINK_RE = re.compile(r"^\s*\[[^\]]+\]:\s*<?(\S+?)>?(?:\s|$)", re.M)
EXTERNAL_RE = re.compile(r"^[a-z][a-z0-9+.-]*:", re.I)
HEADING_RE = re.compile(r"^#{1,6}\s+(.+?)\s*#*\s*$", re.M)
MD_LINK_TEXT_RE = re.compile(r"\[([^\]]*)\]\([^)]*\)")
ADR_FILE_RE = re.compile(r"^(\d{4})-[a-z0-9-]+\.md$")
# An ADR cited in prose ("ADR 0002", "ADRs 0001 and 0003") or by a link to its file.
ADR_PROSE_RE = re.compile(r"\bADRs?\s+\d{4}(?:(?:\s*,\s*|\s*,?\s+(?:and|or)\s+)\d{4})*")
ADR_LINK_RE = re.compile(r"[(/](\d{4})-[a-z0-9-]+\.md")


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def markdown_files() -> Iterator[Path]:
    for path in sorted(ROOT.rglob("*.md")):
        parts = path.relative_to(ROOT).parts
        if SKIP_DIRS.intersection(parts) or SKIP_PARTS.intersection(parts):
            continue
        if rel(path).startswith(SKIP_PATHS):
            continue
        yield path


def prose(text: str) -> str:
    """The text without fenced blocks, inline code and HTML comments: examples there are not links."""
    return CODE_RE.sub("", COMMENT_RE.sub("", FENCE_RE.sub("", text)))


def slug(heading: str) -> str:
    """GitHub's anchor for a heading: link text kept, punctuation dropped, spaces to hyphens."""
    text = MD_LINK_TEXT_RE.sub(r"\1", heading).replace("`", "").lower()
    return re.sub(r"[^\w\- ]", "", text).replace(" ", "-")


def anchors(path: Path) -> set[str]:
    seen: dict[str, int] = {}
    result = set()
    for heading in HEADING_RE.findall(FENCE_RE.sub("", path.read_text(encoding="utf-8"))):
        base = slug(heading)
        count = seen.get(base, 0)
        seen[base] = count + 1
        result.add(base if count == 0 else f"{base}-{count}")
    return result


def check_links() -> list[str]:
    errors = []
    for path in markdown_files():
        text = prose(path.read_text(encoding="utf-8"))
        targets = INLINE_LINK_RE.findall(text) + REF_LINK_RE.findall(text)
        for target in targets:
            if EXTERNAL_RE.match(target):
                continue
            clean, _, anchor = target.split("?", 1)[0].partition("#")
            dest = path.parent / clean if clean else path
            if not dest.exists():
                errors.append(f"{rel(path)}: broken link '{target}'")
            elif anchor and dest.suffix == ".md" and anchor not in anchors(dest):
                errors.append(f"{rel(path)}: no heading for anchor '{target}'")
    return errors


def check_adrs(folder: Path | None = None) -> list[str]:
    folder = folder or ADR_DIR
    errors = []
    index = (folder / "README.md").read_text(encoding="utf-8")
    numbers = []
    for path in sorted(folder.glob("*.md")):
        if path.name in {"README.md", "template.md"}:
            continue
        match = ADR_FILE_RE.match(path.name)
        if not match:
            errors.append(f"docs/adr/{path.name}: the name is not NNNN-<kebab-slug>.md")
            continue
        number = match[1]
        numbers.append(int(number))
        text = path.read_text(encoding="utf-8")
        if not text.startswith(f"# {number}. "):
            errors.append(f"docs/adr/{path.name}: the first line is not '# {number}. Title'")
        if f"]({path.name})" not in index:
            errors.append(f"docs/adr/README.md: {path.name} is not in the index")
        body = "\n".join(line for line in text.splitlines() if not line.startswith("**Status:**"))
        cited = set(ADR_LINK_RE.findall(body))
        for group in ADR_PROSE_RE.findall(body):
            cited.update(re.findall(r"\d{4}", group))
        for later in sorted(n for n in cited if int(n) > int(number)):
            errors.append(f"docs/adr/{path.name}: cites the later ADR {later}")
    if sorted(numbers) != list(range(1, len(numbers) + 1)):
        errors.append(f"docs/adr/: the numbers are not 1 to {len(numbers)} without gaps or repeats")
    return errors


def main() -> int:
    errors = check_links() + check_adrs()
    if errors:
        print("\n".join(errors))
        print(f"{len(errors)} docs error(s).")
        return 1
    print("Docs OK: relative links, anchors and the ADR index.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
