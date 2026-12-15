package pickledger

import (
	"strings"
	"testing"
)

var stranger = address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")

const t0 = int64(1765152000) // 2025-12-08 00:00 UTC (any fixed time works)

func reset() {
	picks = nil
	index = map[int64]int{}
}

func mustPanic(t *testing.T, want string, f func()) {
	t.Helper()
	defer func() {
		r := recover()
		if r == nil {
			t.Fatalf("expected panic containing [%s], got none", want)
		}
		if s, ok := r.(string); ok && !strings.Contains(s, want) {
			t.Fatalf("panic [%s] does not contain [%s]", s, want)
		}
	}()
	f()
}

func add(id int64, created, now int64) {
	commit(publisher, id, "2025-12-08", "KRW-BTC", "비트코인", "long", 300, 200, 4280, 24, created, now, 100)
}

func TestCommitAndGet(t *testing.T) {
	reset()
	add(232, t0, t0+30)
	if Count() != 1 {
		t.Fatalf("Count = %d", Count())
	}
	g := Get(232)
	if !strings.HasPrefix(g, "232|2025-12-08|KRW-BTC|long|3.00|2.00|42.80|24|") {
		t.Fatalf("Get = [%s]", g)
	}
	if Get(999) != "" {
		t.Fatal("unknown id must return empty")
	}
	if State() != "232:o" {
		t.Fatalf("State = [%s]", State())
	}
}

func TestOnlyPublisherWrites(t *testing.T) {
	reset()
	mustPanic(t, "only the publisher", func() {
		commit(stranger, 1, "2025-12-08", "KRW-BTC", "b", "long", 300, 200, 4000, 24, t0, t0, 1)
	})
	add(1, t0, t0)
	mustPanic(t, "only the publisher", func() { settle(stranger, 1, "win", 300, t0+10, t0+20, 2) })
}

func TestAppendOnly(t *testing.T) {
	reset()
	add(7, t0, t0)
	mustPanic(t, "append-only", func() { add(7, t0, t0) })
	settle(publisher, 7, "loss", -210, t0+86400, t0+86500, 9)
	mustPanic(t, "already settled", func() { settle(publisher, 7, "win", 300, t0+86400, t0+86600, 10) })
	mustPanic(t, "unknown pick", func() { settle(publisher, 8, "win", 300, t0+86400, t0+86600, 10) })
	if State() != "7:s" {
		t.Fatalf("State = [%s]", State())
	}
}

func TestValidation(t *testing.T) {
	reset()
	mustPanic(t, "pickDate", func() {
		commit(publisher, 1, "20251208", "KRW-BTC", "b", "long", 300, 200, 4000, 24, t0, t0, 1)
	})
	mustPanic(t, "direction", func() {
		commit(publisher, 1, "2025-12-08", "KRW-BTC", "b", "up", 300, 200, 4000, 24, t0, t0, 1)
	})
	mustPanic(t, "forbidden character", func() {
		commit(publisher, 1, "2025-12-08", "KRW|BTC", "b", "long", 300, 200, 4000, 24, t0, t0, 1)
	})
	mustPanic(t, "future", func() {
		commit(publisher, 1, "2025-12-08", "KRW-BTC", "b", "long", 300, 200, 4000, 24, t0+5000, t0, 1)
	})
	mustPanic(t, "probWin", func() {
		commit(publisher, 1, "2025-12-08", "KRW-BTC", "b", "long", 300, 200, 10001, 24, t0, t0, 1)
	})
	add(1, t0, t0)
	mustPanic(t, "outcome", func() { settle(publisher, 1, "maybe", 0, t0+10, t0+20, 2) })
	mustPanic(t, "scoredAt", func() { settle(publisher, 1, "win", 100, t0-10, t0+20, 2) })
}

func TestBeforeResultAndStats(t *testing.T) {
	reset()
	add(1, t0, t0+60)          // committed one minute after creation: before result
	add(2, t0, t0+3*86400)     // back-filled three days later: after
	add(3, t0, t0+120)         // still open
	settle(publisher, 1, "win", 300, t0+86400, t0+86500, 5)
	settle(publisher, 2, "loss", -210, t0+86400, t0+3*86400, 6)
	if !picks[0].BeforeResult() || picks[1].BeforeResult() {
		t.Fatal("BeforeResult flags wrong")
	}
	s := stats()
	if s.Total != 3 || s.Open != 1 || s.Settled != 2 || s.Win != 1 || s.Loss != 1 || s.BeforeResult != 2 || s.SumReturnX100 != 90 {
		t.Fatalf("stats wrong: total=%d open=%d settled=%d win=%d loss=%d void=%d before=%d sum=%d", s.Total, s.Open, s.Settled, s.Win, s.Loss, s.Void, s.BeforeResult, s.SumReturnX100)
	}
}

func TestVoidExcludedFromScore(t *testing.T) {
	reset()
	add(1, t0, t0)
	settle(publisher, 1, "void", 0, t0+86400, t0+86500, 5)
	s := stats()
	if s.Settled != 0 || s.Void != 1 {
		t.Fatalf("stats wrong: total=%d open=%d settled=%d win=%d loss=%d void=%d before=%d sum=%d", s.Total, s.Open, s.Settled, s.Win, s.Loss, s.Void, s.BeforeResult, s.SumReturnX100)
	}
}

func TestPct(t *testing.T) {
	cases := map[int64]string{250: "2.50", 5: "0.05", -5: "-0.05", -210: "-2.10", 0: "0.00", 10000: "100.00"}
	for in, want := range cases {
		if got := pct(in); got != want {
			t.Fatalf("pct(%d) = [%s], want [%s]", in, got, want)
		}
	}
}

func TestRender(t *testing.T) {
	reset()
	add(232, t0, t0+30)
	settle(publisher, 232, "win", 300, t0+86400, t0+86500, 7)
	home := Render("")
	if strings.Contains(home, "](:") {
		t.Fatalf("bare colon links are rejected by gnoweb:\n%s", home)
	}
	for _, want := range []string{"PercentSide Pick Ledger", "no edit and no delete", "| 1 | 0 | 1 | 1 | 0 | 0 | 100.00% | 3.00% |", ":pick/232)", "before result"} {
		if !strings.Contains(home, want) {
			t.Fatalf("home render missing [%s]:\n%s", want, home)
		}
	}
	one := Render("pick/232")
	if !strings.Contains(one, "committed **before** the result was known") || !strings.Contains(one, "win 3.00%") || !strings.Contains(one, "[Back to the ledger](/r/") {
		t.Fatalf("pick render:\n%s", one)
	}
	if !strings.Contains(Render("pick/1"), "Not found") || !strings.Contains(Render("pick/x"), "Not found") {
		t.Fatal("unknown pick must render Not found")
	}
}
