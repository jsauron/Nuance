import unittest
from pathlib import Path

from check import increases, compare_snapshots
from tempfile import TemporaryDirectory
from unittest.mock import patch
from pr import CHECK, FIELDS, missing


class RecordTests(unittest.TestCase):
    sha = "a" * 40

    def test_template_is_incomplete_until_filled(self):
        template = (Path(__file__).resolve().parents[2] / ".github/pull_request_template.md").read_text()
        self.assertEqual(missing(template, self.sha), [*FIELDS, CHECK])
        body = template.replace("[ ]", "[x]")
        for field in FIELDS:
            label = f"**{field}**"
            self.assertEqual(body.count(label), 1)
            body = body.replace(label, label + " " + (self.sha if field == "Révision" else "Preuve vérifiée"))
        self.assertEqual(missing(body, self.sha), [])
        self.assertEqual(missing(body, "b" * 40), ["Révision"])
        self.assertIn(CHECK, missing(body.replace("[x]", "[ ]"), self.sha))
        self.assertIn("Technique", missing(body + "\n- **Technique** Autre résultat", self.sha))
        self.assertIn("Revue indépendante", missing(body.replace("Preuve vérifiée", "Sans objet — test"), self.sha))

    def test_diagnostics_reused_only_for_identical_swift_trees(self):
        with TemporaryDirectory() as tmp, patch("check.diagnostics") as lint:
            before, after = Path(tmp) / "base", Path(tmp) / "current"
            for folder in (before, after):
                folder.mkdir()
                (folder / "A.swift").write_text("let x = 1")
            compare_snapshots(before, after)
            self.assertEqual(lint.call_count, 1)
            (after / "A.swift").write_text("let x = 2")
            compare_snapshots(before, after)
            self.assertEqual(lint.call_count, 3)
            (after / "A.swift").write_text("let x = 1")
            (after / "A.swift").rename(after / "B.swift")
            compare_snapshots(before, after)
            self.assertEqual(lint.call_count, 5)

    def test_legacy_debt_may_shrink_but_not_grow(self):
        rule = ("SwiftLint", "Example.swift", "cyclomatic_complexity")
        previous = {rule: [(15, 22), (11, 3)]}
        self.assertFalse(list(increases(previous, {rule: [(14, 24)]})))
        self.assertEqual(list(increases(previous, {rule: [(12, 8), (15, 24)]})), [(rule, 8)])
        self.assertEqual(list(increases({}, {rule: [(13, 10)]})), [(rule, 10)])
