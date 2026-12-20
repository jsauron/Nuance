#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -f "$work/checks"; rmdir "$work"' EXIT
swiftc -D RULES_ONLY Core/*.swift Scripts/Checks.swift -o "$work/checks"
"$work/checks"
