#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ $# -ne 1 || ! $1 =~ ^[0-9a-fA-F]{40}$ ]]; then
  echo "Fournir le SHA complet du commit de base." >&2
  exit 2
fi
base=$1
git cat-file -e "${base}^{commit}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git archive "$base" 'Core/*.swift' | tar -xf - -C "$work"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$work/modules}"
swiftc -O -D RULES_ONLY "$work"/Core/*.swift Scripts/quality/Performance.swift -o "$work/base"
swiftc -O -D RULES_ONLY Core/*.swift Scripts/quality/Performance.swift -o "$work/current"

python3 - "$work" "$base" <<'PY'
import os
from pathlib import Path
from statistics import median
import subprocess
import sys

folder = Path(sys.argv[1])
lengths = ("Courts (≤ 80 caractères)", "Longs (1 900 à 2 000 caractères)")
groups = [f"{label} · {step}" for label in lengths for step in ("Signal", "Relecture")]
versions = ("base", "current")
times = {(g, v): [] for g in groups for v in versions}
counts = dict.fromkeys(times, 0)

# Alternating AB / BA pairs reduce the effect of machine load and warm-up.
# Only aggregate numbers reach the log or GitHub summary.
for version in ("base", "current", "current", "base") * 2:
    result = subprocess.run([folder / version], capture_output=True, check=True)
    rows = result.stdout.splitlines()
    if len(rows) != len(groups):
        sys.exit("Résultats manquants ou sortie imprévue du banc Swift.")
    for group, row in zip(groups, rows):
        fields = row.split()
        if len(fields) != 26 or not all(field.isdigit() for field in fields):
            sys.exit("Série invalide dans le banc Swift.")
        count, *durations = map(int, fields)
        if count > len(durations) or min(durations) <= 0:
            sys.exit("Mesures invalides dans le banc Swift.")
        times[group, version].extend(durations)
        counts[group, version] += count

report = [
    f"### Signal et relecture locale à chaud · base `{sys.argv[2][:12]}` et version proposée",
    "Mac, règles Swift seules, 5 textes fictifs par longueur, 100 mesures par version. "
    "Signal = alertes. Relecture = variantes admises après validation de la carte. Frappe, attente, rendu et génération exclus. Écarts indicatifs à examiner en revue.",
    "",
    "| Textes | Médiane (ms) | Écart | p95 (ms) | Écart | Résultats sur 100 |",
    "|---|---:|---:|---:|---:|---:|",
]
for group in groups:
    before, after = (sorted(times[group, v]) for v in versions)
    if len(before) != 100 or len(after) != 100:
        sys.exit("Nombre de mesures inattendu.")
    cells = [group]
    for a, b in [(median(before), median(after)), (before[94], after[94])]:
        cells.extend([f"{a / 1e6:.3f} → {b / 1e6:.3f}", f"{(b / a - 1):+.1%}"])
    cells.append(f"{counts[group, 'base']} → {counts[group, 'current']}")
    report.append("| " + " | ".join(cells) + " |")

summary = "\n".join(report)
print(summary)
if os.environ.get("GITHUB_STEP_SUMMARY"):
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as output:
        print(summary, file=output)
PY
