"""Offline checks using the public development cases only."""

from pathlib import Path
from tempfile import TemporaryDirectory
import json
import unittest

import check


class FidelityTests(unittest.TestCase):
    def setUp(self):
        self.inputs, self.labels = check.load(check.DEVELOPMENT)
        self.label = {row["role"]: row for row in self.labels}
        self.entry = {role: self.inputs[row["id"] - 1] for role, row in self.label.items()}

    def validate(self):
        check.validate(self.inputs, self.labels, {"credit"})

    def test_public_contract(self):
        self.inputs.reverse()
        self.validate()
        self.assertNotIn("credit", check.RESERVED)

    def test_reject_annotation_in_input(self):
        self.entry["allow"]["role"] = "allow"
        self.assertRaises(ValueError, self.validate)

    def test_duplicate_json_field(self):
        self.assertRaises(ValueError, json.loads, '{"id":1,"id":2}',
                          object_pairs_hook=check.distinct_keys)

    def test_missing_id(self):
        self.inputs.pop()
        self.assertRaises(ValueError, self.validate)

    def test_duplicate_label_id(self):
        self.labels[1]["id"] = self.labels[0]["id"]
        self.assertRaises(ValueError, self.validate)

    def test_bool_is_not_an_id(self):
        self.inputs[0]["id"] = True
        self.assertRaises(ValueError, self.validate)

    def test_duplicate_role(self):
        self.label["required"]["role"] = "optional"
        self.assertRaises(ValueError, self.validate)

    def test_non_literal_removal(self):
        self.entry["allow"]["candidate"] += " À demain."
        self.assertRaises(ValueError, self.validate)

    def test_cosmetic_change(self):
        entry = self.entry["allow"]
        self.label["allow"]["cut"] = "!!"
        entry["draft"] = entry["candidate"] + "!!"
        self.assertRaises(ValueError, self.validate)

    def test_identical_questions(self):
        question = self.entry["required"]["received"]
        self.entry["optional"]["received"] = question.upper().replace(" ?", "\u202f!")
        self.assertRaises(ValueError, self.validate)

    def test_changed_draft_in_pair(self):
        row = self.entry["optional"]
        for field in ("draft", "candidate"):
            row[field] = "Donc " + row[field]
        self.assertRaises(ValueError, self.validate)

    def test_duplicate_draft_across_roles(self):
        for field in ("draft", "candidate"):
            self.entry["unclear"][field] = self.entry["protect"][field].upper()
        self.label["unclear"]["cut"] = self.label["protect"]["cut"].upper()
        self.assertRaises(ValueError, self.validate)

    def test_known_text_collision(self):
        for field in ("draft", "candidate", "received"):
            value = self.entry["optional"][field].replace("è", "e").upper()
            reference = " " + check.normalized(value) + " "
            self.assertRaises(ValueError, check.check_overlap, self.inputs, reference)

    def test_wrong_fingerprint(self):
        with TemporaryDirectory() as temp:
            folder = Path(temp)
            for name in ("inputs.json", "labels.json"):
                path = folder / name
                path.write_text("[]", encoding="utf-8")
                path.chmod(0o600)
            with self.assertRaisesRegex(ValueError, "Empreinte"):
                check.load(folder, check.SEAL)

    def test_other_worktree_or_repository_is_not_a_reserve(self):
        for worktree in (True, False):
            with self.subTest(worktree=worktree), TemporaryDirectory() as temp:
                folder = Path(temp) / "private"
                folder.mkdir(mode=0o700)
                marker = folder.parent / ".git"
                if worktree:
                    marker.touch()
                else:
                    marker.mkdir()
                with self.assertRaisesRegex(ValueError, "hors du dépôt"):
                    check.load(folder, check.SEAL)

    def test_reject_repository_as_reserve(self):
        with self.assertRaisesRegex(ValueError, "hors du dépôt"):
            check.load(check.DEVELOPMENT, check.SEAL)
