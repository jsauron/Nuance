#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
work=$(mktemp -d)
trap 'rm -f "$work/study"; rmdir "$work"' EXIT
if [[ $# == 1 && "$1" == "--apple-d01" ]]; then
    swiftc -O -D DISCLOSURE_APPLE Core/*.swift Evaluation/VolitionProbe.swift Evaluation/DisclosureApple.swift -o "$work/study"
    "$work/study"
elif [[ $# == 0 ]]; then
    swiftc -O -D RULES_ONLY -D SIGNAL_STUDY Core/*.swift Evaluation/Benchmark.swift Evaluation/SignalStudy.swift \
        Evaluation/StudyRunner.swift Evaluation/DisclosureStudy.swift Evaluation/DisclosureIntent.swift \
        Evaluation/VolitionProbe.swift Evaluation/VolitionStudy.swift -o "$work/study"
    "$work/study" --study
else
    echo "Usage: Evaluation/run-study.sh [--apple-d01]" >&2
    exit 2
fi
