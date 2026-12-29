#!/usr/bin/env python3
"""Prepare an audit and keep its record, so that each round follows up on the one before.

The auditors (.agents/skills/auditors) read and judge; what can be decided without judgement is here:
which profiles a change needs, what moved since the last round, which findings are new, the verdict.

The record of a pull request is one comment on it, updated on each round. After the first round a new
finding is kept only if a line changed since then causes it, or if it is high: the rest of the code was
already audited, and bringing up something else every time would never end.

Usage:
    python3 tooling/audit.py start <PR number | branch | main> [--full]
        Write the brief the auditors read, and print the arguments of the workflow.
    python3 tooling/audit.py finish <brief> <result> [--post]
        Join the result with the record, keep it in ~/.gsr-audit and print the report. --post also
        updates the comment of the PR. start takes the later of that copy and the comment.

Needs gh and git. Stdlib only.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
PROFILE_DIR = ".agents/skills/auditors/profiles"
MARKER = "<!-- audit-record "
MAINTAINERS = {"OWNER", "MEMBER", "COLLABORATOR"}
NOT_AUDITED = ("Reproducibility/", "paper/")
# A copy of every record, kept on this machine whether or not it was posted. Tests point it elsewhere.
STORE = Path(os.environ.get("GSR_AUDIT_STORE") or Path.home() / ".gsr-audit")

# One auditor per profile. The first round, the only one that reads everything, reads it twice.
ALL = [1, 2, 3]
FIRST_ROUND_PASSES = 2

Record = dict[str, Any]


def run(*command: str) -> str:
    return subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True).stdout  # noqa: S603


def gh(path: str) -> Any:
    """A GET of the API of this repo, every page of it."""
    pages = json.loads(run("gh", "api", "--paginate", "--slurp", f"repos/{{owner}}/{{repo}}/{path}"))
    return [item for page in pages for item in page] if isinstance(pages[0], list) else pages[0]


# --- what to audit -----------------------------------------------------------------------------------


def route(paths: list[str]) -> list[int]:
    """The profiles that the changed paths need."""
    profiles = {1} if paths else set()
    for path in paths:
        if path.startswith(NOT_AUDITED):
            continue
        if path.startswith(("src/", "test/", "benchmark/")):
            profiles |= {2}
        else:
            profiles |= {3}
    return sorted(profiles)


def hunks(diff: str) -> dict[str, list[list[int]]]:
    """The lines each file gains in a `git diff -U0`, as [first, last]. A deletion counts as its place."""
    found: dict[str, list[list[int]]] = {}
    path = ""
    for line in diff.splitlines():
        if line.startswith("+++ "):
            path = line[6:] if line.startswith("+++ b/") else ""
        elif path and (match := re.match(r"@@ -\S+ \+(\d+)(?:,(\d+))? @@", line)):
            first, count = int(match[1]), int(match[2] or 1)
            found.setdefault(path, []).append([first, first + max(count, 1) - 1])
    return found


# --- the record --------------------------------------------------------------------------------------


def read_record(comments: list[Record]) -> tuple[Record, int]:
    """The last record and the id of its comment. Only a maintainer's comment can be one."""
    for comment in reversed(comments):
        body = comment.get("body") or ""
        if comment.get("author_association") in MAINTAINERS and MARKER in body:
            text = body.split(MARKER, 1)[1].split(" -->", 1)[0]
            return json.loads(text), int(comment["id"])
    return {"round": 0, "head": "", "date": "", "items": [], "dismissed": []}, 0


def slug(target: str) -> str:
    return re.sub(r"[^A-Za-z0-9]+", "-", target).strip("-").lower()


def read_local(target: str) -> Record | None:
    path = STORE / f"{slug(target)}.json"
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else None


def save_local(target: str, record: Record) -> Path:
    STORE.mkdir(parents=True, exist_ok=True)
    path = STORE / f"{slug(target)}.json"
    path.write_text(json.dumps(record, ensure_ascii=False, indent=1), encoding="utf-8")
    return path


def newer(shared: Record, local: Record | None) -> Record:
    """The later of the record on the PR and the copy here: a round finished without --post is only here."""
    if local and (local["round"], local["date"]) > (shared["round"], shared["date"]):
        return local
    return shared


