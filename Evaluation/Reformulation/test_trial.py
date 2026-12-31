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
import fresh_report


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

    def simulate(self, status=200, veto=False, limit=trial.LIMIT, paired=False):
        with ExitStack() as stack:
            directory = Path(stack.enter_context(tempfile.TemporaryDirectory()))
            draft = {"draft": "Texte fictif.", "received": "Question fictive."}
            cases = [dict(draft, id=1), dict(draft, id=2)]
            prompts = (cases, "Écrire", "Vérifier")
            gate = {"verdict": "reject" if veto else "review"}
            stack.enter_context(patch.object(trial, "sealed", side_effect=lambda name: name))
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
            if paired:
                reply.read.side_effect = [
                    response({"action": "keep", "rewrite": ""}),
                    response({"decision": {"rewrite": "Variante."}}),
                    response({"verdict": "accept"}),
                    response({"decision": {"question": "Quel choix souhaites-tu garder ?"}}),
                    response({"action": "pause", "rewrite": ""}),
                ]
            log = stack.enter_context(redirect_stdout(io.StringIO()))
            if status != 200 or not limit:
                with self.assertRaises(SystemExit):
                    trial.acquire()
            else:
                trial.acquire(paired=paired)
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

    def test_paired_transport_and_separate_question(self):
        payloads, rows = self.simulate(paired=True)
        self.assertEqual([(r["id"], r["arm"]) for r in rows],
                         [(1, "p0"), (1, "focus"), (2, "focus"), (2, "p0")])
        self.assertEqual(len(payloads), 5)
        self.assertEqual(payloads[0], payloads[1])
        self.assertEqual(payloads[2], dict(payloads[1], rewrite="Variante."))
        self.assertEqual(payloads[3], payloads[4])
        self.assertEqual(rows[1]["review"]["verdict"], "accept")
        self.assertEqual(rows[2]["generation"]["action"], "clarify")
        self.assertNotIn("local", rows[2])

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


class ComparisonTests(unittest.TestCase):
    def test_two_arms_are_balanced_and_inputs_are_identical(self):
        cases = [{"id": i, "draft": "Exemple " + str(i), "received": ""} for i in range(1, 25)]
        with patch.object(trial, "protocol", return_value=(cases, "fresh/generate.txt", "fresh/verify.txt")), \
                patch.object(trial, "sealed", side_effect=lambda name: name):
            jobs = trial.schedule(True)
        self.assertEqual(len(jobs), 48)
        for index in range(24):
            a, b = jobs[2 * index:2 * index + 2]
            self.assertEqual(a[0], b[0])
            self.assertEqual((a[1], b[1]), (bool(index % 2), not bool(index % 2)))
            for case, focus, generator, verifier in (a, b):
                self.assertEqual(("fresh/" if focus else "") + "verify.txt", verifier)
                body = json.loads(trial.payload(case, generator, focus=focus)[0])
                self.assertEqual(set(json.loads(body["input"])), {"draft", "received"})
                self.assertIs(body["store"], False)
                self.assertNotIn("tools", body)
                schema = body["text"]["format"]["schema"]
                self.assertEqual("decision" in schema["properties"], focus)
                self.assertEqual(body["model"], trial.MODEL)

    def test_separate_questions_and_rewrites(self):
        def decide(value):
            return trial.parse(response({"decision": value}), "token", 180, focus=True)
        question = decide({"question": "Tu préfères accepter ou maintenir ton refus ?"})
        self.assertEqual((question["action"], question["rewrite"]), ("clarify", ""))
        self.assertEqual(decide({"rewrite": "On s’appelle\u202f?"})["action"], "rewrite")
        for action in ("keep", "pause"):
            self.assertEqual(decide({"action": action})["action"], action)
        for bad in ({"question": "Un jour"}, {"question": "Oui ? Non ?"}, {"question": "?"}, {"question": "Oui ?", "rewrite": "Oui."},
                    {"action": "keep", "rewrite": "Oui."}, {"rewrite": "\n"}, {"rewrite": "x" * 681},
                    {"rewrite": "oui\u202enon"}, {"action": "rewrite"}, {"rewrite": ""}, {}):
            self.assertEqual(decide(bad)["status"], "invalid")
        with self.assertRaises(ValueError):
            decide({"question": "token ?"})
        check = trial.parse(response({"verdict": "context"}), "token", 48, focus=True)
        self.assertEqual(check["verdict"], "context")

    def test_fresh_corpus_must_be_sealed(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(trial, "HERE", Path(tmp)):
            (Path(tmp) / "fresh").mkdir()
            (Path(tmp) / "fresh" / "inputs.json").write_text("[]")
            with self.assertRaises(ValueError):
                trial.schedule(True)

    def test_model_and_cost_are_pinned(self):
        args = ({"draft": "Texte fictif.", "received": ""}, "Test")
        first, _ = trial.payload(*args, focus=True)
        second, _ = trial.payload(*args, focus=True, standard=True)
        self.assertEqual(dict(json.loads(first), model=trial.STANDARD), json.loads(second))
        reply = response({"decision": {"action": "pause"}}, model=trial.STANDARD)
        candidate = trial.parse(reply, "token", 180, focus=True, standard=True)
        self.assertEqual(candidate["action"], "pause")
        with self.assertRaises(ValueError):
            trial.parse(reply, "token", 180, focus=True)
        self.assertAlmostEqual(trial.estimate(True, 1000, 100), 0.004)

    def test_offline_replay_never_promotes_unverified_results(self):
        report = fresh_report.report()
        for arm in ("focus", "standard"):
            item = report[arm]
            replay = item["offline"]
            self.assertFalse(set(replay["retained"]) & set(replay["pending"]))
            self.assertFalse(set(replay["retained"]) & set(item["fidelity_flags"]))
            self.assertEqual(len(replay["retained"]) + len(replay["removed"]), item["counts"]["admitted"])
        self.assertEqual(report["standard"]["helpful_questions"], [4, 21])
        self.assertEqual(report["focus"]["offline"]["pending"], [8, 11])

    def test_focus_command_is_explicit(self):
        with patch.object(trial.subprocess, "run") as run:
            run.return_value.stdout = b'[{"id":1,"current":false,"verdict":"reject"}]'
            for focus in (False, True):
                trial.local("candidate", {"id": 1}, {"action": "rewrite", "rewrite": "Test."}, focus=focus)
                self.assertEqual(run.call_args.args[0], ["candidate", "--focus"] if focus else ["candidate"])
                self.assertEqual(run.call_args.kwargs["env"], {})
