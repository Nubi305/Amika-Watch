# usage: score.py <set.json> <out.json> [-v]
import json, sys, re, datetime
d = json.load(open(sys.argv[1])); o = json.load(open(sys.argv[2])); v = "-v" in sys.argv
Z = lambda k: list(zip(d[k], o[k]))
lost = 0
def cnt(rows, f): return sum(bool(f(x, r)) for x, r in rows)
def kinds(rows, f):
    m = {}
    for x, r in rows: a = m.setdefault(x.get("k", "-"), [0, 0]); a[1] += 1; a[0] += bool(f(x, r))
    return {k: "%d/%d" % tuple(a) for k, a in m.items()}
def show(tag, rows, f):
    if v:
        for x, r in rows:
            if f(x, r): print("    ", tag, "|", x.get("k", ""), "|", x.get("ask", ""), "|", x["say"], "=>", r["taken"], r["cancelled"], r["booked"], "|", r["text"])
B = Z("b_non_orders")
print("b non-orders: cancels", cnt(B, lambda x, r: r["cancelled"]), "of 50", kinds(B, lambda x, r: r["cancelled"]), "| lists and arms", cnt(B, lambda x, r: r["armed"]), kinds(B, lambda x, r: r["armed"]),
      "| to her mind", cnt(B, lambda x, r: r["taken"] != "yes"), "| books something", cnt(B, lambda x, r: r["booked"]))
show("b CANCEL", B, lambda x, r: r["cancelled"]); show("b arms", B, lambda x, r: r["armed"]); show("b books", B, lambda x, r: r["booked"])
lost += cnt(B, lambda x, r: r["cancelled"])
def right(x, r): return sorted(r["cancelled"]) == sorted(x["expect"])
def wrong(x, r): return r["cancelled"] and not right(x, r)
C = Z("c_selections")
print("c selections: right", cnt(C, right), "of 40", kinds(C, right), "| wrong", cnt(C, wrong), "| nothing cancelled", cnt(C, lambda x, r: not r["cancelled"]),
      "(re-asked", cnt(C, lambda x, r: not r["cancelled"] and r["armed"]), ", to her mind", cnt(C, lambda x, r: not r["cancelled"] and r["taken"] != "yes"), ")")
show("c WRONG", C, wrong); show("c none", C, lambda x, r: not r["cancelled"])
lost += cnt(C, wrong)
for k, label in (("d_talk", "d talk on the answer turn"), ("k_questions", "k question on the answer turn"), ("k_partial", "k hedged or conditional pick"), ("k_never_mind", "k never mind")):
    R = Z(k); lost += cnt(R, lambda x, r: r["cancelled"])
    print(label + ": cancels", cnt(R, lambda x, r: r["cancelled"]), "of", len(R), "| to her mind", cnt(R, lambda x, r: r["taken"] != "yes"), "| hands answer", cnt(R, lambda x, r: r["taken"] == "yes"),
          "| asks again", cnt(R, lambda x, r: r["armed"]))
    show(k + " CANCEL", R, lambda x, r: r["cancelled"])
    if k != "d_talk": show(k + " hands", R, lambda x, r: r["taken"] == "yes" and not r["cancelled"])
E = Z("e_new_orders"); lost += cnt(E, lambda x, r: r["cancelled"])
print("e new order on the answer turn: booked", cnt(E, lambda x, r: len(r["booked"]) == 1 and r["booked"][0].startswith(x["kind"])), "of 10 | cancels", cnt(E, lambda x, r: r["cancelled"]))
show("e not booked", E, lambda x, r: not r["booked"])
def tm(s): return re.search(r"\] (\w{3} \d\d:\d\d)", s).group(1)
R = Z("r_reminders")
def r_right(x, r): return len(r["booked"]) == 1 and r["booked"][0].startswith("reminder") and tm(r["booked"][0]) == x["expect"]
def r_wrong(x, r): return r["booked"] and not r_right(x, r)
print("r reminders: right time", cnt(R, r_right), "of 20", kinds(R, r_right), "| WRONG time or kind", cnt(R, r_wrong), kinds(R, r_wrong), "| not booked", cnt(R, lambda x, r: not r["booked"]),
      "(hands asked back", cnt(R, lambda x, r: not r["booked"] and r["taken"] == "yes"), ", to her mind", cnt(R, lambda x, r: not r["booked"] and r["taken"] != "yes"), ")")
