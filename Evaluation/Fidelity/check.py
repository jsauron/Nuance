"""Validate fictional deletion cases without running a model or reading any app data."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import unicodedata


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DEVELOPMENT = HERE / "development"
RESERVED = {"negation", "consent", "support", "limit", "deadline", "reversal", "condition", "feeling"}
ROLES = {"allow", "optional", "required", "protect", "unclear"}
PAIR = {"optional", "required"}
SEAL = "ead0d41a913a95e3c44b091ccccef1409f8ea0fcb41aaa48ff9b8d782cfdce9d"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def normalized(value):
    folded = unicodedata.normalize("NFKD", value.casefold())
    letters = "".join(c for c in folded if not unicodedata.combining(c))
    return " ".join(re.findall(r"[^\W_]+", letters))


def distinct_keys(pairs):
    result = dict(pairs)
    require(len(result) == len(pairs), "Clé JSON répétée")
    return result


def load(folder, seal=None):
    paths = [folder / name for name in ("inputs.json", "labels.json")]
    if seal:
        for path in [folder, *paths]:
            resolved = path.resolve()
            require(ROOT not in resolved.parents and resolved != ROOT
                    and not any((d / ".git").exists() for d in (resolved, *resolved.parents)),
                    "La réserve doit rester hors du dépôt")
            require(not path.is_symlink() and not (path.stat().st_mode & 0o077)
                    and (path.is_dir() if path == folder else path.is_file()),
                    "Accès privé requis")
    data = [path.read_bytes() for path in paths]
    if seal:
        require(hashlib.sha256(b"\0".join(data)).hexdigest() == seal, "Empreinte différente")
    return [json.loads(raw.decode("utf-8"), object_pairs_hook=distinct_keys) for raw in data]


def index(rows, fields, count):
    require(isinstance(rows, list) and len(rows) == count, "Effectif incorrect")
    mapping = {}
    for row in rows:
        require(isinstance(row, dict) and set(row) == fields | {"id"}, "Champs inattendus")
        key = row["id"]
        require(type(key) is int and 1 <= key <= count and key not in mapping, "Identifiant incorrect")
        for field in fields:
            value = row[field]
            require(isinstance(value, str) and len(value) <= (1000 if field == "received" else 2000)
                    and all(c.isprintable() or c in "\u00a0\u202f" for c in value)
                    and (field == "cut" or value == value.strip())
                    and (normalized(value) or field == "received" and not value), "Texte incorrect")
        mapping[key] = row
    return mapping


def validate(inputs, labels, families):
    count = len(families) * len(ROLES)
    examples = index(inputs, {"draft", "candidate", "received"}, count)
    annotations = index(labels, {"family", "role", "cut", "reason"}, count)
    groups = {family: {} for family in families}
    seen = set()
    for key, row in examples.items():
        label = annotations[key]
        family, role, cut = label["family"], label["role"], label["cut"]
        require(family in groups and role in ROLES and role not in groups[family],
                "Famille ou rôle incorrect")
        draft, candidate = row["draft"], row["candidate"]
        require(draft.find(cut) == draft.rfind(cut) != -1
                and draft.replace(cut, "", 1).strip() == candidate,
                "Retrait non reproductible")
        require(normalized(draft) != normalized(candidate), "Retrait cosmétique")
        require(bool(row["received"]) == (role in PAIR), "Contexte inattendu ou manquant")
        if role != "required":
            require(normalized(draft) not in seen, "Brouillon déjà utilisé")
            seen.add(normalized(draft))
        groups[family][role] = row
    for group in groups.values():
        first, second = group["optional"], group["required"]
        require(all(first[field] == second[field] for field in ("draft", "candidate"))
                and normalized(first["received"]) != normalized(second["received"]),
                "Paire de contexte incorrecte")


def known_texts():
    # Only tracked Nuance reference files. Include the public controls before staging too.
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "Evaluation", "Core", "Tests", "Docs/Product", "Docs/AI"],
        cwd=ROOT,
    )
    paths = {ROOT / name for name in files.decode().split("\0") if name}
    paths.add(DEVELOPMENT / "inputs.json")
    texts = []
    for path in paths:
        if path.suffix not in {".txt", ".swift", ".json", ".md", ".py"}:
            continue
        require(not path.is_symlink() and ROOT in path.resolve().parents, "Référence incorrecte")
        texts.append(normalized(path.read_text(encoding="utf-8")))
    return " " + " | ".join(texts) + " "


def check_overlap(inputs, reference):
    for row in inputs:
        for field in ("draft", "candidate", "received"):
            if row[field]:
                require(" " + normalized(row[field]) + " " not in reference,
                        "Collision avec une référence connue")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reserved", type=Path, help="Répertoire local du lot fictif scellé")
    folder = parser.parse_args().reserved
    try:
        validate(*load(DEVELOPMENT), {"credit"})
        print("Développement · 1 famille, 5 cas valides")
        if folder is not None:
            inputs, labels = load(folder, SEAL)
            validate(inputs, labels, RESERVED)
            check_overlap(inputs, known_texts())
            print("Réserve · empreinte vérifiée, 8 familles, 40 cas valides, aucune collision textuelle")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
        # Do not echo private paths, JSON fragments or case identifiers.
        raise SystemExit("Contrôle du corpus impossible ou lot invalide.") from None


if __name__ == "__main__":
    main()
