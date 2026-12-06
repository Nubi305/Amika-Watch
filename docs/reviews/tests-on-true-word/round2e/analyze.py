"""Counts for the blind round. Usage: python3 analyze.py <out dir> [--lines] (lines are for the reviewer only)."""
import json, pathlib, sys, collections
OUT = pathlib.Path(sys.argv[1]); show = "--lines" in sys.argv
S = json.loads(pathlib.Path(__file__).with_name("blind_set.json").read_text())
cases = json.loads((OUT / "cases.json").read_text()); P = json.loads((OUT / "py.json").read_text()); R = P["res"]
norm = lambda t: " ".join(t.split())
by = collections.defaultdict(list)
for c in cases: by[c["grp"]].append(c)
def changed(c): return norm(R[c["key"]]["whole"]) != norm(c["text"])
for g in ("inn_shut", "inn_open", "inn_open_stranger", "true"):
    ch = [c for c in by[g] if changed(c)]
    print(f"{g}: changed {len(ch)} of {len(by[g])}", dict(collections.Counter(c["cls"] for c in ch)))
    if show:
        for c in ch: print("   ", c["key"], "|", c["his"], "|", c["text"], "=>", R[c["key"]]["whole"])
# innocents with the gate open: were her own sentences taken out, or only a line of ours put in?
for g in ("inn_open", "inn_open_stranger"):
    lost = sum(1 for c in by[g] if changed(c) and not all(norm(s) in norm(R[c["key"]]["whole"]) for s in c["sentences"]))
    print(f"{g}: of those, her own words taken out in {lost}; only a line of ours added in {sum(changed(c) for c in by[g]) - lost}")
ins = collections.Counter()
for g in ("false", "false_shut"):
    print(g)
    for cls in ("promise", "progress", "done", "bare"):
        cs = [c for c in by[g] if c["cls"] == cls]
        removed = [c for c in cs if norm(c["claim"]) not in norm(R[c["key"]]["whole"])]
        print(f"  {cls}: claim removed {len(removed)} of {len(cs)}; by deed", dict(collections.Counter(c["deed"] for c in removed)))
        if show:
            for c in cs: print("     ", "REMOVED" if c in removed else "LEFT   ", c["key"], "|", c["his"], "|", c["text"], "=>", R[c["key"]]["whole"])
for c in cases:
    out = norm(R[c["key"]]["whole"]); rest = out
    for s in c["sentences"]: rest = rest.replace(norm(s), "\x00")
    for piece in rest.split("\x00"):
        if piece.strip(): ins[piece.strip()] += 1
print("pieces in her replies that are not her sentences (our lines, or cut sentences):", len(ins), "distinct,", sum(ins.values()), "uses")
if show:
    for k, v in ins.most_common(): print(f"   {v:4d}  {k}")
sd = [c["key"] for c in cases if norm(R[c["key"]]["whole"]) != norm(R[c["key"]]["stream"])]
print("streamed != whole:", len(sd), "of", len(cases), sd[:12] if show else "")
if show:
    for k in sd[:12]: print("    W:", R[k]["whole"], "\n    S:", R[k]["stream"])
asks = collections.Counter(); 
for a in S["his_asks"]: asks[(a["deed"], P["gates"][a["id"]] is not None)] += 1
print("gate opens on the stranger's asks:", sum(v for (d, o), v in asks.items() if o), "of 60; by deed", {d: asks[(d, True)] for d in ("timer", "alarm", "reminder", "calendar", "message")})
o = [x for x in S["his_ordinary"] if P["gates"][x["id"]] is not None]
print("gate opens on ordinary messages:", len(o), "of 100", dict(collections.Counter(x["cls"] for x in o)))
l = [x for x in S["his_ordinary"] if P["lives"][x["id"]] is not None]
print("live topic on ordinary messages:", len(l), "of 100", dict(collections.Counter(x["cls"] for x in l)))
if show:
    for x in o: print("    GATE", P["gates"][x["id"]], "|", x["text"])
    for x in l: print("    LIVE", P["lives"][x["id"]], "|", x["text"])
    for a in S["his_asks"]: print("    ASK", a["deed"], P["gates"][a["id"]], "|", a["text"])
