#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
case "${1:-quick}" in
  quick)
    git diff --check HEAD
    for file in Scripts/*.sh Scripts/quality/*.sh; do bash -n "$file"; done
    python3 Scripts/plan-ci.py --test
    python3 -B -m unittest discover -s Scripts/quality -p 'test_*.py'
    swiftc -parse App/*.swift Core/*.swift Direct/*.swift Keyboard/*.swift Tests/*.swift UITests/*.swift Evaluation/*.swift Scripts/quality/*.swift
    # The data contracts must compile without the engine or UI targets.
    work=$(mktemp -d)
    trap 'rm -f "$work/contracts"; rmdir "$work"' EXIT
    swiftc Core/DraftSnapshot.swift Core/Advice.swift Core/ReviewContext.swift Scripts/CheckContracts.swift -o "$work/contracts"
    "$work/contracts"
    swift Scripts/CheckAtelier05.swift
    ;;
  rules)
    Scripts/check.sh
    Scripts/benchmark.sh --quick --strict
    ;;
  full)
    Scripts/atelier06.sh
    ;;
  *) echo "Usage: $0 quick|rules|full" >&2; exit 2 ;;
esac
