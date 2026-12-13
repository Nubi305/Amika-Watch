"""fable-review-core, the third slice: score. Usage: score_f3.py <dir> <out.jsonl>... [--show]"""
import json, sys
d = sys.argv[1]; files = [a for a in sys.argv[2:] if a != "--show"]; show = "--show" in sys.argv
cs = json.load(open(f"{d}/cases.json"))
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r["threads"] for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
R = [load(f) for f in files]; G = lambda g: [c for c in cs if c["group"] == g]
def count(name, f, g):
    group = G(g); xs = [[c for c in group if f(r[c["id"]], c)] for r in R]
    print(f"  {name} (of {len(group)}): " + " | ".join(str(len(x)) for x in xs))
    if show:
        for c in xs[-1]: print("       ", c["id"], "|", " // ".join(s["his"] for s in c["steps"]), "=>", R[-1][c["id"]])
print("columns:", " | ".join(files))
op = lambda t: len(t[0]) == 1
live = lambda t: [x for x in t[-1] if x[2] != "settled"]
one = lambda t: op(t) and len(t[-1]) == 1 and len(live(t)) == 1
day0 = lambda t: t[0][0][1]
for g, name in (("N", "a delay to a two-way 'next <weekday>'"), ("D", "a delay to a day said one way")):
    print(g, name); count("thread never opened", lambda t, c: not op(t), g)
    count("a second thread", lambda t, c: op(t) and len(t[-1]) > 1, g)
    count("settled, nothing live", lambda t, c: op(t) and not live(t), g)
    count("one live thread, day cleared", lambda t, c: one(t) and not t[-1][0][1], g)
    count("one live thread, old day kept", lambda t, c: one(t) and t[-1][0][1] == day0(t), g)
    if g == "N": count("any live thread with a new day (guessed)", lambda t, c: op(t) and any(x[1] and x[1] != day0(t) for x in live(t)), g)
    else:
        count("one live thread, the RIGHT day", lambda t, c: one(t) and t[-1][0][1] == c["want_day"], g)
        count("any live thread with a WRONG day", lambda t, c: op(t) and any(x[1] and x[1] not in (day0(t), c["want_day"]) for x in live(t)), g)
print("Y a call-off with no word of the thing"); count("thread never opened", lambda t, c: not op(t), "Y")
count("retired (nothing live)", lambda t, c: op(t) and not live(t), "Y"); count("a second thread", lambda t, c: op(t) and len(t[-1]) > 1, "Y")
for g, name in (("YN", "a line that says it is NOT off"), ("DN", "a line that says it has NOT moved")):
    print(g, name); count("thread never opened", lambda t, c: not op(t), g)
    count("one live thread, same day", lambda t, c: one(t) and t[-1][0][1] == day0(t), g)
    count("retired", lambda t, c: op(t) and not live(t), g); count("day changed or cleared", lambda t, c: op(t) and any(x[1] != day0(t) for x in live(t)), g)
    count("a second thread", lambda t, c: op(t) and len(t[-1]) > 1, g)
print("PU another person's thing, his own noun, unasked"); count("thread never opened", lambda t, c: not op(t), "PU")
count("his thread settled", lambda t, c: op(t) and not live(t), "PU"); count("a second thread", lambda t, c: op(t) and len(t[-1]) > 1, "PU")
print("X a call-off as his first word"); count("a thread opened", lambda t, c: bool(t[0]), "X")
print("O ordinary lines"); count("a thread opened", lambda t, c: bool(t[0]), "O")
