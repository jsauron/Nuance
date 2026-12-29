#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 0 || ($# == 1 && $1 == --compare) ]] || { echo "Usage: Evaluation/run-pipeline.sh [--compare]" >&2; exit 2; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
if [[ $# == 1 ]]; then
    # Use exactly the pre-change engine. The fixtures and presentation checks
    # are those of the working revision for both runs.
    base=71d0ff29ec70388436ece8427395ae444402a5c1
    git cat-file -e "${base}^{commit}"
    git archive "$base" 'Core/*.swift' | tar -xf - -C "$work"
    swiftc -D RULES_ONLY -D BASELINE "$work"/Core/*.swift Evaluation/LocalPipeline.swift -o "$work/before"
    echo "Base $base"
    "$work/before"
fi
swiftc -D RULES_ONLY Core/*.swift Evaluation/LocalPipeline.swift -o "$work/after"
echo "Moteur courant"
"$work/after"