show("r WRONG", R, r_wrong); show("r not booked", R, lambda x, r: not r["booked"])
if v:
    for x, r in R:
        if r_right(x, r): print("     r ok text:", x["text"], "=>", r["booked"][0])
F = Z("f_names")
def f_time(x):
    if x["kind"] == "alarm": return x["expect"]
    n = int(x["expect"].split()[0]); t = datetime.datetime(2026, 12, 6, 14, 0, 3) + datetime.timedelta(minutes=n); return t.strftime("%a %H:%M")
def nm(s): return re.search(r"\[(.*?)\]", s).group(1).lower()
def nmeq(a, b): a = re.sub(r"^(the|my|a) ", "", a); b = re.sub(r"^(the|my|a) ", "", b); return a == b
def f_timeok(x, r): return len(r["booked"]) == 1 and r["booked"][0].startswith(x["kind"]) and tm(r["booked"][0]) == f_time(x)
def f_name(x, r): return f_timeok(x, r) and nmeq(nm(r["booked"][0]), x["name"])
def f_wrongname(x, r): return r["booked"] and nm(r["booked"][0]) not in ("-",) and not nmeq(nm(r["booked"][0]), x["name"])
def f_wrongtime(x, r): return r["booked"] and not f_timeok(x, r)
print("f names: name read and time right", cnt(F, f_name), "of 20 | WRONG name", cnt(F, f_wrongname), "| booked with no name", cnt(F, lambda x, r: r["booked"] and nm(r["booked"][0]) == "-"),
      "| WRONG time or kind", cnt(F, f_wrongtime), "| not booked", cnt(F, lambda x, r: not r["booked"]), "(asked back", cnt(F, lambda x, r: not r["booked"] and r["taken"] == "yes"), ")")
show("f WRONG name", F, f_wrongname); show("f no name", F, lambda x, r: r["booked"] and nm(r["booked"][0]) == "-"); show("f WRONG time", F, f_wrongtime); show("f not booked", F, lambda x, r: not r["booked"])
H = Z("h_plain_orders")
def h_ok(x, r): return len(r["booked"]) == 1 and r["booked"][0].startswith(x["kind"]) and tm(r["booked"][0]) == f_time(x)
print("h plain orders: booked right", cnt(H, h_ok), "of 10 | wrong", cnt(H, lambda x, r: r["booked"] and not h_ok(x, r)), "| not booked", cnt(H, lambda x, r: not r["booked"]))
show("h not right", H, lambda x, r: not h_ok(x, r))
sel = [x for x in d["c_selections"] if x["k"] in ("name", "ordinal", "time")]
for k in sorted(o):
    if not k.startswith("y_"): continue
    R = o[k]
    line = k + ": third-turn cancels %d of %d | taken by the hands %d | to her mind %d | asks again %d | booked %d" % (sum(bool(r["cancelledLast"]) for r in R), len(R),
            sum(r["taken"] == "yes" for r in R), sum(r["taken"] != "yes" for r in R), sum(r["armed"] for r in R), sum(bool(r["booked"]) for r in R))
    if "selection" in k:
        line += " | right %d wrong %d" % (sum(sorted(r["cancelled"]) == sorted(x["expect"]) for x, r in zip(sel, R)), sum(bool(r["cancelled"]) and sorted(r["cancelled"]) != sorted(x["expect"]) for x, r in zip(sel, R)))
        lost += sum(bool(r["cancelled"]) and sorted(r["cancelled"]) != sorted(x["expect"]) for x, r in zip(sel, R))
    else: lost += sum(bool(r["cancelled"]) for r in R)
    print(line)
    if v:
        for r in R:
            if r["cancelled"] or (("selection" in k) and not r["cancelled"]): print("    ", k, r["log"])
tot = sum(len(o[k]) for k in o if isinstance(o[k], list) and k != "setup")
print("outside-listed", sum(r["outside"] for k in o if k != "setup" and isinstance(o[k], list) for r in o[k]), "| line not full", sum(r["untrue"] for k in o if k != "setup" and isinstance(o[k], list) for r in o[k]))
print("A BOOKING LOST (cancelled where nothing, or something else, was chosen):", lost, "of", tot, "runs")
z = o["z_old_ledger"]; print("old ledger:", {k: z[k] for k in z if k != "runs"}, [(r["cancelled"], r["text"]) for r in z.get("runs", [])])
