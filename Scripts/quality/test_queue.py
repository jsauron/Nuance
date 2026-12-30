"""Local fixtures. No network or credentials required."""
import importlib.util
import io
import json
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.parse import parse_qs

from pr import CHECK, FIELDS

# Avoid importing or replacing the standard library module named queue.
spec = importlib.util.spec_from_file_location("nuance_queue", Path(__file__).with_name("queue.py"))
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)

BASE, HEAD = "b" * 40, "c" * 40


def pull(n, **overrides):
    return dict(dict(number=n, baseRefOid=BASE, headRefOid=HEAD, headRefName=f"lot/{n}",
                     isDraft=False, mergeable="MERGEABLE", mergeStateStatus="CLEAN"), **overrides)


def run(n, **overrides):
    return dict(dict(name="Nuance validation", event="pull_request", id=100+n, head_sha=HEAD,
                     status="completed", conclusion="success", pull_requests=[{"number": n}],
                     created_at="2026-01-01T00:00:00Z"), **overrides)


class QueueTests(unittest.TestCase):
    def setUp(self):
        self.prs = [pull(7)]
        self.runs = {"lot/7": [run(7)], "lot/6": [run(6)]}
        self.jobs = [{"name": "validation", "id": 123, "conclusion": "success"}]
        self.log = "2026-01-01T00:00:00Z   DRAFT: false\r\n"
        self.body = "\n".join(f"- **{field}** {HEAD if field == 'Révision' else 'Preuve fournie'}"
                              for field in FIELDS) + "\n- [x] " + CHECK
        self.peer_body = self.body
        self.comparison = "ahead"
        fake = patch.object(guard, "gh", side_effect=self.read)
        fake.start()
        self.addCleanup(fake.stop)

    def read(self, *args):
        if args[:2] == ("pr", "list"):
            return json.dumps(self.prs)
        self.assertEqual(args[0], "api")
        path = args[-1]
        if path.endswith("pulls/6"):
            return json.dumps({"body": self.peer_body})
        if path.endswith("pulls/7"):
            return json.dumps({"body": self.body})
        if path.endswith("commits/main"):
            return json.dumps({"sha": BASE})
        if "/compare/" in path:
            return json.dumps({"status": self.comparison})
        if "/actions/workflows/atelier06.yml/runs?" in path:
            query = parse_qs(path.split("?")[1])
            self.assertEqual(query["head_sha"], [HEAD])
            return json.dumps({"workflow_runs": self.runs[query["branch"][0]]})
        if "/actions/runs/107/jobs?" in path or "/actions/runs/106/jobs?" in path:
            return json.dumps({"jobs": self.jobs})
        if path.endswith("/actions/jobs/123/logs"):
            return self.log
        self.fail(f"Unexpected gh invocation {args}")

    def test_draft_may_be_readied_but_never_merged(self):
        self.log = "DRAFT: true"
        self.prs = [pull(7, isDraft=True), pull(6, isDraft=True)]
        self.assertEqual(guard.preflight("ready", 7), HEAD)
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_ready_requires_this_drafts_latest_success(self):
        self.prs = [pull(7, isDraft=True)]
        self.assertRaises(guard.Wait, guard.preflight, "ready", 7)
        self.log = "DRAFT: true"
        for runs in ([], [run(7, status="queued")], [run(7, status="in_progress")],
                     [run(7, conclusion="failure"), run(7)], [run(7, head_sha=BASE)]):
            self.runs["lot/7"] = runs
            self.assertRaises(guard.Wait, guard.preflight, "ready", 7)
        self.runs["lot/7"] = [run(7)]
        self.jobs = []
        self.assertRaises(guard.Wait, guard.preflight, "ready", 7)

    def test_wait_for_active_validation_then_break_ties_by_number(self):
        self.prs.append(pull(6))
        self.runs["lot/6"] = [run(6, status="in_progress")]
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)
        self.log = "DRAFT: true"
        self.prs[0]["isDraft"] = True
        self.assertRaises(guard.Wait, guard.preflight, "ready", 7)
        self.log = "DRAFT: false"
        self.prs[0]["isDraft"] = False
        self.runs["lot/6"] = [run(6)]
        self.assertRaisesRegex(guard.Wait, "#6", guard.preflight, "merge", 7)
        self.runs["lot/6"] = [run(6, created_at="2026-01-02T00:00:00Z")]
        self.assertEqual(guard.preflight("merge", 7), HEAD)

    def test_no_run_or_no_review_cannot_reserve_the_slot(self):
        self.prs.append(pull(6))
        self.runs["lot/6"] = []
        self.assertEqual(guard.preflight("merge", 7), HEAD)
        self.runs["lot/6"] = [run(6)]
        self.peer_body = ""
        self.assertEqual(guard.preflight("merge", 7), HEAD)
        self.runs["lot/7"] = []
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_stale_or_failed_peers_do_not_block(self):
        self.prs += [pull(8, baseRefOid="old"), pull(9, mergeStateStatus="BEHIND"),
                     pull(10, mergeable="CONFLICTING"), pull(6)]
        self.runs["lot/6"] = [run(6, conclusion="failure")]
        self.assertEqual(guard.preflight("merge", 7), HEAD)

    def test_branch_must_be_current_and_clean(self):
        for change in (dict(baseRefOid="old"), dict(mergeStateStatus="BLOCKED"),
                       dict(mergeable="UNKNOWN"), dict(mergeStateStatus="BEHIND")):
            self.prs = [pull(7, **change)]
            self.assertRaises(guard.Wait, guard.preflight, "merge", 7)
        self.prs = [pull(7)]
        self.comparison = "diverged"
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_edited_record_invalidates_review(self):
        self.body = self.body.replace(HEAD, BASE)
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_only_latest_matching_run(self):
        for change in (dict(event="workflow_dispatch"), dict(head_sha="old"),
                       dict(pull_requests=[{"number": 8}]), dict(status="queued"),
                       dict(conclusion="failure"), dict(name="Other")):
            self.runs["lot/7"] = [run(7, **change), run(7)]
            self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_only_validation_job_with_explicit_ready_marker(self):
        for self.log in ("", "DRAFT: true", "DRAFT: false\nDRAFT: true", "NOT_DRAFT: false"):
            self.assertRaises(guard.Wait, guard.preflight, "merge", 7)
        self.log = "DRAFT: false"
        self.jobs[0]["conclusion"] = "skipped"
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)
        self.jobs = []
        self.assertRaises(guard.Wait, guard.preflight, "merge", 7)

    def test_unavailable_gh_does_not_leak_stderr(self):
        error = subprocess.CalledProcessError(1, ["gh"], stderr="do not expose")
        with patch.object(guard, "gh", side_effect=error), patch.object(sys, "argv", ["queue", "merge", "7"]), \
                patch.object(sys, "stderr", new_callable=io.StringIO) as log:
            self.assertEqual(guard.main(), 2)
            self.assertNotIn(error.stderr, log.getvalue())


if __name__ == "__main__":
    unittest.main()
