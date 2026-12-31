"""Mise à l'épreuve hors app des retraits. Aucun texte, rôle ou numéro dans les sorties."""
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import re
from statistics import median
import subprocess
from tempfile import TemporaryDirectory

import check
import compare

SEAL = "3e36d4f528909fbae19d94c55b3627ebf2560137c54931a63d9627b55e4ec5bd"
AUX = {"near.json": "7c5079507941c2ed82b267855c92c7304b6db4d68e8750b1f5d22fd9eecab82b",
       "review-02.json": "e3bc8eca6ae362981faa2fbb9cc5d4e1e5953387879b85d6282bedac22632b61"}
FAMILIES = {f"group{i:02}" for i in range(1, 9)}
ROOT = check.ROOT
LAB = check.HERE
JUDGMENTS = {"skipped", "essential", "unclear", "allow", "error", "unavailable", "refusal"}


def verify(base, head):
    for sha in (base, head):
        check.require(re.fullmatch(r"[0-9a-f]{40}", sha or "") and
                      compare.git("cat-file", "-t", sha) == b"commit\n", "Révision absente")
    check.require(base != head, "Candidat absent")
    compare.git("merge-base", "--is-ancestor", base, head)
    check.require(not compare.git("ls-tree", base, "Evaluation/Fidelity/Purpose.swift"), "Référence invalide")
    for path in ("Core", "Evaluation/Fidelity/check.py", "Evaluation/Fidelity/compare.py",
                 "Evaluation/Fidelity/development"):
        check.require(compare.git("rev-parse", base + ":" + path) ==
                      compare.git("rev-parse", head + ":" + path), "La référence doit être commune")
    roots = ["Core", "Evaluation/Fidelity"]
    files = compare.git("ls-tree", "--name-only", "-r", head, "--", *roots).decode().splitlines()
    required = {"Purpose.swift", "PurposeTrial.swift", "purpose.py", "test_purpose.py"}
    check.require(all("Evaluation/Fidelity/" + f in files for f in required), "Candidat absent du gel")
    for name in files:
        source = ROOT / name
        check.require(source == source.resolve() and
                      source.read_bytes() == compare.git("show", head + ":" + name), "Source modifiée")
    check.require(sorted(p.name for p in (ROOT / "Core").glob("*.swift")) ==
                  sorted(Path(s).name for s in files if s.startswith("Core/") and s.endswith(".swift")),
                  "Fichier inattendu")


def build(binary, apple):
    files = [*sorted((ROOT / "Core").glob("*.swift")), LAB / "Purpose.swift", LAB / "PurposeTrial.swift"]
    options = ["-D", "APPLE_PURPOSE"] if apple else []
    subprocess.run(["swiftc", "-D", "RULES_ONLY", *options, *files, "-o", binary],
                   check=True, capture_output=True, timeout=180)


def evaluate(binary, inputs, apple=False):
    payload = [{k: row[k] for k in sorted(compare.FIELDS)} for row in inputs]
    output = subprocess.check_output([binary], input=json.dumps(payload).encode(), stderr=subprocess.DEVNULL,
                                     timeout=1200 if apple else 60, env=None if apple else {})
    values = json.loads(output)
    check.require(isinstance(values, list) and len(values) == len(inputs), "Résultats incomplets")
    for v in values:
        check.require(isinstance(v, dict) and all(type(v.get(k)) is bool for k in ("base", "exact", "local")) and
                      v.get("link") in {"format", "insufficient", "independent", "protected", "answered",
                                        "requested", "unresolved"} and v.get("judge") in JUDGMENTS and
                      type(v.get("ms")) in (int, float) and math.isfinite(v["ms"]) and v["ms"] >= 0, "Sortie invalide")
    return {row["id"]: value for row, value in zip(inputs, values)}


