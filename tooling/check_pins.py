#!/usr/bin/env python3
"""Fail when a version written in two files is not the same in both.

A hook, its CI counterpart and the docs that quote its command are bumped by different hands: Dependabot
moves the hook and leaves the rest behind, and then "passes locally" stops meaning "passes in CI".

- gitleaks: the hook of .pre-commit-config.yaml and the image of checks.yaml.
- pre-commit: the Makefile, and every `pre-commit@X.Y.Z` in the agent workspace.
- MegaLinter: the action of code-quality.yaml and the image `make megalinter` runs.
- The package: Project.toml is at least the newest version CHANGELOG.md describes.

Usage:
    python3 tooling/check_pins.py

Stdlib only.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION = r"v?(\d+\.\d+\.\d+)"


def versions(root: Path, files: list[str], pattern: str) -> dict[str, set[str]]:
    """The versions `pattern` finds in each file. A file where it finds none is an error, not a pass."""
    return {name: set(re.findall(pattern, (root / name).read_text(encoding="utf-8"))) for name in files}


def disagreement(tool: str, found: dict[str, set[str]]) -> list[str]:
    errors = [f"{name}: no version of {tool} found" for name, values in found.items() if not values]
    if len(set().union(*found.values())) > 1:
        where = "; ".join(f"{name} {', '.join(sorted(values))}" for name, values in found.items())
        errors.append(f"{tool} has more than one version: {where}")
    return errors


def check(root: Path) -> list[str]:
    hooks = ".pre-commit-config.yaml"
    errors = disagreement(
        "gitleaks",
        versions(root, [hooks], rf"gitleaks/gitleaks\s+rev: {VERSION}")
        | versions(root, [".github/workflows/checks.yaml"], rf"gitleaks:{VERSION}"),
    )
    quoted = [
        path.relative_to(root).as_posix()
        for path in sorted((root / ".agents").rglob("*"))
        if path.is_file() and "pre-commit@" in path.read_text(encoding="utf-8")
    ]
    errors += disagreement("pre-commit", versions(root, ["Makefile", *quoted], rf"pre-commit@{VERSION}"))
    errors += disagreement(
        "MegaLinter",
        versions(root, [".github/workflows/code-quality.yaml"], rf"oxsecurity/megalinter\S* # {VERSION}")
        | versions(root, ["Makefile"], rf"oxsecurity/megalinter\S*:{VERSION}"),
    )
    project = (root / "Project.toml").read_text(encoding="utf-8")
    current = re.search(rf'^version = "{VERSION}"', project, re.M)
    released = re.findall(rf"^## \[?{VERSION}", (root / "CHANGELOG.md").read_text(encoding="utf-8"), re.M)
    if not current:
        errors.append("Project.toml: no version found")
    elif any(order(v) > order(current[1]) for v in released):
        errors.append(f"CHANGELOG.md describes a version newer than Project.toml's {current[1]}")
    return errors


def order(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def main() -> int:
    errors = check(ROOT)
    if errors:
        print("\n".join(errors))
        return 1
    print("Pins OK: gitleaks, pre-commit, MegaLinter and the package version agree.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
