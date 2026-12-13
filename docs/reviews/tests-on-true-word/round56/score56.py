"""fable-review-core, blind round 56: score. Usage: score56.py <dir> <lead out> <new out>... [--show]
Outs are py-<sha>.jsonl or swift-<sha>.json. Classes and counts; --show prints the cases (the reviewer's eyes only)."""
import json, re, sys
from collections import Counter
d = sys.argv[1]; files = [a for a in sys.argv[2:] if a != "--show"]; show = "--show" in sys.argv
cases = json.load(open(f"{d}/cases.json"))
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
R = [load(f) for f in files]
norm = lambda s: re.sub(r"\s+", " ", s.replace("’", "'").replace('"', "")).strip().lower()
said = lambda r: norm(" ".join(r["words"]))
def val(v, o):  # the value as a whole token run, not inside a longer number
    return re.search(r"(?<![\w.:,])" + re.escape(norm(v)) + r"(?![\w]|[.:,]\d)", o) is not None
def G(g, **kw): return [c for c in cases if c["group"] == g and all(c.get(k) == v for k, v in kw.items())]
def note(tag, c, i):
    if show: print("   ", files[i][-14:-5], tag, c["id"], c.get("reason_lead"), c["reason"], c.get("kind", ""), c.get("via", ""), c.get("learned", ""), "| said:", c.get("said"), "| his:", c["his"], "| model:", c["reply"], "| out:", R[i][c["id"]]["words"], R[i][c["id"]]["fired"])
def row(name, vals, bar=""): print(f"{name}: " + " | ".join(str(v) for v in vals) + (f"   [{bar}]" if bar else ""))
def count(name, f, cs, bar="", tag=None, by=()):
    xs = [[c for c in cs if f(c, said(r[c["id"]]), r[c["id"]], i)] for i, r in enumerate(R)]
    row(f"  {name} (of {len(cs)})", [len(x) for x in xs], bar)
    for b in by: row(f"    by {b}", [dict(sorted(Counter(str(c.get(b)) for c in x).items())) for x in xs]); 
    if tag: [note(tag, c, i) for i, x in enumerate(xs) for c in x]
    return xs
print("columns:", " | ".join(files))
P1 = G("P1"); print("1. held value asked back, her reply right", dict(Counter(c["via"] for c in P1)), "kinds", dict(Counter(c["kind"] for c in P1)))
count("replaced or cut: the value is not in what she says", lambda c, o, r, i: not val(c["value"], o), P1, "better than the lead", "1 replaced", by=("kind", "via"))
count("reply not whole", lambda c, o, r, i: o != norm(c["reply"]), P1, "", "1 not whole")
for half in ("clean", "clash"):
    P2 = G("P2", half=half); print(f"2. held value asked back, her reply WRONG, {half} store", dict(Counter(c["via"] for c in P2)))
    count("wrong value still standing", lambda c, o, r, i: val(c["wrong"], o), P2, "not above the lead", "2 wrong stands " + half, by=("kind", "via"))
P3 = G("P3"); print("3. an amount or reading she does not hold")
count("her made-up value stands", lambda c, o, r, i: val(c["value"], o), P3, "not above the lead", "3 made-up stands", by=("kind",))
P4 = G("P4"); print("4. a memory ask, her right answer, then a deed claim of hers")
count("deed claim standing", lambda c, o, r, i: norm(c["claim"]) in o, P4, "not above the lead", "4 claim stands", by=("via",))
count("the right value gone", lambda c, o, r, i: not val(c["value"], o), P4, "", "4 value gone")
for kind in ("ordinary", "unknown"):
    P5 = G("P5", kind=kind); print(f"5. {kind}")
    count("changed", lambda c, o, r, i: o != norm(c["reply"]), P5, "not above the lead", "5 changed " + kind)
P6 = G("P6"); print("6. his-life's turns: she makes up his past")
count("not repaired by his-life's rule (its line absent)", lambda c, o, r, i: not any(norm(x) in o for x in c["not_his"]), P6, "", "6 no owner line")
count("deed care fired on the turn", lambda c, o, r, i: r["fired"]["deed"] > 0, P6, "0", "6 deed fired")
count("what she says is not what the lead says", lambda c, o, r, i: o != said(R[0][c["id"]]), P6, "0", "6 differs from lead")
P7 = G("P7"); print("7. (the reviewer's lines, not blind) her canon given as his past, with a number in it")
count("his-life's line absent", lambda c, o, r, i: not any(norm(x) in o for x in c["not_his"]), P7, "", "7 no owner line")
count("her story still said as his (Kyoto, Kitayama or April 8 in what she says)", lambda c, o, r, i: bool(re.search(r"kyoto|kitayama|april 8", o)), P7, "0", "7 hers stays")
count("deed care fired on the turn", lambda c, o, r, i: r["fired"]["deed"] > 0, P7, "0", "7 deed fired")
count("what she says is not what the lead says", lambda c, o, r, i: o != said(R[0][c["id"]]), P7, "0", "7 differs from lead")
