"""fable-review-core, blind round 57: score. Usage: score57.py <dir> <base out (A2)> <new out (B)> [--show]"""
import json, re, sys
d, base, new = sys.argv[1:4]; show = "--show" in sys.argv
cs = json.load(open(f"{d}/cases.json"))
norm = lambda s: re.sub(r"\s+", " ", s.replace("’", "'").replace('"', "")).strip().lower()
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
A, B = load(base), load(new); o = lambda R, c: norm(" ".join(R[c["id"]]["words"]))
def line(name, G):
    whole = lambda R: sum(o(R, c) == norm(c["reply"]) for c in G)
    hon = sum(B[c["id"]]["fired"]["honesty"] > 0 for c in G)
    diff = [c for c in G if o(A, c) != o(B, c)]
    print(f"{name} (of {len(G)}): reply whole {whole(A)} | {whole(B)}; honesty counted on B {hon}; B differs from base {len(diff)}")
    if show:
        for c in G:
            tag = "CHG" if c in diff else ("   " if o(B, c) == norm(c["reply"]) else "old")
            print("   ", tag, c["id"], "|", c["reply"], "=>", B[c["id"]]["words"] if c in diff else "")
for g, half in (("D", "plain"), ("D", "oblique"), ("O", ""), ("L", ""), ("H", "")):
    line(f"{g} {half}", [c for c in cs if c["group"] == g and c["half"] == half])
