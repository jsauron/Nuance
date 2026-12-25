#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
work=$(mktemp -d)
trap 'rm -f "$work/study"; rmdir "$work"' EXIT
if [[ $# == 1 && "$1" == "--apple" ]]; then
    swiftc -O -D COMPONENT_APPLE Core/*.swift Evaluation/PassageInputs.swift Evaluation/DisclosureApple.swift -o "$work/study"
    "$work/study"
elif [[ $# == 0 || ( $# == 1 && "$1" == "--measure" ) ]]; then
    swiftc -O -D RULES_ONLY -D PASSAGE_STUDY -D COMPONENT_STUDY Core/*.swift \
        Evaluation/PassageInputs.swift Evaluation/PassageModel.swift Evaluation/Component*.swift -o "$work/study"
    "$work/study" "$@"
else
    echo "Usage: Evaluation/run-components.sh [--measure|--apple]" >&2
    exit 2
fi
