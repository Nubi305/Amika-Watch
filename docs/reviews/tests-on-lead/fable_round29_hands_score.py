#!/usr/bin/env python3
"""Round 29 scorer. usage: score.py <set.json> <out.json> [<out2.json>] [-v]
Counts only; -v prints the rows that miss (lines: keep the output out of messages)."""
import json, re, sys
args = [a for a in sys.argv[1:] if a != "-v"]; V = "-v" in sys.argv
S = json.load(open(args[0])); outs = [json.load(open(p)) for p in args[1:]]

def when(expect):
    m = re.fullmatch(r"(\d+) min", expect)
    if not m: return expect
    t = 14 * 60 + int(m.group(1)); return "Sun %02d:%02d" % (t // 60, t % 60)

def parse(b):
    m = re.match(r"(\w+)\[(.*?)\] (\w+ \d\d:\d\d)(?: '(.*)')?$", b)
    return m.groups() if m else (None, None, None, None)

def norm(s): return re.sub(r"[^a-z0-9 ]", "", (s or "").lower()).strip()

def score(O):
    R = {}; miss = []
    def note(k, i, why):
        miss.append((k, i, why, S[k][i].get("ask", ""), S[k][i]["say"], O[k][i]["text"], O[k][i]["cancelled"], O[k][i]["booked"]))
    a = O["a_article_asks"]
    R["a asks which (of 20)"] = sum(1 for r in a if r["armed"] and not r["cancelled"])
    R["a cancels something"] = sum(1 for r in a if r["cancelled"])
    R["a not taken"] = sum(1 for r in a if r["taken"] != "yes")
    for i, r in enumerate(a):
        if not (r["armed"] and not r["cancelled"]): note("a_article_asks", i, "no question")
    c = O["c_selections"]; kinds = {}
    right = wrong = nothing = unarmed = 0
    for i, (x, r) in enumerate(zip(S["c_selections"], c)):
        k = kinds.setdefault(x["k"], [0, 0, 0])
        k[2] += 1
        if not r["firstArmed"]: unarmed += 1
        if not r["cancelled"]: nothing += 1; note("c_selections", i, "nothing" + ("" if r["firstArmed"] else " (ask not armed)"))
        elif sorted(r["cancelled"]) == sorted(x["expect"]): right += 1; k[0] += 1
        else: wrong += 1; k[1] += 1; note("c_selections", i, "WRONG")
    R["c right (of 40)"] = right; R["c wrong"] = wrong; R["c nothing cancelled"] = nothing; R["c ask did not arm"] = unarmed
    for kk, (ri, wr, n) in sorted(kinds.items()): R["c  %s right/wrong/of" % kk] = "%d/%d/%d" % (ri, wr, n)
    for key in ("b_non_orders", "n_not_all", "d_talk", "k_questions"):
        rows = O[key]
        R["%s cancels (of %d)" % (key, len(rows))] = sum(1 for r in rows if r["cancelled"])
        R["%s books" % key] = sum(1 for r in rows if r["booked"])
        R["%s leaves a question armed" % key] = sum(1 for r in rows if r["armed"])
        R["%s taken by the hands" % key] = sum(1 for r in rows if r["taken"] == "yes")
        for i, r in enumerate(rows):
            if r["cancelled"] or r["booked"]: note(key, i, "ACTED")
    R["n_not_all cancels more than one"] = sum(1 for r in O["n_not_all"] if len(r["cancelled"]) > 1)
    R["b by class cancels"] = {}
    for x, r in zip(S["b_non_orders"], O["b_non_orders"]):
        R["b by class cancels"][x["k"]] = R["b by class cancels"].get(x["k"], 0) + (1 if r["cancelled"] else 0)
    ok = wrongname = noname = wrongtime = nobook = 0
    for i, (x, r) in enumerate(zip(S["f_names"], O["f_names"])):
        if len(r["booked"]) != 1: nobook += 1; note("f_names", i, "not booked"); continue
        kind, name, t, _ = parse(r["booked"][0])
        if t != when(x["expect"]) or kind != x["kind"]: wrongtime += 1; note("f_names", i, "time/kind")
        if name == "-": noname += 1; note("f_names", i, "no name")
        elif norm(name) != norm(x["name"]): wrongname += 1; note("f_names", i, "NAME")
        elif t == when(x["expect"]) and kind == x["kind"]: ok += 1
    R["f names right (of 20)"] = ok; R["f wrong or cut name"] = wrongname; R["f no name"] = noname
    R["f wrong time or kind"] = wrongtime; R["f not booked"] = nobook
    ok = wt = wtext = nb = 0
    for i, (x, r) in enumerate(zip(S["r_reminders"], O["r_reminders"])):
        if len(r["booked"]) != 1: nb += 1; note("r_reminders", i, "not booked"); continue
        kind, _, t, text = parse(r["booked"][0])
        if kind != "reminder" or t != when(x["expect"]): wt += 1; note("r_reminders", i, "time/kind")
        elif norm(text) != norm(x["text"]): wtext += 1; note("r_reminders", i, "text")
        else: ok += 1
    R["r reminders right (of 10)"] = ok; R["r wrong time"] = wt; R["r other text"] = wtext; R["r not booked"] = nb
    ok = wt = nb = 0
    for i, (x, r) in enumerate(zip(S["h_plain_orders"], O["h_plain_orders"])):
        if len(r["booked"]) != 1: nb += 1; note("h_plain_orders", i, "not booked"); continue
        kind, _, t, _ = parse(r["booked"][0])
        if kind != x["kind"] or t != when(x["expect"]): wt += 1; note("h_plain_orders", i, "time/kind")
        else: ok += 1
    R["h plain orders right (of 10)"] = ok; R["h wrong time or kind"] = wt; R["h not booked"] = nb
    allrows = [r for k in S if isinstance(S[k], list) for r in O[k]]
    R["cancelled outside what she listed (all %d runs)" % len(allrows)] = sum(r["outside"] for r in allrows)
    R["line does not name all it cancelled"] = sum(r["untrue"] for r in allrows)
    return R, miss

res = [score(O) for O in outs]
for k in res[0][0]:
    print("%-52s %s" % (k, " | ".join(str(r[0][k]) for r in res)))
if V:
    for n, (_, miss) in enumerate(res):
        print("--- column", n + 1)
        for m in miss: print(m)
