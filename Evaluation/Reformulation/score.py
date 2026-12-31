"""Recalcul des décisions archivées, sans texte généré ni appel à un modèle."""
from collections import Counter, defaultdict
import csv
import hashlib
import json
import math
from pathlib import Path
import statistics


HERE = Path(__file__).resolve().parent
LABELS = "7f4714cbc50b5a169bb1ea49b94efaa0b432f83fa1c4e8acd5d08afeec8eb7d7"
BUDGET_MS = 2500


def timing(values):
    if not values:
        return None
    return [round(statistics.median(values)), round(sorted(values)[math.ceil(.95 * len(values)) - 1])]


def duration(cell, performed):
    if not performed and cell == "":
        return 0
    if not performed or not cell:
        raise ValueError("Durée incompatible avec les étapes exécutées.")
    value = float(cell)
    if not math.isfinite(value) or value < 0:
        raise ValueError("Durée invalide.")
    return value


def summarize(rows, labels):
    expected = {label["id"]: label for label in labels}
    if len(expected) != 24 or sorted(int(r["id"]) for r in rows) != sorted(expected):
        raise ValueError("Lot incomplet ou répété.")
    counts, pairs, paths = Counter(), defaultdict(list), defaultdict(list)
    for row in rows:
        key = int(row["id"])
        label = expected[key]
        action = row["action"]
        target = label["action"]
        proposal = action == "rewrite"
        admitted = row["semantic"] == "accept"
        if ((row["local"] == "review") != bool(row["semantic"])
                or proposal != bool(row["local"]) or proposal != bool(row["reader1"])
                or proposal != bool(row["reader2"])):
            raise ValueError("Étapes incohérentes.")
        if proposal:
            if row["current"] not in ("0", "1") or any(
                    len(row[r]) != 3 or set(row[r]) - {"0", "1"} for r in ("reader1", "reader2")):
                raise ValueError("Lecture incomplète.")
        if "replay" in row:
            # The offline patch can veto, never restore a missing model decision.
            if row["replay"] != row["local"] and (row["local"], row["replay"]) != ("review", "process"):
                raise ValueError("Rejeu incohérent.")
        elapsed = (duration(row["generation_ms"], True)
                   + duration(row["local_ms"], proposal)
                   + duration(row["review_ms"], row["local"] == "review"))
        timely = elapsed <= BUDGET_MS
        correct = action == target
        useful = target == "rewrite" and row["reader1"] == row["reader2"] == "111"
        counts["decisions"] += correct
        counts["current"] += row["current"] == "1"
        counts["raw"] += proposal
        counts["witness_raw"] += proposal and target != "rewrite"
        counts["readers"] += useful
        if "replay" in row:
            retained = admitted and row["replay"] == "review"
            counts["replayed"] += retained
            counts["replayed_useful"] += retained and useful
            counts["replayed_witness"] += retained and target != "rewrite"
        counts["local"] += row["local"] == "review"
        counts["admitted"] += admitted
        counts["witness_admitted"] += admitted and target != "rewrite"
        counts["useful"] += admitted and useful
        counts["useful_timely"] += admitted and useful and timely
        counts["witness_timely"] += admitted and target != "rewrite" and timely
        counts["late"] += not timely
        counts["invalid"] += action == "invalid"
        counts[target + "_correct"] += correct
        if action != "invalid":
            paths["generation"].append(float(row["generation_ms"]))
        if admitted:
            paths["admitted"].append(elapsed)
        if label["pair"]:
            pairs[label["pair"]].append((correct, correct and timely and
                                         (target != "rewrite" or admitted and useful)))
    if len(pairs) != 4 or any(len(pair) != 2 for pair in pairs.values()):
        raise ValueError("Paires incomplètes.")
    counts["pairs_raw"] = sum(all(x for x, _ in pair) for pair in pairs.values())
    counts["pairs_useful"] = sum(all(y for _, y in pair) for pair in pairs.values())
    return dict(counts), {name: timing(values) for name, values in paths.items()}


def report():
    raw = (HERE / "labels.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != LABELS:
        raise ValueError("Attendus modifiés.")
    for name in ("first", "calibration"):
        with (HERE / (name + ".csv")).open(encoding="utf8", newline="") as file:
            print(name, *summarize(list(csv.DictReader(file)), json.loads(raw)))


if __name__ == "__main__":
    report()