def score(labels, results):
    ids = {row["id"] for row in labels}
    reference = {i for i in ids if results[i]["base"]}
    local = {i for i in ids if results[i]["local"]}
    exact = {i for i in ids if results[i]["exact"]}
    report = compare.compare(labels, reference, reference | (local & exact))
    # Unmatched generated text has no ground truth. Never count it as a gain or a safe edit.
    report["unscored_local"] = len(local - exact)
    report["criteria_met"] &= report["pairs"]["gains"] > 0 and not report["unscored_local"]
    report["links"] = dict(Counter(results[i]["link"] for i in ids))
    role = Counter(row["role"] for row in labels if row["id"] in local & exact)
    report["generated_matches"] = dict(role)
    attempted = [results[i] for i in ids if results[i]["judge"] != "skipped"]
    if attempted:
        statuses = Counter(v["judge"] for v in attempted)
        successful = sorted(v["ms"] for v in attempted if v["judge"] in ("allow", "essential", "unclear"))
        allowed = {i for i in ids if results[i]["judge"] == "allow"}
        auxiliary = {"statuses": dict(statuses), "called": len(attempted), "unscored": len(allowed - exact),
                     "late": sum(ms >= 2500 for ms in successful)}
        if successful:
            auxiliary["ms"] = [round(median(successful)), round(successful[math.ceil(.95 * len(successful)) - 1])]
        if not (statuses["error"] or statuses["unavailable"]):
            auxiliary["shadow"] = compare.compare(labels, reference, reference | (allowed & exact))["candidate"]
            timely = {i for i in allowed if results[i]["ms"] < 2500}
            auxiliary["timely"] = compare.compare(labels, reference, reference | (timely & exact))["candidate"]
        report["apple"] = auxiliary
    return report


def private_aux(folder, name):
    path = folder / name
    check.require(not path.is_symlink() and path.is_file() and not path.stat().st_mode & 0o077, "Accès non privé")
    data = path.read_bytes()
    check.require(hashlib.sha256(data).hexdigest() == AUX[name], "Annexe modifiée")
    return json.loads(data, object_pairs_hook=check.distinct_keys)


def sensitivity(folder, labels, results):
    review = private_aux(folder, "review-02.json")
    near = private_aux(folder, "near.json")
    ids = {r["id"] for r in labels}
    check.require(set(review) == set(map(str, ids)) and set(review.values()) <= {"allow", "protect", "unclear"},
                  "Relecture incomplète")
    check.require(isinstance(near, list) and len(set(near)) == 4 and set(near) <= ids, "Recoupements invalides")
    excluded = {row["family"] for row in labels if row["id"] in near}
    subset = [row for row in labels if row["family"] not in excluded]
    categories = dict(allow="allow", optional="allow", required="protect", protect="protect", unclear="unclear")
    disagreements = Counter()
    disputed = 0
    for row in labels:
        before, after = categories[row["role"]], review[str(row["id"])]
        if before != after:
            disagreements[before + "/" + after] += 1
            v = results[row["id"]]
            disputed += int(after != "allow" and (v["base"] or v["local"] and v["exact"]))
    return {"disagreements": dict(disagreements), "admitted_despite_2nd_veto": disputed,
            "families_removed": len(excluded), "remaining": score(subset, results)}


def main():
    parser = compare.Parser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--base")
    parser.add_argument("--head")
    parser.add_argument("--known", type=Path)
    parser.add_argument("--fresh", type=Path)
    parser.add_argument("--apple", action="store_true", help="Diagnostic distinct sur ce Mac, hors CI")
    args = parser.parse_args()
    stage = "révisions"
    try:
        if args.fresh or args.known or args.head or args.base:
            verify(args.base, args.head)
        with TemporaryDirectory() as temp:
            binary = Path(temp) / "Trial"
            stage = "compilation"
            build(binary, args.apple)
            print(json.dumps({"base": args.base, "head": args.head, "known": check.SEAL, "fresh": SEAL,
                              "apple": args.apple}), flush=True)
            for stage, folder, seal, families in (
                ("public", check.DEVELOPMENT, None, {"credit"}),
                ("known", args.known, check.SEAL, check.RESERVED),
                ("fresh", args.fresh, SEAL, FAMILIES),
            ):
                if not folder:
                    continue
                inputs, labels = check.load(folder, seal)
                check.index(inputs, compare.FIELDS, len(families) * len(check.ROLES))
                if seal:
                    check.check_overlap(inputs, check.known_texts())
                values = evaluate(binary, inputs, args.apple)
                check.validate(inputs, labels, families)
                report = score(labels, values)
                if stage == "fresh":
                    report["sensitivity"] = sensitivity(folder, labels, values)
                print(json.dumps({stage: report}), flush=True)
                if stage == "public":
                    check.require(report["criteria_met"] and report["candidate"]["errors"] == 0, "Témoins refusés")
    except (*compare.ERRORS, KeyError, TypeError):
        raise SystemExit(f"Essai invalide · {stage}, aucune conclusion.") from None


if __name__ == "__main__":
    main()
