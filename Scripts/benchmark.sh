#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -f "$work/nuance-eval"; rmdir "$work"' EXIT
flags=(-D RULES_ONLY)
if [[ "${1:-}" == "--apple" ]]; then flags=(-O); fi
swiftc "${flags[@]}" Core/*.swift Evaluation/Benchmark.swift -o "$work/nuance-eval"
"$work/nuance-eval" "$@"
