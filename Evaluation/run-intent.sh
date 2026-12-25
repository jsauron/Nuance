#!/bin/bash
# Fictional drafts only. No model, network or saved predictions.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -gt 0 && $1 != --check ) ]]; then
    echo 'Usage: Evaluation/run-intent.sh [--check]' >&2
    exit 2
fi
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
work=$(mktemp -d)
trap 'rm -f "$work/intent"; rmdir "$work"' EXIT
swiftc -whole-module-optimization -D RULES_ONLY -D INTENT_STUDY Core/*.swift Evaluation/Intent*.swift -o "$work/intent"
if [[ $# == 0 ]]; then
    "$work/intent"
else
    python3 -B Evaluation/check-intent.py "$work/intent"
fi
