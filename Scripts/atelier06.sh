#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for n in 02 03 04 05 06; do
  swift "Scripts/CheckAtelier$n.swift"
done
# Offline fixtures only. Never start a model, read a key or load the reserved set.
for lab in ModelBench Fidelity; do
  python3 -B -m unittest discover -s "Evaluation/$lab" -p 'test_*.py'
done
Scripts/check.sh
Scripts/benchmark.sh --strict
Evaluation/run-pipeline.sh
work=$(mktemp -d)
trap 'rm -f "$work/performance"; rmdir "$work"' EXIT
swiftc -O -D RULES_ONLY Core/*.swift Scripts/Performance06.swift -o "$work/performance"
"$work/performance"
