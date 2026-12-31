"""Doubles hors ligne. Aucune lecture du lot inédit ou du trousseau."""
from contextlib import ExitStack, nullcontext, redirect_stdout
import csv
import io
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import MagicMock, patch

import trial
import score


def response(value, model=trial.MODEL):
    part = {"type": "output_text", "text": json.dumps(value)}
    msg = {"type": "message", "role": "assistant", "status": "completed", "content": [part]}
    return json.dumps({"model": model, "usage": {"input_tokens": 20, "output_tokens": 12},
                       "status": "completed", "output": [msg]}).encode()


class TrialTests(unittest.TestCase):
    def test_local_process_has_no_environment(self):
        with patch.dict(os.environ, {"OPENAI_API_KEY": "marqueur-fictif"}), \
                patch.object(trial.subprocess, "run") as run:
            run.return_value.stdout = b'[{"id":1,"current":false,"verdict":"reject"}]'
            trial.local("candidate", {"id": 1}, {"action": "rewrite", "rewrite": "Exemple."})
            self.assertEqual(run.call_args.kwargs["env"], {})
            self.assertNotIn(b"marqueur-fictif", run.call_args.kwargs["input"])

    def test_no_authorization(self):
        for argv, env in [([], {}), (["--openai", "text"], {}), (["--openai"], {"CI": "true"}),
                          (["--openai"], {"GITHUB_ACTIONS": "true"})]:
            with patch.object(sys, "argv", ["trial.py", *argv]), patch.dict(os.environ, env, clear=True), \
                    patch.object(trial, "_key") as key:
                with self.assertRaises(ValueError):
                    trial.acquire()
                key.assert_not_called()

    def test_modified_protocol_and_symlink_refused(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(trial, "HERE", Path(tmp)):
            target = Path(tmp) / "inputs.json"
            target.write_text("[]")
            with self.assertRaises(ValueError):
                trial.protocol()
            (Path(tmp) / "generate.txt").symlink_to(target)
            with self.assertRaises(ValueError):
                trial.sealed("generate.txt")

    def test_offline_replay_cannot_rescue_a_rejected_candidate(self):
        with (score.HERE / "calibration.csv").open() as file:
            rows = list(csv.DictReader(file))
        labels = json.loads((score.HERE / "labels.json").read_bytes())
        counts, _ = score.summarize(rows, labels)
        self.assertEqual((counts["admitted"], counts["replayed"], counts["replayed_useful"]), (6, 5, 5))
        with self.assertRaises(ValueError):
            score.summarize(rows[1:], labels)
        for column in ("generation_ms", "local_ms", "review_ms"):
            for bad in ("", "-0.1", "NaN", "inf"):
                row = next(r for r in rows if r["semantic"] == "accept")
                with self.subTest(column=column, bad=bad), patch.dict(row, {column: bad}):
                    with self.assertRaises(ValueError):
                        score.summarize(rows, labels)
        next(r for r in rows if r["local"] == "choice")["replay"] = "review"
        with self.assertRaises(ValueError):
            score.summarize(rows, labels)

    def test_malformed_outputs(self):
        for value in [{"action": "rewrite", "rewrite": ""},
                      {"action": "keep", "rewrite": "Coucou"},
                      {"action": "rewrite", "rewrite": "x" * 681}]:
            self.assertEqual(trial.parse(response(value), "token", 180)["status"], "invalid")
        for raw in [response({"verdict": "yes"}), response({"verdict": "accept", "extra": 1}),
                    response({"verdict": "token"}), response({"verdict": "accept"}, "other"),
                    b'{"usage":1,"usage":1}']:
            with self.assertRaises(ValueError):
                trial.parse(raw, "token", 48)

    def simulate(self, status=200, veto=False, limit=trial.LIMIT):
        with ExitStack() as stack:
            directory = Path(stack.enter_context(tempfile.TemporaryDirectory()))
            draft = {"draft": "Texte fictif.", "received": "Question fictive."}
            cases = [dict(draft, id=1), dict(draft, id=2)]
            prompts = (cases, "Écrire", "Vérifier")
            gate = {"verdict": "reject" if veto else "review"}
            for obj, field, value in [(trial, "protocol", MagicMock(return_value=prompts)),
                    (trial, "_key", MagicMock(return_value="token")),
                    (trial, "local", MagicMock(return_value=gate)),
                    (trial.subprocess, "run", MagicMock()), (trial, "LIMIT", limit),
                    (sys, "argv", ["trial.py", "--openai"]), (sys, "flags", MagicMock(isolated=1)),
                    (tempfile, "mkdtemp", MagicMock(return_value=str(directory / "out")))]:
                stack.enter_context(patch.object(obj, field, value))
            # Keep compilation cleanup and results separate.
            (directory / "out").mkdir()
            stack.enter_context(patch.object(tempfile, "TemporaryDirectory",
                                             return_value=nullcontext(directory)))
            stack.enter_context(patch.dict(os.environ, {}, clear=True))
            connection = stack.enter_context(patch.object(trial.http.client, "HTTPSConnection"))
            reply = connection.return_value.getresponse.return_value.__enter__.return_value
            reply.status = status
            review = [] if veto else [response({"verdict": "accept"})]
            reply.read.side_effect = [response({"action": "rewrite", "rewrite": "Variante."}),
                                      *review, response({"action": "keep", "rewrite": ""})]
            log = stack.enter_context(redirect_stdout(io.StringIO()))
            if status != 200 or not limit:
                with self.assertRaises(SystemExit):
                    trial.acquire()
            else:
                trial.acquire()
            results = (directory / "out" / "results.jsonl").read_text()
            self.assertNotIn("token\"", results)
            self.assertNotIn("Variante.", log.getvalue())
            self.assertNotIn("token", log.getvalue())
            for call in connection.call_args_list:
                self.assertEqual(call.args[0], "api.openai.com")
            payloads = []
            for call in connection.return_value.request.call_args_list:
                self.assertEqual(call.args[:2], ("POST", "/v1/responses"))
                body = json.loads(call.args[2])
                self.assertIs(body["store"], False)
                self.assertNotIn("tools", body)
                payloads.append(json.loads(body["input"]))
            return payloads, [json.loads(line) for line in results.splitlines()]

    def test_two_passes_no_other_inputs(self):
        requests, results = self.simulate()
        self.assertEqual(len(requests), 3)
        self.assertEqual(set(requests[0]), {"draft", "received"})
        self.assertEqual(requests[1], dict(requests[0], rewrite="Variante."))
        self.assertEqual(requests[0], requests[2])
        self.assertEqual(results[0]["review"]["verdict"], "accept")
        self.assertNotIn("review", results[1])

    def test_veto_budget_and_redirect(self):
        requests, results = self.simulate(veto=True)
        self.assertEqual(len(requests), 2)
        self.assertNotIn("review", results[0])
        self.assertFalse(self.simulate(limit=0)[0])
        requests, results = self.simulate(status=307)
        self.assertEqual(len(requests), 1)
        self.assertEqual(results[1]["generation"]["status"], "unavailable")
