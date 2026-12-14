# PercentSide Pick Ledger

**A tamper-evident public record of a real product's daily picks, on Gno.land.**

[PercentSide](https://percentside.com) is a live Korean site that publishes short-term crypto picks every morning (virtual picks, not orders and not advice) and scores each one 24 hours later. Its rule since launch: *published picks and scores are never edited, deleted or backdated.*

A promise like that is easy to make and hard to check. This realm makes it checkable:

- **Append-only.** `Commit` records a pick once. `Settle` records its result once. There is no edit and no delete function, so the realm itself cannot rewrite history.
- **Chain time, not our time.** Every pick stores the block time and height at which it reached the chain, next to the creation time the site claims.
- **"Before result" flag.** A pick that reached the chain before its 24-hour scoring window closed could not have been chosen with hindsight. The ledger shows this per pick and counts it on the scoreboard. Picks back-filled at launch are honestly marked *after*.
- **One writer, every reader.** Only the publisher address (the deployer) can write; anyone can read on gnoweb or through query functions.
- **Runs itself.** A GitHub Actions job reads the site's public feed every 10 minutes and writes new picks and results.

Hackathon: [Gnome Tavern Hackathon](https://dorahacks.io/hackathon/gnome-tavern/detail) (Gno.land × DoraHacks).

## Live

- Realm (Onyx testnet): _added after deployment_
- Source feed: https://percentside.com/api/ledger (read-only JSON, official picks since 2026-12-08)

## How it works

```
percentside.com  ──(public JSON feed)──▶  GitHub Actions (every 10 min)
                                              │  gnokey maketx call Commit / Settle
                                              ▼
                                  gno.land/r/<publisher>/ledger   ──▶  gnoweb: scoreboard + per-pick proof
```

| Function | Who | What |
|---|---|---|
| `Commit(id, pickDate, market, name, direction, targetX100, stopX100, probWinX100, holdHours, createdAt)` | publisher | Adds a pick. Panics if the id exists. |
| `Settle(id, outcome, returnX100, scoredAt)` | publisher | Adds the result (`win`, `loss`, `timeout`, `void`). Panics if already settled. |
| `State()` | anyone | `id:o` / `id:s` list, used by the sync job. |
| `Get(id)` | anyone | One pick as a pipe-separated line. |
| `Count()`, `Publisher()` | anyone | Size and the only writer. |
| `Render("")`, `Render("pick/<id>")` | anyone | Scoreboard, latest picks, per-pick proof page. |

Percentages are stored ×100 as integers (2.5% = `250`) to avoid floats. Guards panic, because returning an error does not revert state in Gno.

## Run the tests

Built and tested with Gno `v1.8.1` (the version Onyx runs):

```bash
cd realm && gno test -v .
```

8 tests: publisher-only writes, append-only commits, settle-once, input validation, the before-result flag, scoring with void excluded, percent formatting, and rendering.

## Layout

```
realm/ledger.gno        the realm
realm/ledger_test.gno   unit tests
realm/gnomod.toml       module path (address filled in at deploy time)
scripts/chain.sh        import key from a secret, deploy once, then sync
scripts/sync.mjs        feed → Commit/Settle, append-only
.github/workflows/      test on every push; deploy + sync every 10 minutes
```

## Limitations

- Creation and scoring times for each pick are stated by the publisher; the chain proves *when the claim became public*, not the claim itself. The entry price window can be checked against any public price history.
- Picks from 2026-12-08 to the launch day were back-filled and are marked *after*, not as proofs.
- Testnet only. Picks are virtual; nothing here is an order or financial advice.
