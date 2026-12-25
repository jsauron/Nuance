"""Rejouer la comparaison L04h sur 24 brouillons fictifs, sans envoyer les étiquettes au banc."""
from collections import Counter, defaultdict
from pathlib import Path
import json
import re
import subprocess


def verify(value, core, text):
    # Require the literal nucleus in a single clause from this draft.
    if not value or not core or text.count(value) != 1 or core not in value:
        return None
    if re.search(r"[.!?…;\n]", value.strip().rstrip(".!?…;")):
        return None
    start = text.index(value)
    return range(start, start + len(value))


def linked(row, result):
    first = verify(result["intent"], row["will"], row["text"])
    second = verify(result["detail"], row["fact"], row["text"])
    return bool(first and second and (first.stop <= second.start or second.stop <= first.start))


def run():
    folder = Path(__file__).resolve().parent
    cases = json.loads((folder / "IntentHoldout.json").read_text(encoding="utf-8"))
    groups = defaultdict(list)
    texts = []
    for index, row in enumerate(cases, 1):
        text = row["text"]
        if row["id"] != f"H{index:02}" or not text or text.splitlines() != [text]:
            raise ValueError("Identifiant ou brouillon inattendu")
        if row["target"] == "R":
            if not all(row[k] and text.count(row[k]) == 1 for k in ("will", "fact")):
                raise ValueError(row["id"])
        elif row["will"] or row["fact"]:
            raise ValueError(row["id"])
        texts.append(text)
        groups[row["family"]].append(row["target"])
    if len(set(texts)) != 24 or len(groups) != 8 or any(sorted(v) != list("IPR") for v in groups.values()):
        raise ValueError("Huit triplets distincts attendus")
    process = subprocess.run([str(folder / "run-intent.sh")], input="\n".join(texts) + "\n",
                             encoding="utf-8", stdout=subprocess.PIPE, check=True)
    results = [json.loads(line) for line in process.stdout.splitlines()]
    if len(results) != len(cases):
        raise ValueError("Campagne incomplète")
    counts = Counter()
    proofs = 0
    for row, result in zip(cases, results):
        target = row["target"]
        for model in ("rules", "verdict"):
            allowed = ("alerter", "préserver") if model == "rules" else ("alerter", "préserver", "abstention")
            if result[model] not in allowed:
                raise ValueError(row["id"])
            counts[model, target, result[model]] += 1
        aligned = target == "R" and result["verdict"] == "alerter" and linked(row, result)
        proofs += int(aligned)
        print(row["id"], target, result["rules"], result["verdict"], "deux extraits" if aligned else "")
    for model in ("rules", "verdict"):
        for target in "RPI":
            print(model, target, "sur 8", "· alertes", counts[model, target, "alerter"],
                  "· préserver", counts[model, target, "préserver"],
                  "· abstentions", counts[model, target, "abstention"])
    print("Conflits signalés avec deux extraits alignés", proofs, "/ 8")


if __name__ == "__main__":
    run()
