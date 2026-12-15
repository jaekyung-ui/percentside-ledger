#!/usr/bin/env bash
# Builds gno (tests) and gnokey (transactions) at the version the Onyx testnet runs.
# The gno binary needs the source tree for its standard library (GNOROOT), so the source is always present.
set -euo pipefail
VER="${GNO_VERSION:-v1.8.1}"
mkdir -p "$HOME/bin"
[ -d /tmp/gno/gnovm/stdlibs ] || git clone -q --depth 1 --branch "$VER" https://github.com/gnolang/gno.git /tmp/gno
[ -x "$HOME/bin/gno" ] || (cd /tmp/gno/gnovm && go build -o "$HOME/bin/gno" ./cmd/gno)
[ -x "$HOME/bin/gnokey" ] || (cd /tmp/gno/gno.land && go build -o "$HOME/bin/gnokey" ./cmd/gnokey)
