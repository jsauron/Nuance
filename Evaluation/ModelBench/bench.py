"""Nuance Lab. No model call by default. Only anonymous metrics go to stdout."""
from collections import Counter, defaultdict
import json
import math
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
from tempfile import TemporaryDirectory

if __package__:
    from . import provider
else:
    import provider

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LABELS = "527fa5717457104fe67318b9570c42bc9bb44df5031115216f084c1e05a1278f"
SECOND = "8cd0dc051d48590c47711afe5a8c1351b4ca846811d0c3cf3c433b10a2aae83c"
ACTIONS = ("alert", "keep", "clarify")
MODES = ("local", "apple", "decision", "openai")
STATUS = ("ok", "unavailable", "invalid", "timeout", "error", "refusal")


def protocol():
    cases = json.loads(provider._read("inputs.json", provider._INPUTS))
    prompt = provider._read("instruction.txt", provider._INSTRUCTION).strip()
    labels = json.loads(provider._read("labels.json", LABELS))
    second = json.loads(provider._read("second.json", SECOND))
    for rows in (cases, labels, second):
        if [r["id"] for r in rows] != list(range(1, 49)):
            raise ValueError("Alignement du corpus.")
    if [r["action"] for r in labels] != [r["action"] for r in second]:
        raise ValueError("Annotation à arbitrer.")
    return cases, prompt, labels


def swift(args, data=b""):
    env = {k: v for k, v in os.environ.items() if k != "OPENAI_API_KEY"}
    return subprocess.run(args, cwd=ROOT, env=env, check=True, input=data, stdout=subprocess.PIPE).stdout


def compile_replay(directory):
    path = Path(directory) / "Replay"
    swift(["swiftc", "-O", "-D", "RULES_ONLY", *sorted((ROOT / "Core").glob("*.swift")),
           HERE / "Replay.swift", "-o", path])
    return path


def acquire(mode, cases, prompt, directory):
    if mode == "openai":
        return provider.run(prompt, cases)
    if mode == "local":
        return [dict(id=c["id"], status="unavailable", ms=0, action="", evidence="", advice="", rewrite="")
                for c in cases]
    if mode not in ("apple", "decision"):
        raise ValueError("Moteur inconnu.")
    path = Path(directory) / "AppleTrial"
    flags = ["-D", "DECISION_ONLY"] if mode == "decision" else []
    swift(["swiftc", "-O", "-parse-as-library", *flags, HERE / "AppleTrial.swift", "-o", path])
    return [json.loads(line) for line in swift([path]).splitlines()]


def replay(path, answers, mode):
    if mode not in MODES or [r["id"] for r in answers] != list(range(1, 49)):
        raise ValueError("Réponses manquantes ou décalées.")
    for row in answers:
        if (row["status"] not in STATUS or not math.isfinite(row["ms"]) or row["ms"] < 0
                or (row["status"] == "ok" and row["action"] not in ACTIONS)):
            raise ValueError("Réponse invalide.")
    rows = json.loads(swift([path], json.dumps(answers, allow_nan=False).encode()))
    if mode == "decision":  # No advice, no evidence. Never treat this as an admissible review.
        rows = [{k: r[k] for k in ("id", "status", "raw", "ms")} for r in rows]
    if mode == "openai":
        for row, answer in zip(rows, answers):
            row["http"] = answer.get("http", 0)
            for key in ("input_tokens", "output_tokens"):
                row[key] = answer[key]
    return rows


def timing(samples):
    if not samples:
        return None
    return dict(n=len(samples), median_ms=round(median(samples), 3),
                p95_ms=round(sorted(samples)[math.ceil(len(samples) * .95) - 1], 3),
                under150=sum(x < 150 for x in samples), under1500=sum(x < 1500 for x in samples),
                under2500=sum(x < 2500 for x in samples))


def score(cases, labels, rows, field):
    matrix = {action: Counter() for action in ACTIONS}
    pairs = defaultdict(list)
    by_family = defaultdict(dict)
    for case, label, row in zip(cases, labels, rows):
        actual = row[field]
        expected = label["action"]
        matrix[expected][actual] += 1
        by_family[label["family"]][expected] = actual
        if case["received"]:
            pairs[case["draft"]].append(actual == expected)
    return dict(correct=sum(matrix[a][a] for a in ACTIONS), matrix=matrix,
                pairs=sum(len(pair) == 2 and all(pair) for pair in pairs.values()), families=by_family)


def report(mode, rows):
    cases, _, labels = protocol()
    if mode not in MODES or [r["id"] for r in rows] != list(range(1, 49)):
        raise ValueError("Mesures non alignées.")
    result = {"mode": mode}
    if mode != "decision":
        result["rules"] = score(cases, labels, rows, "local")
        result["rules_ms"] = timing([r["localMs"] for r in rows])
        result["automatic_draft_only"] = {
            a: Counter(str(r["automatic"]) for c, label, r in zip(cases, labels, rows)
                       if not c["received"] and label["action"] == a) for a in ACTIONS}
        result["rules_rewrites"] = sum(r["localRewrite"] for r in rows)
        result["eligible"] = sum(r["consult"] for r in rows)
    if mode == "local":
        return result
    result["status"] = Counter(r["status"] for r in rows)
    if mode == "openai":
        result["model"] = provider.MODEL
        result["http"] = Counter(r["http"] for r in rows)
        result["reported_usd"] = round(sum(provider.cost_usd(r["input_tokens"], r["output_tokens"])
                                           for r in rows), 7)
    ok = [r for r in rows if r["status"] == "ok"]
    result["success_ms"] = timing([r["ms"] for r in ok])
    if not ok:
        return result
    result["raw"] = score(cases, labels, rows, "raw")
    if mode == "decision":
        return result
    result["grounded"] = sum(r["grounded"] for r in rows)
    result["checks"] = Counter(r["check"] for r in ok)
    result["rewrites"] = {k: [r["id"] for r in rows if r[k]] for k in
                          ("offered", "isolatedRewrite", "verifiedRewrite", "hybridRewrite")}
    result["routes"] = Counter(r["route"] for r in rows)
    result["hybrid"] = score(cases, labels, rows, "hybrid")
    result["hybrid_answers_ms"] = timing([r["hybridMs"] for r in rows if r["hybrid"] != "abstain"])
    result["rewritable"] = [label["id"] for label in labels if label["rewrite"]]
    return result


def main():
    args = sys.argv[1:]
    if args == ["--report"]:
        for mode in ("apple", "decision", "openai"):
            rows = json.loads((HERE / (mode + ".json")).read_bytes())
            print(json.dumps(report(mode, rows), ensure_ascii=False, sort_keys=True))
        return 0
    if args and args not in (["--apple"], ["--decision"], ["--openai"]):
        raise ValueError("Option inconnue.")
    mode = args[0][2:] if args else "local"
    cases, prompt, _ = protocol()
    with TemporaryDirectory() as directory:
        path = compile_replay(directory)
        rows = replay(path, acquire(mode, cases, prompt, directory), mode)
    print(json.dumps({"report": report(mode, rows), "measurements": rows}, ensure_ascii=False, sort_keys=True))
    return int(mode != "local" and any(r["status"] != "ok" for r in rows))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError, KeyError, subprocess.SubprocessError):
        sys.exit("Vérifier l’option, les empreintes et le compilateur. Mesure interrompue.")
