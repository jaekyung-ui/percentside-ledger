// Copies PercentSide's public picks (https://percentside.com/api/ledger) to the Gno.land realm.
// Append-only: it only ever calls Commit (new pick) and Settle (first result). Nothing is edited.
// Env: PKG (gno.land/r/<addr>/ledger), RPC, CHAIN, KEY, GNO_HOME, KEY_PASS, FEED, MAX_TX
import { execFileSync } from "node:child_process";

const { PKG, RPC, CHAIN, KEY, GNO_HOME, KEY_PASS } = process.env;
const FEED = process.env.FEED || "https://percentside.com/api/ledger";
const MAX_TX = Number(process.env.MAX_TX || 40);
for (const [k, v] of Object.entries({ PKG, RPC, CHAIN, KEY, GNO_HOME, KEY_PASS })) if (!v) { console.error(`missing env ${k}`); process.exit(2); }

const x100 = (v) => Math.round(Number(v) * 100);
const sec = (iso) => Math.floor(Date.parse(iso) / 1000);

function qeval(expr) {
  const out = execFileSync("gnokey", ["query", "vm/qeval", "-data", `${PKG}.${expr}`, "-remote", RPC], { encoding: "utf8" });
  const m = out.match(/data:\s*\(([\s\S]*?)\s+(string|int|bool)\)/);
  if (!m) throw new Error("unexpected qeval output: " + out.slice(0, 200));
  return m[2] === "string" ? JSON.parse(m[1]) : m[1];
}

function call(func, args) {
  const a = ["maketx", "call", "-pkgpath", PKG, "-func", func];
  for (const v of args) a.push("-args", String(v));
  a.push("-gas-fee", "100000ugnot", "-gas-wanted", "10000000", "-max-deposit", "2000000ugnot",
    "-broadcast", "-chainid", CHAIN, "-remote", RPC, "-home", GNO_HOME, "-insecure-password-stdin", KEY);
  const out = execFileSync("gnokey", a, { input: KEY_PASS + "\n", encoding: "utf8" });
  const h = out.match(/HEIGHT:\s*(\d+)/i);
  return h ? h[1] : "?";
}

async function getFeed() { // runner DNS sometimes fails once (EAI_AGAIN) — retry a few times
  for (let i = 1; ; i++) {
    try { const r = await fetch(FEED, { headers: { "user-agent": "percentside-ledger-sync" } }); if (r.ok) return await r.json(); throw new Error("HTTP " + r.status); }
    catch (e) { if (i >= 4) throw e; console.log(`feed: ${e.message || e} — retry ${i}`); await new Promise((r) => setTimeout(r, 5000 * i)); }
  }
}
const feed = await getFeed();
if (!Array.isArray(feed.picks)) throw new Error("feed has no picks");
const state = readState();
console.log(`feed ${feed.picks.length} picks, chain ${state.size} picks`);

function readState() {
  const m = new Map();
  for (const s of String(qeval("State()")).split(",").filter(Boolean)) { const [id, st] = s.split(":"); m.set(Number(id), st); }
  return m;
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The public RPC sometimes answers "request timeout" although the tx still lands.
// After any error, re-read the chain: if the write is there, go on; if not, try once more; then stop
// (the next run in 10 minutes continues from the chain state, and the realm rejects duplicates anyway).
async function write(func, args, id, want) {
  for (let attempt = 1; attempt <= 2; attempt++) {
    try { return call(func, args); } catch (e) {
      const msg = String(e.stderr || e.message || e).split("\n").find((l) => /Data:|panic|error/i.test(l)) || "error";
      console.log(`${func} ${id}: ${msg.trim()} — checking chain`);
      for (let k = 0; k < 4; k++) {
        await sleep(8000);
        if (readState().get(id) === want || (want === "o" && readState().get(id) === "s")) return "confirmed";
      }
    }
  }
  return null;
}

let n = 0;
const done = [];
let stopped = "";
for (const p of [...feed.picks].sort((a, b) => a.id - b.id)) {
  if (n >= MAX_TX || stopped) break;
  if (!state.has(p.id)) {
    const h = await write("Commit", [p.id, p.pickDate, p.market, p.name, p.direction, x100(p.targetPct), x100(p.stopPct), x100(p.probWin), p.holdHours, sec(p.createdAt)], p.id, "o");
    if (!h) { stopped = `commit ${p.id} not confirmed`; break; }
    state.set(p.id, "o"); n++; done.push(`commit ${p.id} @${h}`);
  }
  if (n >= MAX_TX) break;
  if (p.result && state.get(p.id) === "o") {
    const h = await write("Settle", [p.id, p.result.outcome, x100(p.result.returnPct), sec(p.result.scoredAt)], p.id, "s");
    if (!h) { stopped = `settle ${p.id} not confirmed`; break; }
    state.set(p.id, "s"); n++; done.push(`settle ${p.id} ${p.result.outcome} @${h}`);
  }
}
console.log(done.length ? done.join("\n") : "nothing new");
if (stopped) console.log(`stopped early: ${stopped} (RPC trouble; next run continues)`);
console.log(`chain now: ${qeval("Count()")} picks`);
