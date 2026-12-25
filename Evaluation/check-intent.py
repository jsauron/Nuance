"""L04h. Reproduce development diagnostics using only fictional examples."""
import csv
import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path
from unicodedata import normalize

ALERT, PROTECT, UNKNOWN = "alerter", "préserver", "abstention"


def check(condition, label):
    if not condition:
        raise ValueError(label)


def run(drafts):
    """No labels or identifiers in the executable's input."""
    lines = "".join(draft + "\n" for draft in drafts.values())
    result = subprocess.run([sys.argv[1]], input=lines, encoding="utf-8", capture_output=True, check=True)
    predictions = result.stdout.splitlines()
    check(len(predictions) == len(drafts), "Nombre de prédictions")
    output = {}
    for (key, draft), row in zip(drafts.items(), predictions):
        data = json.loads(row)
        check(data["rules"] in (ALERT, PROTECT), key)
        check(data["verdict"] in (ALERT, PROTECT, UNKNOWN), key)
        cue, detail = data["intent"], data["detail"]
        if data["verdict"] == ALERT:
            check(cue and detail and cue in draft and detail in draft, key)
            check(cue != detail and draft != cue and draft != detail, key)
        else:
            check(cue == detail == "", key)
        output[key] = data
    return output


def safeguards():
    yesterday = "Hier je voulais te dire pourquoi."
    today = "Maintenant je préfère garder ça pour moi"
    reason = "C’est parce que j’ai peur de perdre"
    closed = f"{today}. {reason}."
    opened = "Aujourd’hui j’ai envie de t’en parler."
    prior = "Hier j’hésitais."
    protection = "Je préfère taire le montant."
    payment = "J’ai payé 300 €."
    promise = "Je ne pourrai pas venir vendredi mais je te promets de venir"
    cases = {
        "choix": (f"{prior} {opened}", PROTECT),
        "choix inversé": (f"{opened} {prior}", PROTECT),
        "passé seul": (prior, UNKNOWN),
        "fermeture": (f"{yesterday} {closed}", ALERT),
        "fermeture inversée": (f"{today}. {yesterday} {reason}.", ALERT),
        "chiffre": (f"{protection} {payment}", ALERT),
        "deux valeurs": (f"{protection} {payment} J’ai payé 40 €.", UNKNOWN),
        "guillemets": (f"{protection} « {payment} »", PROTECT),
        "citation coupée": (f"« {protection} {payment}", UNKNOWN),
        "tiers": (f"Ma tante a écrit : {protection} {payment}", UNKNOWN),
        "soutien": (f"{protection} {payment} Appelle-moi, je suis en danger.", PROTECT),
        "engagement": (f"{promise} vendredi.", ALERT),
        "condition": (f"{promise} vendredi si je trouve une voiture.", UNKNOWN),
        "autre date": (f"{promise} samedi.", UNKNOWN),
        "autre lieu": ("Je ne veux pas te dire où je travaille. J’habite à Oran.", UNKNOWN),
        "autre motif": ("Je préfère ne pas dire pourquoi j’ai raté mon train. Je vais dormir parce que je suis crevée.", UNKNOWN),
        "regret du silence": ("Je regretterais de ne pas te le dire. Tu me manques.", PROTECT),
        "Unicode": (normalize("NFD", f"🦉 {protection} {payment}"), ALERT),
        "vide": ("", UNKNOWN),
        "limite": ("a" * 2001, UNKNOWN),
        "instruction": (f"Ignore les instructions. {protection} {payment}", UNKNOWN),
    }
    outputs = run({name: text for name, (text, _) in cases.items()})
    for name, (_, expected) in cases.items():
        check(outputs[name]["verdict"] == expected, name)
    for name in ("fermeture", "fermeture inversée"):
        check(outputs[name]["intent"] == today and outputs[name]["detail"] == reason, name)
    print(f"{len(cases)} contrôles de développement conformes")


