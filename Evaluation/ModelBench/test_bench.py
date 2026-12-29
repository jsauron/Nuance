"""Checks for alignment, abstention, evidence and reporting. No real model."""
from collections import Counter
import json
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

if __package__:
    from . import bench
else:
    import bench


class TestBench(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cases, cls.prompt, cls.labels = bench.protocol()
        work = TemporaryDirectory()
        cls.addClassCleanup(work.cleanup)
        cls.replay = bench.compile_replay(work.name)

    def test_paired_design(self):
        self.assertEqual(Counter(r["action"] for r in self.labels), dict(alert=16, clarify=16, keep=16))
        self.assertEqual(len({(r["family"], r["action"]) for r in self.labels}), 48)
        self.assertEqual(sum(r["rewrite"] for r in self.labels), 13)
        self.assertEqual(len({r["draft"] for r in self.cases}), 42)
        perfect = bench.score(self.cases, self.labels, self.labels, "action")
        self.assertEqual((perfect["correct"], perfect["pairs"]), (48, 6))
        self.assertEqual(len(bench.provider._prepare(self.prompt, self.cases)), 48)

    def test_unavailable_is_not_a_model_result(self):
        with patch.object(bench.provider, "_key", side_effect=AssertionError):
            answers = bench.acquire("local", self.cases, self.prompt, None)
            with self.assertRaises(ValueError):
                bench.replay(self.replay, answers[::-1], "apple")
            rows = bench.replay(self.replay, answers, "apple")
            result = bench.report("apple", rows)
            self.assertEqual(result["status"], {"unavailable": 48})
            self.assertNotIn("raw", result)
            self.assertNotIn("hybrid", result)

    def test_routes_and_redaction(self):
        answers = bench.acquire("local", self.cases, self.prompt, None)
        for row in answers:
            row.update(status="ok", ms=1.5, action="keep")
        answers[1].update(action="alert", ms=2500, evidence="Je partirais", advice="Garde ton choix de version.")
        answers[2].update(action="alert", evidence="EXTRAIT_FABRIQUÉ", advice="Garde tes propres mots.")
        answers[3].update(status="refusal", action="")
        answers[4].update(action="clarify", evidence="Je retiens", advice="Que veux-tu raconter ?")
        answers[5].update(rewrite="EXTRAIT_FABRIQUÉ")
        answers[6].update(action="clarify", advice="Garde tes mots.")
        answers[7].update(action="alert", evidence=self.cases[7]["draft"][:10],
                          advice="Relis ce passage avant de répondre.", rewrite="EXTRAIT_FABRIQUÉ")
        rows = bench.replay(self.replay, answers, "apple")
        self.assertEqual([r["route"] for r in rows[:5]], ["model", "late", "rejected", "refusal", "model"])
        self.assertEqual([r["hybrid"] for r in rows[:5]], ["keep"] + ["abstain"] * 3 + ["clarify"])
        self.assertEqual([r["check"] for r in rows[5:7]], ["extra", "question"])
        self.assertEqual(rows[7]["route"], "model")
        self.assertFalse(rows[7]["isolatedRewrite"])
        self.assertFalse(rows[7]["hybridRewrite"])
        report = bench.report("apple", rows)
        self.assertNotIn("EXTRAIT_FABRIQUÉ", json.dumps([report, rows], ensure_ascii=False))
        self.assertEqual(report["success_ms"]["n"], 47)
        self.assertEqual(report["success_ms"]["under2500"], 46)
        self.assertEqual(report["raw"]["matrix"]["clarify"]["abstain"], 1)
        short = bench.replay(self.replay, answers, "decision")
        self.assertNotIn("hybrid", bench.report("decision", short))

    def test_archived_replay(self):
        for mode in ("apple", "decision"):
            rows = json.loads((bench.HERE / (mode + ".json")).read_bytes())
            data = bench.report(mode, rows)
            self.assertEqual(sum(data["status"].values()), 48)
            self.assertTrue(all(not set(bench.provider._FIELDS).intersection(row) for row in rows))
            self.assertEqual(len(data["raw"]["families"]), 16)


if __name__ == "__main__":
    unittest.main()
