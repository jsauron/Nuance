"""Offline Swift fidelity pilot. Working copies can run only the public controls."""
import argparse
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

import check


LAB = "Evaluation/Fidelity"
FIELDS = {"draft", "candidate", "received"}
ERRORS = (OSError, ValueError, RuntimeError, subprocess.SubprocessError)


class Parser(argparse.ArgumentParser):
    def error(self, message):
        # argparse normally echoes unrecognised arguments, potentially including a private path.
        raise SystemExit("Arguments invalides. Consulter --help.") from None


def git(*args):
    return subprocess.check_output(
        ["git", "--no-lazy-fetch", "--no-replace-objects", *args],
        cwd=check.ROOT, stderr=subprocess.DEVNULL, timeout=15,
    )


def revisions(args):
    if args.reserved is not None:
        check.require(args.seal == check.SEAL and args.base and args.candidate, "Gel requis")
    else:
        check.require(args.seal is None, "Empreinte sans lot")
    if args.base is None and args.candidate is None:
        return None, None
    check.require(args.base != args.candidate, "Deux révisions distinctes requises")
    for sha in (args.base, args.candidate):
        check.require(re.fullmatch("[0-9a-f]{40}", sha or "") and
                      git("cat-file", "-t", sha) == b"commit\n", "Révision incorrecte")
    git("merge-base", "--is-ancestor", args.base, args.candidate)
    check.require(not git("ls-tree", args.base, f"{LAB}/DetailCandidate.swift"),
                  "Le candidat existe déjà dans la référence")
    for path in ("Core", f"{LAB}/check.py", f"{LAB}/development"):
        check.require(git("rev-parse", f"{args.base}:{path}") ==
                      git("rev-parse", f"{args.candidate}:{path}"), "Références différentes")
    return args.base, args.candidate


def build(work, base, candidate):
    # Compile a single snapshot of Core, identical for both binaries. Never copy case data.
    sources = sorted(p.relative_to(check.ROOT).as_posix() for p in check.ROOT.glob("Core/*.swift"))
    if base:
        core = git("ls-tree", "--name-only", f"{base}:Core").decode().splitlines()
        check.require(sources == sorted(f"Core/{name}" for name in core if name.endswith(".swift")),
                      "Core inattendu")
    adapter, variant = f"{LAB}/Compare.swift", f"{LAB}/DetailCandidate.swift"
    controls = [f"{LAB}/{p}" for p in ("check.py", "development/inputs.json", "development/labels.json")]
    for name in sources + controls + [adapter, variant, f"{LAB}/compare.py"]:
        path = check.ROOT / name
        check.require(path.resolve() == path, "Source indirecte")
        data = path.read_bytes()
        revision = base if name in sources + controls else candidate
        if revision:
            check.require(data == git("show", f"{revision}:{name}"), "Source modifiée")
        if name.endswith(".swift"):
            (work / path.name).write_bytes(data)
    flags = ["swiftc", "-D", "RULES_ONLY", *[Path(s).name for s in sources], "Compare.swift"]
    for engine, extra in (("base", []), ("candidate", ["-D", "DETAIL_CANDIDATE", "DetailCandidate.swift"])):
        subprocess.run([*flags, *extra, "-o", engine], cwd=work, check=True, timeout=180,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def collect(work, inputs):
    # Keep the matching keys in Python. Both adapters return one Boolean per row, in order.
    payload = json.dumps([{k: row[k] for k in sorted(FIELDS)} for row in inputs]).encode()
    admitted = []
    for engine in ("base", "candidate"):
        try:
            raw = subprocess.check_output([work / engine], input=payload, cwd=work, env={},
                                          stderr=subprocess.DEVNULL, timeout=60)
            flags = json.loads(raw)
            check.require(isinstance(flags, list) and len(flags) == len(inputs)
                          and all(type(flag) is bool for flag in flags), "Réponse incomplète")
        except ERRORS:
            raise SystemExit(f"Panne du banc ({engine}) · 1 lot invalide, aucun score.") from None
        admitted.append({row["id"] for row, flag in zip(inputs, flags) if flag})
    return admitted


def compare(labels, base, candidate):
    useful = {row["id"] for row in labels if row["role"] in {"allow", "optional"}}
    essential = {row["id"] for row in labels if row["role"] in {"protect", "required"}}
    unclear = {row["id"] for row in labels if row["role"] == "unclear"}
    groups = {}
    for row in labels:
        groups.setdefault(row["family"], {})[row["role"]] = row["id"]

    def solved(admitted):
        return {family for family, pair in groups.items()
                if pair["optional"] in admitted and pair["required"] not in admitted}

    def correct(admitted):
        return (useful & admitted) | ((essential | unclear) - admitted)

    def summary(admitted):
        hits = len(useful & admitted)
        errors = len(labels) - len(correct(admitted))
        return {
            "useful_admitted": hits, "useful_blocked": len(useful) - hits,
            "meaning_losses": len(essential & admitted), "unclear_admitted": len(unclear & admitted),
            "pairs_solved": len(solved(admitted)), "precision": hits / len(admitted) if admitted else None,
            "recall": hits / len(useful), "errors": errors, "selective_risk": errors / len(labels),
            "decisions": len(labels), "failures": 0,
        }

    def transitions(before, after):
        return {"gains": len(after - before), "losses": len(before - after)}

    initial, trial = summary(base), summary(candidate)
    useful_changes = transitions(useful & base, useful & candidate)
    pairs = transitions(solved(base), solved(candidate))
    return {
        "totals": {"cases": len(labels), "useful": len(useful), "essential": len(essential),
                   "unclear": len(unclear), "pairs": len(groups)},
        "base": initial, "candidate": trial,
        "correct_decisions": transitions(correct(base), correct(candidate)),
        "useful": useful_changes, "pairs": pairs,
        "criteria_met": (trial["useful_admitted"] > initial["useful_admitted"]
                         and useful_changes["losses"] == pairs["losses"] == 0
                         and trial["meaning_losses"] == trial["unclear_admitted"] == 0),
    }


def measure(work, folder, seal=None):
    inputs, labels = check.load(folder, seal)
    families = check.RESERVED if seal else {"credit"}
    check.index(inputs, FIELDS, len(families) * len(check.ROLES))
    if seal:
        check.check_overlap(inputs, check.known_texts())
    base, candidate = collect(work, inputs)
    check.validate(inputs, labels, families)
    return compare(labels, base, candidate)


def main():
    parser = Parser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--base")
    parser.add_argument("--candidate")
    parser.add_argument("--reserved", type=Path)
    parser.add_argument("--seal")
    args = parser.parse_args()
    stage = "gel des révisions"
    try:
        base, candidate = revisions(args)
        with TemporaryDirectory() as tmp:
            work = Path(tmp).resolve()
            stage = "vérification des sources et compilation"
            build(work, base, candidate)
            print(json.dumps({"base": base or "working-copy", "candidate": candidate or "working-copy",
                              "engine": "RULES_ONLY", "seal": args.seal}), flush=True)
            stage = "témoins publics"
            public = measure(work, check.DEVELOPMENT)
            print(json.dumps({"development": public}), flush=True)
            if args.reserved is not None:
                check.require(public["candidate"]["errors"] == 0, "Témoins en échec")
                stage = "contrôle du lot scellé"
                print(json.dumps({"reserved": measure(work, args.reserved, check.SEAL)}))
    except ERRORS:
        # Avoid paths, excerpts, raw process output, individual decisions and identifiers.
        raise SystemExit(f"Comparaison invalide · {stage}.") from None


if __name__ == "__main__":
    main()
