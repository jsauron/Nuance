#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 0 ]] || { echo "Usage: Evaluation/run-context.sh" >&2; exit 2; }
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
work=$(mktemp -d)
trap 'rm -f "$work/context"; rmdir "$work"' EXIT
swiftc -D RULES_ONLY Core/*.swift Keyboard/ContextExchange.swift Keyboard/ContextLifetime.swift \
    Evaluation/ContextStudy.swift -o "$work/context"
"$work/context"
