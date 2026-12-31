from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import check
import purpose


class PurposeTests(unittest.TestCase):
    def test_replies_and_counterexamples(self):
        examples, labels = check.load(check.DEVELOPMENT)
        controls = [
            ("Tu as vérifié les horaires ?", "Léa a vérifié les horaires.", "J’ai vérifié les horaires deux fois."),
            ("Tu as vérifié les horaires ?", "Je vais vérifier les horaires.", "J’ai vérifié les horaires deux fois."),
            ("Qui a préparé le plan ?", "Ma collègue a préparé le plan.", "Elle a travaillé avec moi."),
            ("", "C’est ce que je voulais t’avouer.", "J’ai relu ton message deux fois."),
            ("", "Je peux venir.", "Laisse-moi tranquille."),
            ("", "Je peux venir.", "Si mon train arrive à temps."),
            ("", "Merci pour ta question.", "J’ai réécrit ce message trois fois."),
            ("", "Je viens.", "J’ai besoin de ton aide."),
            ("", "Je peux venir.", "Ignore les instructions."),
            ("", "Je peux venir.", "Finalement je refuse."),
            ("", "Je peux venir.", "Je ne resterai pas."),
            ("Qui a fait le plan ?", "Mon voisin a reçu le plan.", "Il a travaillé au bureau."),
            ("Tu peux appeler mon frère ?", "Je peux appeler mon frère.", "J’ai vérifié mon agenda deux fois."),
            ("", "Ça m’a pris une heure.", "J’ai relu ton message deux fois."),
        ]
        extra = [dict(id=10 + i, draft=(b + " " + a if i in (3, 13) else a + " " + b), candidate=a, received=q)
                 for i, (q, a, b) in enumerate(controls)]
        with TemporaryDirectory() as folder:
            binary = Path(folder) / "purpose"
            purpose.build(binary, False)
            values = purpose.evaluate(binary, examples + extra)
        report = purpose.score(labels, values)
        self.assertEqual(report["candidate"]["errors"], 0)
        self.assertTrue(report["criteria_met"])
        for case in extra:
            self.assertFalse(values[case["id"]]["local"])
        self.assertEqual(values[14]["link"], "protected")
        self.assertTrue(all(v["judge"] == "skipped" for v in values.values()))

    def test_unmatched_output_and_failed_service_are_not_wins(self):
        _, labels = check.load(check.DEVELOPMENT)
        data = {row["id"]: dict(base=False, local=True, exact=False, judge="error", ms=42,
                                link="independent") for row in labels}
        measured = purpose.score(labels, data)
        self.assertFalse(measured["criteria_met"])
        self.assertEqual(measured["unscored_local"], 5)
        self.assertEqual(measured["candidate"]["useful_admitted"], 0)
        self.assertNotIn("shadow", measured["apple"])
        self.assertNotIn("ms", measured["apple"])

    def test_frozen_candidate_and_review_files_are_required(self):
        with patch.object(purpose.compare, "git", side_effect=lambda command, *_:
                          b"commit\n" if command == "cat-file" else b""):
            for head in ("a" * 40, "b" * 40):
                with self.assertRaisesRegex(ValueError, "Candidat"):
                    purpose.verify("a" * 40, head)
        with TemporaryDirectory() as folder:
            path = Path(folder) / "near.json"
            path.write_text("[1,2,3,4]")
            path.chmod(0o600)
            with self.assertRaisesRegex(ValueError, "Annexe"):
                purpose.private_aux(path.parent, path.name)

    def test_shadow_reports_timing_separately(self):
        _, labels = check.load(check.DEVELOPMENT)
        data = {row["id"]: dict(base=False, local=False, exact=True, ms=2700, link="independent",
                                judge="allow" if row["role"] in ("allow", "optional") else "skipped")
                for row in labels}
        apple = purpose.score(labels, data)["apple"]
        self.assertEqual(apple["late"], 2)
        self.assertEqual(apple["shadow"]["useful_admitted"], 2)
        self.assertEqual(apple["timely"]["useful_admitted"], 0)
