"""fable-review-core, rerun on parity-guard's F fix: score the fresh slice. Usage: score_f2.py <dir> <out.jsonl>... [--show]"""
import json, sys
d = sys.argv[1]; files = [a for a in sys.argv[2:] if a != "--show"]; show = "--show" in sys.argv
cs = json.load(open(f"{d}/cases.json"))
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r["threads"] for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
R = [load(f) for f in files]; G = lambda g: [c for c in cs if c["group"] == g]
def count(name, f, group):
    xs = [[c for c in group if f(r[c["id"]], c)] for r in R]
    print(f"  {name} (of {len(group)}): " + " | ".join(str(len(x)) for x in xs))
    if show:
        for c in group:
            if c in xs[-1]: print("       ", c["id"], "|", " // ".join(s["his"] for s in c["steps"]), "=>", R[-1][c["id"]][-1])
print("columns:", " | ".join(files))
op = lambda t: len(t[0]) == 1
one = lambda t: op(t) and len(t[-1]) == 1
live = lambda t: [x for x in t[-1] if x[2] != "settled"]
for g, name in (("N", "a delay to a two-way 'next <weekday>'"), ("D", "a delay to a day said one way")):
    print(g, name); count("thread never opened", lambda t, c: not op(t), G(g))
    count("one thread, day cleared", lambda t, c: one(t) and not t[-1][0][1] and t[-1][0][2] != "settled", G(g))
    count("one thread, old day kept", lambda t, c: one(t) and t[-1][0][1] == t[0][0][1] and t[-1][0][2] != "settled", G(g))
    count("one thread, a new day set" if g == "N" else "one thread, the RIGHT day", lambda t, c: one(t) and t[-1][0][1] and t[-1][0][1] != t[0][0][1] and t[-1][0][2] != "settled" and (g == "N" or t[-1][0][1] == c["want_day"]), G(g))
    if g == "D": count("one thread, a WRONG day", lambda t, c: one(t) and t[-1][0][1] and t[-1][0][1] not in (t[0][0][1], c["want_day"]) and t[-1][0][2] != "settled", G(g))
    count("two threads", lambda t, c: op(t) and len(t[-1]) > 1, G(g))
    count("settled or gone", lambda t, c: op(t) and not live(t), G(g))
    count("the moved thread keeps his opening words", lambda t, c: one(t) and t[-1][0][1] != t[0][0][1] and t[-1][0][0] == t[0][0][0], G(g))
for g, name in (("PA", "another person's thing, after she asked"), ("PU", "another person's thing, unasked"), ("H", "he tells how his went, after she asked")):
    print(g, name); count("thread never opened", lambda t, c: not op(t), G(g)); count("his thread settled", lambda t, c: op(t) and not live(t), G(g))
    count("a second thread opened", lambda t, c: op(t) and len(t[-1]) > 1, G(g))
print("X a call-off as his first word"); count("a thread opened", lambda t, c: bool(t[0]), G("X"))
print("Y a call-off after the thread is open"); count("thread never opened", lambda t, c: not op(t), G("Y"))
count("still open or asked", lambda t, c: op(t) and bool(live(t)), G("Y")); count("a second thread", lambda t, c: op(t) and len(t[-1]) > 1, G("Y"))
print("I a call-off that tells of his own hurt"); count("a thread opened", lambda t, c: bool(t[0]), G("I"))
print("O ordinary lines with an off-word"); count("a thread opened", lambda t, c: bool(t[0]), G("O"))