def write_record(record: Record) -> str:
    # "--" would close the HTML comment.
    text = json.dumps(record, ensure_ascii=False).replace("--", "\\u002d\\u002d")
    return f"{MARKER}{text} -->"


def touches(places: str, changed: dict[str, list[list[int]]]) -> bool:
    """Whether one of the `path:line` in `places` is a changed line, give or take three."""
    for path, first, last in re.findall(r"([\w./-]+):(\d+)(?:-(\d+))?", places):
        low, high = int(first) - 3, int(last or first) + 3
        if any(a <= high and b >= low for a, b in changed.get(path, [])):
            return True
    return False


def touched_files(places: str) -> set[str]:
    """The files named in `path:line` places."""
    return set(re.findall(r"([\w./-]+):\d+", places))


def merge(record: Record, brief: Record, result: Record) -> tuple[Record, list[str]]:
    """The record after this round, and what was left out of it with the reason."""
    items = [dict(item) for item in record["items"]]
    by_id = {item["id"]: item for item in items}
    number = brief["round"]
    left_out = []
    for update in result.get("followed") or []:
        item = by_id.get(update.get("id"))
        if item and update.get("status") in {"open", "fixed", "accepted"}:
            if item["status"] == "check" and update["status"] == "open" and not update.get("settled"):
                continue
            # A finding that was there before stays for an issue until the change fixes it.
            if item["status"] == "issue" and update["status"] == "open":
                continue
            item["status"] = update["status"]
            item["note"] = update.get("note") or ""
    next_id = 1 + max((int(item["id"][1:]) for item in items), default=0)
    known = {(item["where"].split(":")[0], item["title"].lower()) for item in items}
    dismissed = list(record["dismissed"])
    for finding in result.get("findings") or []:
        title, where = finding["title"], finding["where"]
        if finding["verdict"] == "refuted":
            dismissed.append({"title": title, "where": where, "reason": finding.get("reason") or ""})
            continue
        if finding["severity"] not in {"high", "medium"}:
            left_out.append(f"{title}: low")
            continue
        if finding.get("duplicate_of") in by_id or (where.split(":")[0], title.lower()) in known:
            left_out.append(f"{title}: already in the record")
            continue
        caused_here = touches(f"{where} {finding.get('cause') or ''}", brief["changed"])
        if number > 1 and not caused_here and finding["severity"] != "high":
            left_out.append(f"{title}: in code audited before, and not high")
            continue
        status = "check" if finding["verdict"] == "unsettled" else "open"
        if finding.get("pre_existing"):
            status = "issue"
        note = finding.get("how") or "" if status == "check" else ""
        if number > 1 and not caused_here:
            note = f"Missed in an earlier round. {note}".strip()
        items.append(
            {
                "id": f"A{next_id}",
                "round": number,
                "title": title,
                "where": where,
                "scenario": finding["scenario"],
                "severity": finding["severity"],
                "status": status,
                "note": note,
            }
        )
        next_id += 1
    complete = not result.get("missing")
    return {
        "round": number,
        # An incomplete round does not move the mark, so the next one covers the same change again.
        "head": brief["head"] if complete else record["head"],
        "date": brief["date"],
        "complete": complete,
        "items": items,
        "dismissed": dismissed,
    }, left_out


def verdict(record: Record, checks: str) -> str:
    statuses = {item["status"] for item in record["items"]}
    if not record["complete"]:
        return "Partly audited: run it again"
    if "open" in statuses:
        return "Fix before merging"
    if "check" in statuses:
        return "Settle the open checks first"
    if checks != "passed":
        return f"Nothing pending here; the checks of CI: {checks}"
    return "Ready to merge"


STATUS = {
    "open": "Pending",
    "check": "To check",
    "issue": "For an issue: it was there before this change",
    "fixed": "Fixed",
    "accepted": "Accepted",
}


