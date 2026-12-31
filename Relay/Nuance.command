#!/bin/zsh -f
set -eu
umask 077
cd -- "${0:A:h}"
if [[ ! -x /opt/homebrew/bin/node ]]; then
    print -u2 'Nuance requiert Node.js dans /opt/homebrew/bin.'
    exit 1
fi
exec /usr/bin/env -i HOME="$HOME" TMPDIR="${TMPDIR:-/tmp}" PATH=/usr/bin:/bin:/usr/sbin:/sbin \
    /opt/homebrew/bin/node ./launch.mjs
