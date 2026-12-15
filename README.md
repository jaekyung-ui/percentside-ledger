# PercentSide Pick Ledger

**A tamper-evident public record of a real product's daily picks, on Gno.land.**

[PercentSide](https://percentside.com) is a live Korean site that publishes short-term crypto picks every morning (virtual picks, not orders and not advice) and scores each one 24 hours later. Its rule since launch: *published picks and scores are never edited, deleted or backdated.*

A promise like that is easy to make and hard to check. This realm makes it checkable:

- **Append-only.** `Commit` records a pick once. `Settle` records its result once. There is no edit and no delete function, so the realm itself cannot rewrite history.
- **Chain time, not our time.** Every pick stores the block time and height at which it reached the chain, next to the creation time the site claims.
- **"Before result" flag.** A pick that reached the chain before its 24-hour scoring window closed could not have been chosen with hindsight. The ledger shows this per pick and counts it on the scoreboard. Picks back-filled at launch are honestly marked *after*.
- **One writer, every reader.** Only the publisher address (the deployer) can write; anyone can read on gnoweb or through query functions.
- **Runs itself.** A GitHub Actions job reads the site's public feed and writes new picks and results. It runs three times a day (09:20, 12:20, 18:20 KST; picks are published at 09:00 KST), triggered by pushes to the `tick` branch because GitHub's own cron did not fire for this new repository.

Hackathon: [Gnome Tavern Hackathon](https://dorahacks.io/hackathon/gnome-tavern/detail) (Gno.land × DoraHacks).

## Live

- Realm (Onyx testnet): https://onyx.testnets.gno.land/r/g1z7y9awq02eawye96vy43scg8xl8utvqgdnn3g5/pickledger
- Publisher address: `g1z7y9awq02eawye96vy43scg8xl8utvqgdnn3g5`
- First deployment (`/ledger`, 2026-12-15) is superseded: its pick links used a form gnoweb rejects, and realms cannot be edited, so the fixed version was deployed to `/pickledger`. The old realm stays on chain as it is.
- Demo video (95 s): https://github.com/jaekyung-ui/percentside-ledger/raw/main/docs/demo.mp4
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
realm/pickledger.gno    the realm
realm/pickledger_test.gno  unit tests
realm/gnomod.toml       module path (address filled in at deploy time)
scripts/chain.sh        import key from a secret, deploy once, then sync
scripts/sync.mjs        feed → Commit/Settle, append-only
.github/workflows/      test on every push; deploy + sync on pushes to main/tick
```

## Limitations

- Creation and scoring times for each pick are stated by the publisher; the chain proves *when the claim became public*, not the claim itself. The entry price window can be checked against any public price history.
- Picks from 2026-12-08 to the launch day were back-filled and are marked *after*, not as proofs.
- Testnet only. Picks are virtual; nothing here is an order or financial advice.

---

## 한국어 요약

**퍼센트사이드 픽 장부 — 고칠 수 없는 공개 기록을 Gno.land 블록체인에**

[퍼센트사이드](https://percentside.com)는 매일 아침 코인 단타 픽(가상 픽, 실제 주문·투자 권유 아님)을 공개하고 24시간 뒤에 채점하는 사이트예요. 처음부터 지켜 온 원칙은 "공개한 픽과 채점은 수정·삭제·소급하지 않는다"예요.

이 장부는 그 약속을 누구나 확인할 수 있게 만들어요.

- **추가만 가능:** 픽은 한 번만 기록하고, 결과도 한 번만 적어요. 고치는 기능과 지우는 기능이 아예 없어요.
- **블록체인 시각:** 픽마다 체인에 올라간 시각과 블록 번호가 함께 남아요.
- **"결과 전 기록" 표시:** 채점 시간(24시간)이 끝나기 전에 체인에 올라간 픽은 결과를 보고 고른 게 아니라는 뜻이에요. 장부가 픽마다 이걸 표시하고, 몇 개가 해당하는지 세어서 보여 줘요. 장부를 시작하기 전 픽(12월 8일~)은 나중에 몰아서 올린 것이라 "사후 기록"으로 정직하게 표시해요.
- **쓰기는 한 명, 읽기는 누구나:** 장부를 올린 주소만 기록할 수 있고, 누구나 gnoweb에서 볼 수 있어요.
- **자동 운영:** GitHub가 하루 3번(09:20, 12:20, 18:20) 퍼센트사이드 공개 픽을 읽어서 새 픽과 결과를 체인에 적어요.

**한계:** 픽 생성 시각과 채점 시각은 퍼센트사이드가 밝힌 값이에요. 체인이 증명하는 건 "그 내용이 언제 공개됐는가"예요. 테스트넷에서만 운영하고, 모든 픽은 가상이에요.