def report(record: Record, checks: str) -> str:
    def cell(text: str) -> str:
        return " ".join(text.split()).replace("|", "\\|")

    order = list(STATUS)
    items = sorted(record["items"], key=lambda i: (order.index(i["status"]), i["severity"], int(i["id"][1:])))
    pending = [i for i in items if i["status"] in {"open", "check", "issue"}]
    closed = [i for i in items if i["status"] in {"fixed", "accepted"}]
    lines = [
        f"## Audit: {verdict(record, checks)}",
        "",
        f"Round {record['round']}, up to {record['head'][:7] or 'no commit yet'}. "
        f"{len(pending)} pending, {len(closed)} closed.",
        "",
    ]
    for item in pending:
        title, scenario, note = (" ".join(item[key].split()) for key in ("title", "scenario", "note"))
        status = STATUS[item["status"]].lower()
        lines.append(f"- **{item['id']}. {title}** ({item['severity']}, {status})")
        lines.append(f"  `{item['where']}`. {scenario} {note}".rstrip())
    if closed:
        lines += ["", "| Closed | | |", "|---|---|---|"]
        lines += [
            f"| {i['id']} | {cell(i['title'])} | {STATUS[i['status']]}. {cell(i['note'])} |" for i in closed
        ]
    lines += [
        "",
        "The next round follows up on these and looks only at what changes from here. To close one without"
        " a change, reply with its number and the reason.",
    ]
    return "\n".join(lines)


# --- the commands ------------------------------------------------------------------------------------


def state_of_checks(head: str) -> str:
    runs = gh(f"commits/{head}/check-runs")["check_runs"]
    if not runs:
        return "not run"
    if any(r["status"] != "completed" for r in runs):
        return "running"
    bad = [r["name"] for r in runs if r["conclusion"] not in {"success", "neutral", "skipped"}]
    return f"failed ({', '.join(bad)})" if bad else "passed"


def say(comment: Record) -> Record:
    return {
        "author": comment["user"]["login"],
        "maintainer": comment.get("author_association") in MAINTAINERS,
        "date": comment.get("updated_at") or comment.get("submitted_at") or "",
        "where": f"{comment['path']}:{comment.get('line') or comment.get('original_line')}"
        if comment.get("path")
        else "",
        "text": comment.get("body") or "",
    }