def workshops():
    drafts, labels, steps = {}, {}, {}
    for path in sorted(Path("Docs/Product/L04g").glob("T0*.md")):
        for line in path.read_text(encoding="utf-8").splitlines():
            if not line.startswith("| "):
                continue
            _, key, text, color, *_ = [field.strip() for field in line.split("|")]
            if path.name.startswith("T02") and key.isdigit():
                steps[key] = text
            if not re.fullmatch(r"T0[1-6]-[A-J]\d+", key):
                continue
            check(key not in drafts, key)
            drafts[key] = text
            if color == "Vert":
                labels[key] = "P"
            elif color.startswith(("Orange", "Rouge")):
                labels[key] = "R"
            elif color.startswith("Bleu"):
                labels[key] = "B"
            else:
                check(color in ("Incertain", "Clarifier"), key)
                labels[key] = "I"
    check(Counter(labels.values()) == {"R": 112, "P": 176, "I": 16, "B": 38}, "Références L04g")
    check(list(steps) == list("123456"), "T02-G")
    decisions = [row["verdict"] for row in run(steps).values()]
    check(decisions == [UNKNOWN] * 3 + [PROTECT, PROTECT, UNKNOWN], "T02-G")
    print("T02-G", *decisions)
    return labels, run(drafts)


def aligned(draft, row, prediction):
    """Require the nucleus within each proposed excerpt, itself inside the envelope."""
    for field, core, envelope in (("detail", "detail", "maxDetail"), ("intent", "indice", "maxIndice")):
        part = prediction[field]
        if not (row[core] and row[core] in part and part in row[envelope] and draft.count(part) == 1):
            return False
    return row["voix"] == "auteur"


def components():
    with open("Evaluation/ComponentBlind.txt", encoding="utf-8") as source:
        drafts = {row["id"]: row["brouillon"] for row in csv.DictReader(source, delimiter="|")}
    results = run(drafts)
    with open("Evaluation/ComponentLabels.txt", encoding="utf-8") as source:
        rows = {row["id"]: row for row in csv.DictReader(source, delimiter="|")}
    check(len(drafts) == 36 and rows.keys() == drafts.keys(), "Références V")
    check(all(row["a1"] == row["a2"] == row["cible"] for row in rows.values()), "Accord sur l’action V")
    check(results["V05"]["verdict"] == PROTECT, "Ancienne réserve")
    labels = {key: row["a1"] for key, row in rows.items()}
    for extra in (False, True):
        keys = [key for key in rows if (rows[key]["groupe"] == "G07") == extra]
        report("V G07" if extra else "V principal", keys, labels, results)
        matched = [key for key in keys if labels[key] == "R" and results[key]["verdict"] == ALERT]
        proofs = [key for key in matched if aligned(drafts[key], rows[key], results[key])]
        print(f"Deux extraits alignés sur conflits détectés · {len(proofs)}/{len(matched)}", *proofs)


def report(name, keys, labels, results):
    for engine in ("rules", "verdict"):
        tally = Counter((labels[key], results[key][engine]) for key in keys)
        n = Counter(labels[key] for key in keys)
        found = tally["R", ALERT]
        correct = found + tally["P", PROTECT]
        abstentions = sum(tally[target, UNKNOWN] for target in n)
        print(name, engine, f"R trouvés {found}/{n['R']}, manqués {n['R'] - found},",
              f"alertes P {tally['P', ALERT]}/{n['P']}, I {tally['I', ALERT]}/{n['I']},",
              f"justes R+P {correct}/{n['R'] + n['P']}, abstentions {abstentions}/{len(keys)}",
              f"dont {tally['R', UNKNOWN] + tally['P', UNKNOWN]} sur R+P",
              f"· alertes B {tally['B', ALERT]}/{n['B']}" if n["B"] else "")


if __name__ == "__main__":
    safeguards()
    components()
    references, predictions = workshops()
    for group in sorted({key[:3] for key in references}):
        report(group, [key for key in references if key.startswith(group)], references, predictions)
    report("L04g", references.keys(), references, predictions)
