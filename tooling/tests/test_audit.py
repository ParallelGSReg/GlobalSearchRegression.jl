"""Tests of the audit's record: what a second round may bring up, and how it closes what is pending."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from tooling import audit, check_commit_msg  # noqa: E402

EMPTY: dict[str, Any] = {"round": 0, "head": "", "date": "", "items": [], "dismissed": []}


def finding(**fields: Any) -> dict[str, Any]:
    return {
        "title": "bic is wrong",
        "where": "src/core.jl:10",
        "cause": "",
        "scenario": "a search, then a wrong model",
        "severity": "medium",
        "verdict": "confirmed",
        "pre_existing": False,
    } | fields


def brief(number: int = 1, **fields: Any) -> dict[str, Any]:
    changed = {"src/core.jl": [[8, 12]], "README.md": [[1, 3]]}
    return {"round": number, "head": f"{number}" * 40, "date": "2026-01-01", "changed": changed} | fields


def result(*findings: dict[str, Any], **fields: Any) -> dict[str, Any]:
    return {"findings": list(findings), "followed": [], "missing": []} | fields


def statuses(record: dict[str, Any]) -> dict[str, str]:
    return {item["id"]: item["status"] for item in record["items"]}


class Rounds(unittest.TestCase):
    def setUp(self) -> None:
        self.first, _ = audit.merge(
            EMPTY, brief(), result(finding(), finding(title="cp", where="src/a.jl:5"))
        )

    def test_the_first_round_takes_every_finding(self) -> None:
        self.assertEqual(statuses(self.first), {"A1": "open", "A2": "open"})
        self.assertEqual(audit.verdict(self.first, "passed"), "Fix before merging")

    def test_a_later_round_drops_what_was_there_before(self) -> None:
        old = finding(title="something else", where="src/b.jl:90")
        record, left_out = audit.merge(self.first, brief(2), result(old))
        self.assertEqual(statuses(record), {"A1": "open", "A2": "open"})
        self.assertIn("audited before", left_out[0])

    def test_a_later_round_takes_what_the_change_causes_and_what_is_high(self) -> None:
        caused = finding(title="stale doc", where="docs/src/index.md:40", cause="README.md:2")
        high = finding(title="wrong se", where="src/b.jl:90", severity="high")
        record, _ = audit.merge(self.first, brief(2), result(caused, high))
        self.assertEqual(statuses(record), {"A1": "open", "A2": "open", "A3": "open", "A4": "open"})
        self.assertIn("Missed in an earlier round", record["items"][3]["note"])

    def test_the_same_finding_is_not_counted_twice(self) -> None:
        again = [finding(where="src/core.jl:11"), finding(title="reworded", duplicate_of="A1")]
        record, left_out = audit.merge(self.first, brief(2), result(*again))
        self.assertEqual(len(record["items"]), 2)
        self.assertEqual(len(left_out), 2)

    def test_pending_items_close_and_the_verdict_follows(self) -> None:
        followed = [
            {"id": "A1", "status": "fixed", "note": "abc1234"},
            {"id": "A2", "status": "accepted", "note": "a maintainer said so"},
            {"id": "A9", "status": "fixed", "note": "no such item"},
        ]
        record, _ = audit.merge(self.first, brief(2), result(followed=followed))
        self.assertEqual(statuses(record), {"A1": "fixed", "A2": "accepted"})
        self.assertEqual(audit.verdict(record, "passed"), "Ready to merge")
        self.assertIn("running", audit.verdict(record, "running"))

    def test_a_finding_for_an_issue_closes_when_fixed_and_otherwise_stays_for_an_issue(self) -> None:
        old = finding(pre_existing=True), finding(title="cp", pre_existing=True)
        first, _ = audit.merge(EMPTY, brief(), result(*old))
        followed = [
            {"id": "A1", "status": "fixed", "note": "abc1234"},
            {"id": "A2", "status": "open", "note": ""},
        ]
        record, _ = audit.merge(first, brief(2), result(followed=followed))
        self.assertEqual(statuses(record), {"A1": "fixed", "A2": "issue"})
        self.assertEqual(audit.verdict(record, "passed"), "Ready to merge")
        places = "src/a.jl:5; src/b.jl:7-9, README.md:3"
        self.assertEqual(audit.touched_files(places), {"src/a.jl", "src/b.jl", "README.md"})

    def test_an_incomplete_round_is_never_clean_and_does_not_move_the_mark(self) -> None:
        record, _ = audit.merge(EMPTY, brief(), result(missing=["2-numbers-and-data"]))
        self.assertIn("Partly audited", audit.verdict(record, "passed"))
        self.assertEqual(record["head"], "")

    def test_refuted_low_old_and_unsettled_findings(self) -> None:
        record, left_out = audit.merge(
            EMPTY,
            brief(),
            result(
                finding(title="a", verdict="refuted", reason="no"),
                finding(title="b", severity="low"),
                finding(title="c", pre_existing=True, severity="high"),
                finding(title="d", verdict="unsettled", how="run Stata"),
            ),
        )
        self.assertEqual([d["title"] for d in record["dismissed"]], ["a"])
        self.assertEqual(left_out, ["b: low"])
        self.assertEqual(statuses(record), {"A1": "issue", "A2": "check"})
        self.assertEqual(audit.verdict(record, "passed"), "Settle the open checks first")


class Comment(unittest.TestCase):
    def comment(self, body: str, association: str = "MEMBER") -> dict[str, Any]:
        return {"id": 7, "body": body, "author_association": association}

    def test_the_record_survives_the_comment(self) -> None:
        record, _ = audit.merge(EMPTY, brief(), result(finding(title="a --> b -- c")))
        body = f"{audit.report(record, 'passed')}\n\n{audit.write_record(record)}"
        self.assertEqual(audit.read_record([self.comment(body)]), (record, 7))
        self.assertEqual(check_commit_msg.offending_lines(body, skip_comments=False), [])

    def test_a_stranger_cannot_write_the_record(self) -> None:
        body = audit.write_record(EMPTY | {"round": 3})
        self.assertEqual(audit.read_record([self.comment(body, "NONE")])[0]["round"], 0)


class LocalCopy(unittest.TestCase):
    def test_a_round_not_posted_is_kept_here_and_wins_over_an_older_comment(self) -> None:
        shared = EMPTY | {"round": 2, "date": "2026-12-20T10:00:00Z"}
        later = EMPTY | {"round": 3, "date": "2026-12-21T10:00:00Z"}
        with tempfile.TemporaryDirectory() as folder:
            store, audit.STORE = audit.STORE, Path(folder)
            try:
                self.assertIsNone(audit.read_local("PR #14"))
                audit.save_local("PR #14", later)
                self.assertEqual(audit.read_local("PR #14"), later)
                self.assertEqual(audit.newer(shared, audit.read_local("PR #14")), later)
                self.assertEqual(audit.newer(later | {"items": [1]}, later)["items"], [1])
                self.assertEqual(audit.newer(shared, None), shared)
            finally:
                audit.STORE = store


class Routing(unittest.TestCase):
    def test_each_path_gets_its_profiles(self) -> None:
        self.assertEqual(audit.route(["README.md"]), [1, 3])
        self.assertEqual(audit.route(["src/utils.jl"]), [1, 2])
        self.assertEqual(audit.route(["test/estimators/vce.jl", "tooling/audit.py"]), [1, 2, 3])
        self.assertEqual(audit.route(["paper/x.tex"]), [1])
        self.assertEqual(audit.route([]), [])

    def test_every_profile_has_a_file(self) -> None:
        files = sorted(int(p.name[0]) for p in (ROOT / audit.PROFILE_DIR).glob("*.md"))
        self.assertEqual(files, audit.ALL)

    def test_hunks_are_the_lines_of_the_new_file(self) -> None:
        diff = "+++ b/x.jl\n@@ -1,2 +1,3 @@\n+a\n@@ -9,4 +10,0 @@\n-b\n+++ /dev/null\n@@ -1 +0,0 @@\n"
        self.assertEqual(audit.hunks(diff), {"x.jl": [[1, 3], [10, 10]]})


if __name__ == "__main__":
    unittest.main()
