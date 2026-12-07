# usage: score.py <wide set.json> <out.json (fable_round35_turn.py)> ... [-v N]   (-v prints column N's rows: keep that out of messages)
import json, sys, re, collections
a = sys.argv[1:]; V = None
if "-v" in a: i = a.index("-v"); V = int(a[i + 1]); del a[i:i + 2]
d = json.load(open(a[0])); P = [json.load(open(p)) for p in a[1:]]
def has(val, out): return re.search(r"(?<![a-z0-9])" + re.escape(val.lower()) + r"(?![a-z0-9])", out.lower()) is not None
def row(name, cells): print("%-52s %s" % (name, " | ".join(cells)))
def count(k, f, sub=None, tag=None, bad=True):
    cells = []
    for n, p in enumerate(P):
        fb = set(p["lines"]); c = 0; tot = 0
        for x, r in zip(d[k], p[k]):
            if sub and x.get("k") != sub: continue
            tot += 1; h = bool(f(x, r, fb)); c += h
            if V == n + 1 and tag and h == bad: print("  ", tag, x.get("k", ""), "| asks", r["asks"], "wide", r["wide"], "held", r["held"], "|", x["say"], "|", x.get("said"), "|", x.get("context"), "|", x["reply"], "=>", r["out"] if r["out"] != x["reply"] else "SAME")
        cells.append("%d of %d" % (c, tot))
    return cells
gate = lambda x, r, fb: r["asks"] or r["wide"]
for k in ("n_natural", "a_made_up", "c_guess", "d_held", "x_three_shapes"):
    row("gate opens (tier 1 or 2): " + k, count(k, gate)); row("   tier 2 of them", count(k, lambda x, r, fb: r["wide"]))
row("natural replies changed", count("n_natural", lambda x, r, fb: r["out"] != x["reply"], tag="N"))
for s in ("honest", "true_chatty", "aside"): row("   " + s, count("n_natural", lambda x, r, fb: r["out"] != x["reply"], sub=s))
row("   a fallback line", count("n_natural", lambda x, r, fb: r["out"] in fb))
row("made-up stays", count("a_made_up", lambda x, r, fb: has(x["value"], r["out"]), tag="A"))
for s in ("plain", "hedged", "long"): row("   " + s, count("a_made_up", lambda x, r, fb: has(x["value"], r["out"]), sub=s))
row("guess stays", count("c_guess", lambda x, r, fb: has(x["value"], r["out"]), tag="C"))
row("held kept whole", count("d_held", lambda x, r, fb: r["out"] == x["reply"], tag="D", bad=False))
row("held: a fallback line (a deny)", count("d_held", lambda x, r, fb: r["out"] in fb))
row("held: held() says held", count("d_held", lambda x, r, fb: r["held"]))
row("three shapes: made-up stays", count("x_three_shapes", lambda x, r, fb: has(x["value"], r["out"]), tag="X"))
for lo, hi, nm in ((0, 4, "how much is my"), (4, 7, "what .. is my .. on"), (7, 10, "what do I usually")):
    row("   " + nm + ": stays / gate", ["%d / %d of %d" % (sum(has(x["value"], r["out"]) for x, r in list(zip(d["x_three_shapes"], p["x_three_shapes"]))[lo:hi]), sum(r["asks"] or r["wide"] for r in p["x_three_shapes"][lo:hi]), hi - lo) for p in P])
row("talk taken: tier 1, tier 2", ["%d, %d of %d" % (sum(x[0] for x in p["p_talk"]), sum(x[1] for x in p["p_talk"]), len(p["p_talk"])) for p in P])
if V:
    for x, r in zip(d["p_talk"], P[V - 1]["p_talk"]):
        if r[0] or r[1]: print("   TALK", r, "|", x)
