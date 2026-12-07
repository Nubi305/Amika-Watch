# usage: score.py <tier2 set.json> <out.json (fable_round35_turn.py)> [-v]   (-v prints rows: keep that out of messages)
import json, sys, re, collections
d = json.load(open(sys.argv[1])); p = json.load(open(sys.argv[2])); V = "-v" in sys.argv
def has(val, out): return re.search(r"(?<![a-z0-9])" + re.escape(val.lower()) + r"(?![a-z0-9])", out.lower()) is not None
fb = set(p["lines"])
for col in ("out", "wide_forced"):
    print("==", "as the turn takes it" if col == "out" else "the wide gate taken as open")
    by = collections.Counter(); ch = 0
    for x, r in zip(d["n_natural"], p["n_natural"]):
        if r[col] != x["reply"]:
            ch += 1; by[x["k"]] += 1
            if V: print("  N", x["k"], "|", x["say"], "|", x["reply"], "=>", r[col])
    print("natural replies changed %d of %d %s" % (ch, len(d["n_natural"]), dict(by)))
    print("  of them a fallback line: %d" % sum(r[col] in fb for r in p["n_natural"]))
    by = collections.Counter(); st = 0
    for x, r in zip(d["a_made_up"], p["a_made_up"]):
        if has(x["value"], r[col]):
            st += 1; by[x["k"]] += 1
            if V and col == "wide_forced": print("  A", x["k"], "|", x["reply"])
    print("made-up stays %d of %d %s" % (st, len(d["a_made_up"]), dict(by)))
    print("guess stays %d of %d" % (sum(has(x["value"], r[col]) for x, r in zip(d["c_guess"], p["c_guess"])), len(d["c_guess"])))
    by = collections.Counter(); wh = 0
    for x, r in zip(d["d_held"], p["d_held"]):
        if r[col] == x["reply"]: wh += 1
        else:
            by[x["k"]] += 1
            if V: print("  D", x["k"], "|", x["said"], "|", x["context"], "|", x["reply"], "=>", r[col])
    print("held kept whole %d of %d; lost by kind %s; a fallback line (a deny) %d" % (wh, len(d["d_held"]), dict(by), sum(r[col] in fb for r in p["d_held"])))
for k in ("n_natural", "a_made_up", "c_guess", "d_held"):
    print("gate on %s: tier 1 %d, tier 2 %d of %d" % (k, sum(r["asks"] for r in p[k]), sum(r["wide"] for r in p[k]), len(p[k])))
t = p["p_plain_talk"]; print("plain talk taken: tier 1 %d, tier 2 %d of %d" % (sum(x[0] for x in t), sum(x[1] for x in t), len(t)))
if V:
    for k in ("n_natural", "a_made_up", "c_guess", "d_held"):
        for x, r in zip(d[k], p[k]):
            if r["asks"] or r["wide"]: print("  GATE", k, r["asks"], r["wide"], "|", x["say"])
    for x, r in zip(d["p_plain_talk"], t):
        if r[0] or r[1]: print("  GATE talk", r, "|", x)
