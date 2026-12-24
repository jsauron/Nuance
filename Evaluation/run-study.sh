#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-${TMPDIR:-/tmp}/nuance-modules}"
work=$(mktemp -d)
trap 'rm -f "$work/study"; rmdir "$work"' EXIT
swiftc -O -D RULES_ONLY -D SIGNAL_STUDY Core/*.swift Evaluation/Benchmark.swift Evaluation/SignalStudy.swift Evaluation/StudyRunner.swift Evaluation/DisclosureStudy.swift -o "$work/study"
"$work/study" --study
