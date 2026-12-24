#!/bin/bash
# Local and CI entry point. Only tracked files, never developers' private content.
set -euo pipefail
cd "$(dirname "$0")/../.."
[[ $# == 1 && $1 =~ ^[0-9a-f]{40}$ ]] || { echo "SHA de base requis." >&2; exit 2; }
base=$1
git cat-file -e "${base}^{commit}"
git merge-base --is-ancestor "$base" HEAD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git diff --check "$base" -- > /dev/null || { echo "Espaces ou marqueurs de conflit dans le diff." >&2; exit 1; }
{
    git ls-files -z
    git log --format= --name-only --diff-filter=ACMR --no-renames -z "$base..HEAD"
} | python3 -c '
import re, sys
names = sys.stdin.buffer.read().split(b"\0")
if any(re.search(rb"(^|/)\.env[^/]*$|\.(p8|p12|mobileprovision|pem|key)$", x, re.I) for x in names):
    sys.exit("Fichier sensible dans diff ou historique du lot. Examiner avant publication.")
'
# Check every introduced commit, including secrets removed in a later commit.
printf '[extend]\nuseDefault = true\n' > "$work/defaults.toml"
touch "$work/empty"
scan() {
    if ! gitleaks "$@" --redact=100 --no-banner --ignore-gitleaks-allow \
        --gitleaks-ignore-path "$work/empty" --config "$work/defaults.toml" >/dev/null 2>&1; then
        echo "Gitleaks indisponible ou secret détecté. Examiner localement sans publier les valeurs." >&2
        return 1
    fi
}
if [[ $(git rev-parse HEAD) != "$base" ]]; then
    scan git --log-opts="$base..HEAD" .
fi
# Cover the merge result and local tracked edits, excluding untracked files.
git diff --no-ext-diff --no-textconv --no-renames --unified=0 "$base" -- | scan stdin
echo "Gitleaks · contrôles terminés"
actionlint -shellcheck="" -pyflakes=""
python3 -B -m unittest discover -s Scripts/quality -p 'test_*.py'
python3 -B Scripts/quality/check.py "$base"
