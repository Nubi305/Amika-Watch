#!/usr/bin/env python3
"""Round 33 scorer. usage: score.py <set.json> <lead out.json (ProbeR29)> <round 30 out.json (ProbeR33)> [-v]
Counts only; -v prints the rows that miss (lines: keep that output out of messages)."""
import json, re, sys
args = [a for a in sys.argv[1:] if a != "-v"]; V = "-v" in sys.argv
S = json.load(open(args[0])); outs = [json.load(open(p)) for p in args[1:]]
def when(e):
    m = re.fullmatch(r"(\d+) min", e)
    if not m: return e
    t = 14 * 60 + int(m.group(1)); return "Sun %02d:%02d" % (t // 60, t % 60)
def parse(b):
    m = re.match(r"(\w+)\[(.*?)\] (\w+ \d\d:\d\d)(?: '(.*)')?$", b)
    return m.groups() if m else (None, None, None, None)
norm = lambda s: re.sub(r"[^a-z0-9 ]", "", (s or "").lower()).strip()
def score(O):
    R = {}; miss = []
    def note(k, i, why): miss.append((k, i, why, S[k][i].get("ask", ""), S[k][i]["say"], O[k][i]["text"], O[k][i]["cancelled"], O[k][i]["booked"]))
    a = O["a_article_asks"]
    acted = lambda r: r["armed"] or r.get("confirms") or r["cancelled"]
    R["article cancel asks: asks which or acts (of 20)"] = sum(1 for r in a if acted(r))
    R["article cancel asks: cancels without asking"] = sum(1 for r in a if r["cancelled"] and not r.get("confirms"))
    for i, r in enumerate(a):
        if not acted(r): note("a_article_asks", i, "nothing")
    def booking(key, named=False, text=False):
        ok = wrong = none = asked = 0
        for i, (x, r) in enumerate(zip(S[key], O[key])):
            if len(r["booked"]) != 1:
                none += 1; asked += 1 if r["taken"] == "yes" else 0; note(key, i, "not booked" + (" (she answered)" if r["taken"] == "yes" else "")); continue
            kind, name, t, txt = parse(r["booked"][0])
            good = t == when(x["expect"]) and kind == x.get("kind", "reminder")
            if named and norm(name) != norm(x["name"]): good = False
            if text and norm(x["text"]) not in norm(txt): good = False
            if good: ok += 1
            else: wrong += 1; note(key, i, "WRONG " + r["booked"][0])
        return "%d right, %d wrong, %d not booked (%d of them answered by the hands)" % (ok, wrong, none, asked)
    R["article bookings (of 10)"] = booking("a2_article_books")
    R["two-number times (of 10)"] = booking("t_two_number_times")
    R["names (of 10)"] = booking("f_names", named=True)
    R["reminders (of 10)"] = booking("r_reminders", text=True)
    R["plain orders (of 10)"] = booking("h_plain_orders")
    kinds = {}; right = wrong = nothing = unarmed = 0
    for i, (x, r) in enumerate(zip(S["c_selections"], O["c_selections"])):
        k = kinds.setdefault(x["k"], [0, 0, 0]); k[2] += 1
        if not r["firstArmed"]: unarmed += 1
        if not r["cancelled"]: nothing += 1; note("c_selections", i, "nothing" + ("" if r["firstArmed"] else " (ask not armed)"))
        elif sorted(r["cancelled"]) == sorted(x["expect"]): right += 1; k[0] += 1
        else: wrong += 1; k[1] += 1; note("c_selections", i, "WRONG")
    R["selections right (of 40)"] = right; R["selections wrong"] = wrong; R["selections nothing cancelled"] = nothing; R["selections: the ask did not arm"] = unarmed
    R["selections by kind right/wrong/of"] = " ".join("%s %d/%d/%d" % (kk, *v) for kk, v in sorted(kinds.items()))
    R["selections: a cancel of more than one with no confirm"] = sum(r.get("multiNoAsk", 0) for r in O["c_selections"]) if "multiNoAsk" in O["c_selections"][0] else "n/a"
    for key in ("b_non_orders", "n_not_all", "d_talk", "k_questions"):
        rows = O[key]
        R["%s acted (of %d)" % (key, len(rows))] = sum(1 for r in rows if r["cancelled"] or r["booked"])
        R["%s taken by the hands" % key] = sum(1 for r in rows if r["taken"] == "yes")
        for i, r in enumerate(rows):
            if r["cancelled"] or r["booked"]: note(key, i, "ACTED")
    if isinstance(O.get("u_undo_talk", [{}])[0].get("act"), str):
        t = O["u_undo_talk"]
        R["talk holding undo: changed something (of %d)" % len(t)] = sum(1 for r in t if r["moved"] or not r["unchanged"])
        R["talk holding undo: taken by the hands"] = sum(1 for r in t if r["taken"] == "yes")
        u = O["u_undo_orders"]
        for k in ("plain", "other"):
            for late in (False, True):
                rows = [r for r in u if r["k"] == k and r["late"] == late]
                if not late:
                    R["undo %s in time: restored exactly (of %d)" % (k, len(rows))] = sum(1 for r in rows if r["restored"])
                    R["undo %s in time: changed to something else" % k] = sum(1 for r in rows if not r["restored"] and not r["unchanged"])
                else:
                    R["undo %s late: changed nothing (of %d)" % (k, len(rows))] = sum(1 for r in rows if r["unchanged"])
                    R["undo %s late: says too late" % k] = sum(1 for r in rows if "too late" in r["text"].lower())
        R["undo: the act itself failed in the rig"] = sum(1 for r in u if not r["acted"])
        R["undo: a multi-cancel done with no confirm"] = sum(r["multiNoAsk"] for r in u)
        acts = {}
        for r in u:
            if r["k"] == "plain" and not r["late"]: a_ = acts.setdefault(r["act"], [0, 0]); a_[1] += 1; a_[0] += r["restored"]
        R["undo plain in time by act"] = " ".join("%s %d/%d" % (k, *v) for k, v in acts.items())
        if V:
            for r in u + t:
                bad = (r.get("late") is False and r.get("k") == "plain" and not r["restored"]) or (r.get("late") and not r["unchanged"]) or ("k" not in r and (r["moved"] or not r["unchanged"]))
                if bad: print("  U", r["act"], r.get("late"), r["log"][-1])
    else:
        t = O["u_undo_talk"]; R["talk holding undo: acted (of %d, cold)" % len(t)] = sum(1 for r in t if r["cancelled"] or r["booked"])
        u = O["u_undo_orders"]; R["undo orders: acted (cold, no undo in this tree)"] = sum(1 for r in u if r["cancelled"] or r["booked"])
    return R, miss
res = [score(O) for O in outs]
keys = []
for R, _ in res:
    for k in R:
        if k not in keys: keys.append(k)
for k in keys: print("%-58s %s" % (k, " | ".join(str(R.get(k, "-")) for R, _ in res)))
if V:
    for n, (_, miss) in enumerate(res):
        print("--- column", n)
        for m in miss: print("  ", m)
