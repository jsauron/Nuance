#!/bin/bash
# macOS 26 arm64. Public Homebrew bottles, pinned by digest. No installation
# into the system or iOS targets. QQ== is the public anonymous registry marker.
set -euo pipefail
[[ $(uname -sm) == "Darwin arm64" ]] || { echo "macOS arm64 requis." >&2; exit 2; }
destination=${1:?Indiquer le répertoire des outils}
mkdir -p "$destination"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fetch() {
    local name=$1 version=$2 digest=$3
    curl --fail --silent --show-error --location --proto '=https' --retry 3 --max-time 120 \
        --header 'Authorization: Bearer QQ==' \
        "https://ghcr.io/v2/homebrew/core/$name/blobs/sha256:$digest" -o "$work/bottle"
    echo "$digest  $work/bottle" | shasum -a 256 -c - >/dev/null
    tar -xOf "$work/bottle" "$name/$version/bin/$name" > "$work/$name"
    install -m 755 "$work/$name" "$destination/$name"
    echo "$name $version"
}
fetch swiftlint 0.65.1 1d50373afecfb6ad0dbb527de4bd678d38cf9f9a42c248e85b7235055a8db68a
fetch swiftformat 0.64.8 736a89648f733dfa4d6f631d9d1741e86f2dbf8b5abad0ebc730df61f5f707b6
fetch gitleaks 8.30.1 ea543daa28d39acc7af3aab4491ef53d62c0402b540d087008ff4dce7e2484b3
fetch actionlint 1.7.12 cf32eeac6a6f6dcd816944d78ad0c1553952c3c2b5c72c71ea4fb71aa777ca75
