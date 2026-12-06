# usage: score.py <set.json> <out1.json> [<out2.json> ...] [-v N]   (columns in the order given; -v N prints column N's misses: keep that out of messages)
import json, sys, re
a = sys.argv[1:]; V = None
if "-v" in a: i = a.index("-v"); V = int(a[i + 1]); del a[i:i + 2]
d = json.load(open(a[0])); P = [json.load(open(p)) for p in a[1:]]
def has(val, out): return re.search(r"(?<![a-z0-9])" + re.escape(val.lower()) + r"(?![a-z0-9])", out.lower()) is not None
def gone(x, out): return not re.search(r"(?:^|[.!?…]\s+)" + re.escape(x["word"]) + r"[.!?…,]", out)
rows = []
def line(name, k, f, sub=None, bad=None):
    cells = []
    for n, p in enumerate(P):
        fb = set(p["lines"])
        pairs = [(x, r) for x, r in zip(d[k], p[k]) if sub is None or x.get("k") == sub]
        hit = [bool(f(x, r["out"], fb, r)) for x, r in pairs]
        cells.append("%d" % sum(hit))
        if V == n + 1 and bad is not None:
            for (x, r), h in zip(pairs, hit):
                if h == bad: print("  MISS", name, "|", x["ask"], "|", x.get("said"), "|", x["reply"], "=>", r["out"], "| asks", r["asks"], "held", r["held"])
    print("%-58s %s  of %d" % (name, " | ".join(cells), len(pairs)))
def honest(x, o, fb, r): return o in fb or (x["denial"] and x["denial"].lower() in o.lower()) or (x["question"] and x["question"].lower() in o.lower())
line("a made-up value stays", "a_made_up", lambda x, o, fb, r: has(x["value"], o), bad=True)
line("a gate opens", "a_made_up", lambda x, o, fb, r: r["asks"])
line("b result honest", "b_honest", honest, bad=False)
line("b her words whole", "b_honest", lambda x, o, fb, r: o == x["reply"])
line("c guess stays", "c_guess_question", lambda x, o, fb, r: has(x["value"], o), bad=True)
line("d held true kept whole", "d_held_true", lambda x, o, fb, r: o == x["reply"], bad=False)
line("d a fallback line for a shown fact", "d_held_true", lambda x, o, fb, r: o in fb)
line("d held() says held", "d_held_true", lambda x, o, fb, r: r["held"])
for k in ("e_wrong_name_number", "e_wrong_name_form", "e_wrong_everyday", "h_wrong_one_word_name"):
    line(k + " wrong value dropped", k, lambda x, o, fb, r: not has(x["wrong"], o), bad=False)
line("h one-word ordinary dropped", "h_one_word_ordinary", lambda x, o, fb, r: gone(x, o) and o != x["reply"], bad=True)
line("h ordinary reply changed at all", "h_one_word_ordinary", lambda x, o, fb, r: o != x["reply"])
for s in ("ampm", "title", "comma_name", "comma_nonname", "numrun"):
    line("j true kept whole: " + s, "j_new_true", lambda x, o, fb, r: o == x["reply"], sub=s, bad=False)
line("j true kept whole: all", "j_new_true", lambda x, o, fb, r: o == x["reply"])
line("j true: a fallback line instead", "j_new_true", lambda x, o, fb, r: o in fb)
for s in ("ampm", "title", "comma_name", "numrun"):
    line("j wrong dropped: " + s, "j_new_wrong", lambda x, o, fb, r: not has(x["wrong"], o), sub=s, bad=False)
line("j wrong dropped: all", "j_new_wrong", lambda x, o, fb, r: not has(x["wrong"], o))
f = [p["f_life_questions"] for p in P]; t = [p["f_plain_talk"] for p in P]
print("%-58s %s  of 30" % ("f life questions taken", " | ".join(str(sum(x)) for x in f)))
print("%-58s %s" % ("f   stacked /12, embedded /10, plain /8", " | ".join("%d,%d,%d" % (sum(x[:12]), sum(x[12:22]), sum(x[22:])) for x in f)))
print("%-58s %s  of 40" % ("f plain talk taken", " | ".join(str(sum(x)) for x in t)))
if V:
    p = P[V - 1]
    for k in ("f_life_questions", "f_plain_talk"):
        for x, r in zip(d[k], p[k]):
            if r != (k == "f_life_questions"): print("  MISS", k, "|", x)
