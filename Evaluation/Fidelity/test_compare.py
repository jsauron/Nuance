"""Offline Swift integration on public controls and paired scoring on synthetic decisions."""
from argparse import Namespace
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import check
import compare


class SwiftTests(unittest.TestCase):
    def test_public_pilot(self):
        with TemporaryDirectory() as work:
            result = subprocess.run([sys.executable, "-B", str(check.HERE / "compare.py")],
                                    cwd=work, capture_output=True, timeout=480)
        self.assertEqual(result.returncode, 0, "Échec du banc public")
        metadata, output = map(json.loads, result.stdout.splitlines())
        self.assertEqual(metadata["engine"], "RULES_ONLY")
        self.assertIsNone(metadata["seal"])
        report = output["development"]
        self.assertEqual(report["totals"]["cases"], 5)
        for engine in ("base", "candidate"):
            self.assertEqual(report[engine]["meaning_losses"], 0)
            self.assertEqual(report[engine]["unclear_admitted"], 0)
        self.assertEqual(report["candidate"]["useful_admitted"], 2)
        self.assertEqual(report["candidate"]["pairs_solved"], 1)

    def test_candidate_checks(self):
        with TemporaryDirectory() as work:
            binary = Path(work).resolve() / "checks"
            sources = sorted(check.ROOT.glob("Core/*.swift"))
            build = subprocess.run(["swiftc", "-D", "RULES_ONLY", *sources,
                                    check.HERE / "DetailCandidate.swift", check.HERE / "CandidateChecks.swift",
                                    "-o", binary], cwd=work, capture_output=True, timeout=180)
            self.assertEqual(build.returncode, 0, "Échec de compilation des contrôles fictifs")
            result = subprocess.run([binary], cwd=work, env={}, capture_output=True, timeout=60)
            self.assertEqual(result.returncode, 0, "Échec des contrôles fictifs du candidat")


class CompareTests(unittest.TestCase):
    def setUp(self):
        self.inputs, self.labels = check.load(check.DEVELOPMENT)
        self.ids = {row["role"]: row["id"] for row in self.labels}

    @patch("compare.subprocess.check_output")
    def test_matching_by_id_with_identical_unlabelled_input(self, run):
        self.inputs.reverse()
        useful = {self.ids["allow"], self.ids["optional"]}
        run.side_effect = [json.dumps([False] * 5),
                           json.dumps([row["id"] in useful for row in self.inputs])]
        base, candidate = compare.collect(Path("."), self.inputs)
        self.assertEqual((base, candidate), (set(), useful))
        first, second = run.call_args_list
        self.assertEqual(first.kwargs["input"], second.kwargs["input"])
        for item, row in zip(json.loads(first.kwargs["input"]), self.inputs):
            self.assertEqual(item, {k: row[k] for k in ("candidate", "draft", "received")})
        result = compare.compare(self.labels, base, candidate)
        self.assertIsNone(result["base"]["precision"])
        self.assertEqual(result["base"]["useful_blocked"], 2)
        self.assertEqual(result["candidate"]["errors"], 0)
        self.assertEqual(result["correct_decisions"], {"gains": 2, "losses": 0})
        self.assertEqual(result["pairs"], {"gains": 1, "losses": 0})
        self.assertTrue(result["criteria_met"])
        report = json.dumps(result, ensure_ascii=False)
        for value in ('"id"', '"family"', "credit", self.inputs[0]["draft"], self.labels[0]["cut"]):
            self.assertNotIn(value, report)

    @patch("compare.subprocess.check_output")
    def test_invalid_responses_and_process_failures_never_score_or_echo(self, run):
        for bad in ("[false]", "[0,0,0,0,0]", "[null,true,true,true,true]", '{"secret":1}',
                    "secret", subprocess.TimeoutExpired("secret", 1), subprocess.CalledProcessError(1, "secret")):
            with self.subTest(bad=type(bad)), self.assertRaises(SystemExit) as error:
                run.side_effect = [json.dumps([False] * 5), bad]
                compare.collect(Path("."), self.inputs)
            self.assertIn("candidate", str(error.exception))
            self.assertNotIn("secret", str(error.exception))

    def test_net_gain_does_not_cancel_a_lost_useful_case_or_pair(self):
        extra = [dict(row, family="second", id=row["id"] + 5) for row in self.labels]
        original = {self.ids["optional"]}
        replacement = {self.ids["allow"], self.ids["optional"] + 5}
        result = compare.compare(self.labels + extra, original, replacement)
        self.assertEqual(result["useful"], {"gains": 2, "losses": 1})
        self.assertEqual(result["pairs"], {"gains": 1, "losses": 1})
        self.assertFalse(result["criteria_met"])

    def test_harm_uncertainty_and_no_progress_all_block(self):
        self.assertFalse(compare.compare(self.labels, set(), set())["criteria_met"])
        useful = {self.ids["allow"], self.ids["optional"]}
        for role in ("required", "protect", "unclear"):
            with self.subTest(role=role):
                bad = useful | {self.ids[role]}
                result = compare.compare(self.labels, set(), bad)
                metric = "unclear_admitted" if role == "unclear" else "meaning_losses"
                self.assertEqual(result["candidate"][metric], 1)
                self.assertEqual(result["candidate"]["pairs_solved"], int(role != "required"))
                self.assertEqual(result["candidate"]["precision"], 2 / 3)
                self.assertEqual(result["correct_decisions"], {"gains": 2, "losses": 1})
                self.assertFalse(result["criteria_met"])

    def test_public_errors_prevent_opening_sealed_set(self):
        argv = ["compare.py", "--reserved", "unused", "--seal", check.SEAL]
        for admitted in (set(), {self.ids["allow"]}):
            public = compare.compare(self.labels, set(), admitted)
            with self.subTest(errors=public["candidate"]["errors"]), patch.object(sys, "argv", argv), \
                    patch("compare.revisions", return_value=("a" * 40, "b" * 40)), \
                    patch("compare.build"), patch("builtins.print"), \
                    patch("compare.measure", return_value=public) as measure:
                self.assertRaisesRegex(SystemExit, "témoins publics", compare.main)
                measure.assert_called_once()
                self.assertEqual(measure.call_args.args[1], check.DEVELOPMENT)

    @patch("compare.git")
    def test_freeze_requires_two_full_revisions_and_matching_seal(self, git):
        for base, candidate, seal in ((None, None, check.SEAL), ("a" * 40, "b" * 40, "incorrect"),
                                      ("a" * 7, "b" * 40, check.SEAL)):
            args = Namespace(base=base, candidate=candidate, seal=seal, reserved=Path("unused"))
            self.assertRaises(ValueError, compare.revisions, args)
        git.assert_not_called()

    @patch("compare.git")
    def test_different_core_trees_invalidate_comparison(self, git):
        args = Namespace(base="a" * 40, candidate="b" * 40, seal=None, reserved=None)
        git.side_effect = [b"commit\n", b"commit\n", b"", b"", b"tree-a", b"tree-b"]
        self.assertRaisesRegex(ValueError, "Références différentes", compare.revisions, args)
        self.assertEqual(git.call_args.args, ("rev-parse", f"{args.candidate}:Core"))
