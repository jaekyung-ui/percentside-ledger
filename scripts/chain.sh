#!/usr/bin/env bash
# 1) import the wallet from GNO_MNEMONIC (never printed), 2) deploy the realm if it is not live, 3) sync picks.
set -euo pipefail
export PATH="$HOME/bin:$PATH"
KEY_PASS="$(head -c 24 /dev/urandom | base64 | tr -d '/+=')"; export KEY_PASS
mkdir -p "$GNO_HOME"
printf '%s\n%s\n%s\n' "$GNO_MNEMONIC" "$KEY_PASS" "$KEY_PASS" | gnokey add "$KEY" --recover --insecure-password-stdin --home "$GNO_HOME" >/dev/null
ADDR="$(gnokey list --home "$GNO_HOME" | grep -o 'g1[0-9a-z]\{38\}' | head -1)"
PKG="gno.land/r/$ADDR/$(cat realm/PATHNAME)"; export PKG
echo "address: $ADDR"
echo "package: $PKG"
echo "balance: $(gnokey query "bank/balances/$ADDR" -remote "$RPC" | grep data || true)"

live() { gnokey query vm/qeval -data "$PKG.Count()" -remote "$RPC" 2>&1 | grep -q 'int)'; }
if live; then
  echo "realm is live: https://onyx.testnets.gno.land/r/$ADDR/$(cat realm/PATHNAME)"
else
  if [ -f realm/DEPLOYED ] && grep -q "$PKG" realm/DEPLOYED; then
    echo "realm was submitted earlier and is not enabled yet (waiting for the package approver)"
    gnokey query vm/qpkgmeta_json -data "$PKG" -remote "$RPC" 2>&1 | tail -5 || true
    exit 0
  fi
  echo "deploying $PKG ..."
  D=$(mktemp -d); cp realm/*.gno realm/gnomod.toml "$D"/; rm -f "$D"/*_test.gno
  sed -i "s|gno.land/r/REPLACE_ADDR/[a-z0-9_]*|$PKG|; s|^module = .*|module = \"$PKG\"|" "$D/gnomod.toml"
  cat "$D/gnomod.toml"
  echo "$KEY_PASS" | gnokey maketx addpkg -pkgpath "$PKG" -pkgdir "$D" \
    -gas-fee 1000000ugnot -gas-wanted 50000000 -max-deposit 20000000ugnot -simulate skip \
    -broadcast -chainid "$CHAIN" -remote "$RPC" -home "$GNO_HOME" -insecure-password-stdin "$KEY"
  echo "$PKG $(date -u +%FT%TZ)" > realm/DEPLOYED
  git -c user.name=ledger-bot -c user.email=ledger-bot@users.noreply.github.com add realm/DEPLOYED
  git -c user.name=ledger-bot -c user.email=ledger-bot@users.noreply.github.com commit -qm "deployed $PKG [skip ci]" && git push -q || true
  for i in $(seq 1 30); do sleep 20; if live; then echo "enabled after ~$((i*20))s"; break; fi; done
  live || { echo "submitted; not enabled yet (waiting for the package approver)"; gnokey query vm/qpkgmeta_json -data "$PKG" -remote "$RPC" 2>&1 | tail -5 || true; exit 0; }
fi
node scripts/sync.mjs
