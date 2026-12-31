"""Comparer les décisions et les délais du lot jumelé, sans transport."""
import csv
import hashlib
import json
from pathlib import Path

from score import BUDGET_MS, summarize
from trial import estimate

FRESH = Path(__file__).resolve().parent / "fresh"
SEAL = "b6e85320242b0740d6d36ab6f3c676f76c764efa856b1e1c8d30cda83ec0bfce"


def metrics(arm, labels):
    with (FRESH / (arm + ".csv")).open(encoding="utf8", newline="") as file:
        rows = list(csv.DictReader(file))
    counts, times = summarize(rows, labels)
    goals = {label["id"]: label["action"] for label in labels}
    useful, errors, questions = [], [], []
    replay = {"retained": [], "pending": [], "removed": []}
    for row in rows:
        key = int(row["id"])
        elapsed = sum(float(row[field] or 0) for field in ("generation_ms", "local_ms", "review_ms"))
        if arm != "p0":
            if row["checked"] == "review" and not row["semantic"]:
                replay["pending"].append(key)
            if row["semantic"] == "accept":
                verdict = "retained" if row["checked"] == "review" else "removed"
                replay[verdict].append(key)
        if row["semantic"] == "accept":
            if row["reader1"][0] != "1" or row["reader2"][0] != "1":
                errors.append(key)
            if (goals[key] == "rewrite" and row["reader1"] == row["reader2"] == "111"
                    and elapsed <= BUDGET_MS):
                useful.append(key)
        if (row["action"] == "clarify" and goals[key] == "clarify"
                and row["question1"] == row["question2"] == "111"):
            questions.append(key)
    if len(useful) != counts["useful_timely"]:
        raise ValueError("Résultat contradictoire.")
    usage = [sum(int(r[field]) for r in rows) for field in ("input_tokens", "output_tokens")]
    return dict(counts=counts, ms=times, useful_ids=useful, fidelity_flags=errors,
                offline=replay if arm != "p0" else None,
                helpful_questions=questions, tokens=usage, estimated_usd=round(estimate(arm == "standard", *usage), 8))


def report():
    raw = (FRESH / "labels.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != SEAL:
        raise ValueError("Attendus modifiés.")
    labels = json.loads(raw)
    return {arm: metrics(arm, labels) for arm in ("p0", "focus", "standard")}


if __name__ == "__main__":
    print(json.dumps(report(), ensure_ascii=False))