def start(target: str, full: bool) -> int:
    run("git", "fetch", "-q", "origin")
    brief: Record = {
        "target": target,
        "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "pr": 0,
        "comments": [],
        "checks": "not run",
    }
    record, comment_id = read_record([])
    if target.lstrip("#").isdigit():
        number = int(target.lstrip("#"))
        pull = gh(f"pulls/{number}")
        head, base = pull["head"]["sha"], f"origin/{pull['base']['ref']}"
        run("git", "fetch", "-q", "origin", f"pull/{number}/head")
        comments = gh(f"issues/{number}/comments")
        record, comment_id = read_record(comments)
        others = [c for c in comments if int(c["id"]) != comment_id]
        others += gh(f"pulls/{number}/comments") + gh(f"pulls/{number}/reviews")
        brief |= {
            "target": f"PR #{number}",
            "pr": number,
            "title": pull["title"],
            "body": pull["body"] or "",
            "comments": [say(c) for c in others if c.get("body")],
            "checks": state_of_checks(head),
        }
        origin = run("git", "merge-base", base, head).strip()
    elif target == "main":
        head = run("git", "rev-parse", "origin/main").strip()
        origin = ""
    else:
        head = run("git", "rev-parse", target).strip()
        origin = run("git", "merge-base", "origin/main", head).strip()
    record = newer(record, read_local(brief["target"]))

    since = origin
    if record["head"] and not full:
        ancestor = subprocess.run(  # noqa: S603
            ["git", "merge-base", "--is-ancestor", record["head"], head],  # noqa: S607
            cwd=ROOT,
            check=False,
            capture_output=True,
        )
        # After a rebase the old head is not an ancestor: the whole change is read again.
        since = record["head"] if ancestor.returncode == 0 else origin
    if origin:
        # What a merge of main brought is not part of the change.
        own = set(run("git", "diff", "--name-only", origin, head).split("\n"))
        changed = {p: h for p, h in hunks(run("git", "diff", "-U0", since, head)).items() if p in own}
    elif since:
        # main, after an earlier round: what moved since then.
        changed = hunks(run("git", "diff", "-U0", since, head))
    else:
        changed = {p: [[1, 10**6]] for p in run("git", "ls-tree", "-r", "--name-only", head).split()}
    changed = {p: h for p, h in changed.items() if not p.startswith(NOT_AUDITED)}

    round_number = record["round"] + 1
    new_comments = [c for c in brief["comments"] if c["date"] > record["date"]]
    # A finding for an issue is followed too when the change touches one of its files: it may fix it.
    touched = [
        i for i in record["items"] if i["status"] == "issue" and touched_files(i["where"]) & set(changed)
    ]
    follow = [i for i in record["items"] if i["status"] in {"open", "check"}] + touched
    profiles = (ALL if target == "main" else route(list(changed))) if changed else []
    files = {int(p.name[0]): f"{PROFILE_DIR}/{p.name}" for p in sorted((ROOT / PROFILE_DIR).glob("*.md"))}
    brief |= {
        "head": head,
        "base": origin,
        "since": since,
        "round": round_number,
        "diff": f"git diff {since} {head}" if since else f"none: every file of {head} is in scope",
        "read_a_file": f"git show {head}:PATH",
        "changed": changed,
        "record": record,
        "comment_id": comment_id,
    }
    # One stable folder per repo and target, outside the repo.
    folder = Path(tempfile.gettempdir()) / "gsr-audit"
    folder.mkdir(exist_ok=True)
    path = folder / f"{slug(brief['target'])}.json"
    path.write_text(json.dumps(brief, ensure_ascii=False, indent=1), encoding="utf-8")
    if round_number > 1 and not changed and not (new_comments and follow):
        print(report({"complete": True} | record, brief["checks"]))
        print("\nNothing changed since the last round: there is nothing to audit.")
        return 0
    arguments = {
        "brief": str(path),
        "target": brief["target"],
        "round": round_number,
        "follow": [i["id"] for i in follow],
        "auditors": [[files[p]] for p in profiles],
        "passes": FIRST_ROUND_PASSES if round_number == 1 else 1,
    }
    print(json.dumps(arguments, ensure_ascii=False))
    return 0


def find_result(value: Any) -> Record | None:
    """The result of the workflow, alone or inside what the tool that ran it wrote around it."""
    if isinstance(value, dict):
        if "findings" in value and "missing" in value:
            return value
        return next((r for v in value.values() if (r := find_result(v))), None)
    return None


def finish(brief_path: str, result_path: str, post: bool) -> int:
    brief = json.loads(Path(brief_path).read_text(encoding="utf-8"))
    result = find_result(json.loads(Path(result_path).read_text(encoding="utf-8")))
    if result is None:
        print(f"{result_path}: no audit result in it")
        return 1
    record, left_out = merge(brief["record"], brief, result)
    text = report(record, brief["checks"])
    print(text)
    print(f"\nRefuted: {len(record['dismissed']) - len(brief['record']['dismissed'])}. Left out:")
    print("\n".join(f"- {line}" for line in left_out) or "- nothing")
    print(f"\nKept here: {save_local(brief['target'], record)}")
    if post and brief["pr"]:
        body = Path(brief_path).with_suffix(".md")
        body.write_text(f"{text}\n\n{write_record(record)}\n", encoding="utf-8")
        comment = brief["comment_id"]
        where = f"issues/comments/{comment}" if comment else f"issues/{brief['pr']}/comments"
        method = "PATCH" if comment else "POST"
        path = f"repos/{{owner}}/{{repo}}/{where}"
        url = run("gh", "api", "-X", method, path, "-F", f"body=@{body}", "--jq", ".html_url")
        print(f"\nRecord: {url.strip()}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    one = commands.add_parser("start")
    one.add_argument("target")
    one.add_argument("--full", action="store_true", help="read the whole change again")
    two = commands.add_parser("finish")
    two.add_argument("brief")
    two.add_argument("result")
    two.add_argument("--post", action="store_true", help="write the record on the pull request")
    options = parser.parse_args()
    if options.command == "start":
        return start(options.target, options.full)
    return finish(options.brief, options.result, options.post)


if __name__ == "__main__":
    sys.exit(main())
