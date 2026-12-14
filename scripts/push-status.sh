#!/usr/bin/env bash
# Saves a run's log to the "status" branch (status/<name>.txt) so it can be read without the Actions UI.
set -uo pipefail
NAME="$1"; FILE="$2"
D=$(mktemp -d); cd "$D"
git init -q
git remote add o "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
if git fetch -q --depth 1 o status 2>/dev/null; then git checkout -q -b status FETCH_HEAD; else git checkout -q --orphan status; fi
{ echo "run: ${GITHUB_RUN_ID} sha: ${GITHUB_SHA} at: $(date -u +%FT%TZ)"; echo; tail -c 20000 "$FILE"; } > "$NAME.txt"
git add -A
git -c user.name=ledger-bot -c user.email=ledger-bot@users.noreply.github.com commit -qm "status: $NAME" || exit 0
git push -q o status || (sleep 3; git fetch -q o status && git rebase -q FETCH_HEAD && git push -q o status)
