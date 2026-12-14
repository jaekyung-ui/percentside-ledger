#!/usr/bin/env bash
# Builds gno (tests) and gnokey (transactions) at the version the Onyx testnet runs.
set -euo pipefail
VER="${GNO_VERSION:-v1.8.1}"
mkdir -p "$HOME/bin"
if [ -x "$HOME/bin/gno" ] && [ -x "$HOME/bin/gnokey" ]; then exit 0; fi
git clone -q --depth 1 --branch "$VER" https://github.com/gnolang/gno.git /tmp/gno
(cd /tmp/gno/gnovm && go build -o "$HOME/bin/gno" ./cmd/gno)
(cd /tmp/gno/gno.land && go build -o "$HOME/bin/gnokey" ./cmd/gnokey)
