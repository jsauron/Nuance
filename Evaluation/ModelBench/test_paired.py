"""No network, secrets or model inference. Paired calculations only."""
import json
import unittest

if __package__:
    from . import bench, paired
else:
    import bench
    import paired


class PairedTests(unittest.TestCase):
    def setUp(self):
        self.apple = json.loads((bench.HERE / "apple.json").read_bytes())

    def test_reference(self):
        audit = paired.compare(self.apple, self.apple)
        for track in ("raw", "hybrid"):
            self.assertEqual(audit[track]["gains"], [])
            self.assertEqual(audit[track]["losses"], [])
        self.assertEqual(audit["raw"]["apple"]["hits"], 3)
        self.assertEqual(audit["raw"]["apple"]["context_correct"], 6)
        self.assertEqual(audit["raw"]["apple"]["draft_only_correct"], 11)
        self.assertEqual(audit["hybrid"]["apple"]["decisions"], 1)
        self.assertEqual(audit["hybrid"]["apple"]["selective_risk"], 1.0)
        self.assertIsNone(audit["rules"]["precision"])

    def test_abstention_is_not_a_success(self):
        other = [dict(r, hybrid="abstain") for r in self.apple]
        result = paired.compare(self.apple, other)["hybrid"]["openai"]
        self.assertEqual(result["decisions"], 0)
        self.assertIsNone(result["selective_risk"])
        self.assertIsNone(result["precision"])
        self.assertEqual(len(result["missed_including_abstentions"]), 16)

    def test_not_comparable(self):
        for candidate in (self.apple[::-1], self.apple[1:]):
            self.assertRaises(ValueError, paired.compare, self.apple, candidate)
        for change in ({"status": "unavailable"}, {"raw": "other"}, {"consult": False}):
            variant = [dict(self.apple[0], **change), *self.apple[1:]]
            self.assertRaises(ValueError, paired.compare, self.apple, variant)

    def test_new_measurements(self):
        other = json.loads((bench.HERE / "openai.json").read_bytes())
        self.assertTrue(all(r["http"] == 200 and r["input_tokens"] > 0 and
                            0 < r["output_tokens"] <= 240 for r in other))
        self.assertTrue(all(set(r) == set(self.apple[0]) | {"http", "input_tokens", "output_tokens"}
                            for r in other))
        categories = {
            "local": bench.ACTIONS, "raw": bench.ACTIONS, "hybrid": (*bench.ACTIONS, "abstain"),
            "route": ("model", "local", "rejected", "late"), "status": ("ok",),
            "check": ("extra", "question", "length", "quote", "advice", "context", "ok"),
        }
        for r in other:
            for k, value in r.items():
                if k in categories:
                    self.assertIn(value, categories[k])
                else:
                    self.assertIsInstance(value, (int, float, bool))
        audit = paired.compare(self.apple, other)
        for track in ("raw", "hybrid"):
            counts = audit[track]
            self.assertEqual(counts["openai"]["correct"] - counts["apple"]["correct"],
                             len(counts["gains"]) - len(counts["losses"]))
            self.assertEqual(counts["openai"]["correct"],
                             bench.report("openai", other)[track]["correct"])


if __name__ == "__main__":
    unittest.main()
