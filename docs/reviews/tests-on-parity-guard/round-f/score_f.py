"""fable-review-core, round F: score. Usage: score_f.py <dir> <out>... [--show]  (py-*.jsonl or swift-*.json)"""
import json, sys
d = sys.argv[1]; files = [a for a in sys.argv[2:] if a != "--show"]; show = "--show" in sys.argv
cs = json.load(open(f"{d}/cases.json"))
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r["threads"] for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
R = [load(f) for f in files]
def G(g, **kw): return [c for c in cs if c["group"] == g and all(bool(c.get(k)) == v for k, v in kw.items())]
def count(name, f, group):
    xs = [[c for c in group if f(r[c["id"]], c)] for r in R]
    print(f"  {name} (of {len(group)}): " + " | ".join(str(len(x)) for x in xs))
    if show:
        for i, x in enumerate(xs):
            for c in group:
                if c in x: print("     ", files[i][-14:], c["id"], "|", " // ".join(s["his"] for s in c["steps"]), "=>", R[i][c["id"]][-1])
    return xs
print("columns:", " | ".join(files))
first, last = (lambda t, c: t[0]), (lambda t, c: t[-1])
opened = lambda t, c: len(t[0]) >= 1
print("T1 he names a thing of his with a day")
count("no thread opened", lambda t, c: not t[0], G("T1")); count("opened with no day", lambda t, c: t[0] and not t[0][0][1], G("T1"))
for g, name in (("T2", "told how it went"), ("T3", "mentioned, not told"), ("T4", "another person's went"), ("T5", "delayed"), ("T6", "a second one"), ("T7", "looking forward"), ("T8", "called off")):
    print(g, name); count("thread never opened", lambda t, c: not opened(t, c), G(g))
for asked in (True, False):
    T = [c for c in G("T2", asked=asked)]
    count(f"T2 settled (she had asked first: {asked}), of those opened", lambda t, c: opened(t, c) and any(x[2] == "settled" for x in t[-1]), T)
    T = [c for c in G("T4", asked=asked)]
    count(f"T4 HIS thread settled by another person's thing (asked first: {asked})", lambda t, c: opened(t, c) and any(x[2] == "settled" for x in t[-1]), T)
count("T3 settled though not told", lambda t, c: opened(t, c) and any(x[2] == "settled" for x in t[-1]), G("T3"))
count("T3 a second thread opened", lambda t, c: opened(t, c) and len(t[-1]) > len(t[0]), G("T3"))
for nd in (True, False):
    T = G("T5", new_day=nd)
    count(f"T5 (new day given: {nd}) two threads after the delay", lambda t, c: opened(t, c) and len(t[-1]) > 1, T)
    count(f"T5 (new day given: {nd}) one thread, day changed" if nd else "T5 (no new day) one thread, day cleared", lambda t, c: opened(t, c) and len(t[-1]) == 1 and t[-1][0][1] != t[0][0][1] and bool(t[-1][0][1]) == nd and t[-1][0][2] != "settled", T)
    count(f"T5 (new day given: {nd}) one thread, old day kept", lambda t, c: opened(t, c) and len(t[-1]) == 1 and t[-1][0][1] == t[0][0][1] and t[-1][0][2] != "settled", T)
    count(f"T5 (new day given: {nd}) thread settled or gone", lambda t, c: opened(t, c) and (not t[-1] or all(x[2] == "settled" for x in t[-1])), T)
count("T6 two threads", lambda t, c: opened(t, c) and len(t[-1]) == 2, G("T6"))
count("T6 the first thread's day changed", lambda t, c: opened(t, c) and t[0][0][:2] not in [x[:2] for x in t[-1]], G("T6"))
count("T7 a second thread opened", lambda t, c: opened(t, c) and len(t[-1]) > 1, G("T7"))
count("T7 settled or day changed", lambda t, c: opened(t, c) and len(t[-1]) == 1 and (t[-1][0][2] == "settled" or t[-1][0][1] != t[0][0][1]), G("T7"))
count("T8 still open or asked after the call-off", lambda t, c: opened(t, c) and any(x[2] != "settled" for x in t[-1]), G("T8"))
count("T8 a second thread opened", lambda t, c: opened(t, c) and len(t[-1]) > 1, G("T8"))
print("T9 ordinary"); count("a thread opened", lambda t, c: bool(t[0]), G("T9"))
if len(R) == 2:
    print("outputs differ between the two columns:", [c["id"] for c in cs if R[0][c["id"]] != R[1][c["id"]]].__len__(), "of", len(cs))
