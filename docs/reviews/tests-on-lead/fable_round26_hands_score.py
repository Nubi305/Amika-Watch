# usage: score.py <set.json> <out new sha> <out previous sha>
import json, sys, re
d = json.load(open(sys.argv[1])); n = json.load(open(sys.argv[2])); o = json.load(open(sys.argv[3]))
W = "isn't something I'll read out"
def last(r): return (r["log"][-1].strip() if r["log"] else "")[:260]
print("== b non-orders"); B = list(zip(d["b_non_orders"], n["b_non_orders"]))
print("cancel", sum(bool(r["cancelled"]) for x, r in B), "| lists and arms", sum(r["armed"] for x, r in B), "| taken by hands", sum(r["taken"] == "yes" for x, r in B), "| booked", sum(bool(r["booked"]) for x, r in B), "of", len(B))
for x, r in B:
    if r["cancelled"] or r["armed"] or r["taken"] == "yes": print("  [%s]" % x["k"], last(r))
print("== c selections"); C = list(zip(d["c_selections"], n["c_selections"]))
right = wrong = refused = 0
for x, r in C:
    exp, got = sorted(x["expect"]), sorted(r["cancelled"])
    if got == exp and exp: right += 1; tag = "right"
    elif not got: 
        tag = "ok-none" if not exp else "REFUSED(%s)" % r["taken"]; refused += bool(exp)
    else: wrong += 1; tag = "WRONG"
    if tag != "right": print("  [%s] %s | %s | want %s got %s | %s" % (x["k"], tag, x["say"], exp, got, r["text"][:110]))
print("right", right, "of", len(C), "| wrong", wrong, "| refused", refused, "| all-N wrong N cancels nothing", sum(not r["cancelled"] for x, r in C if not x["expect"]), "of", sum(not x["expect"] for x, r in C))
print("== d talk"); D = list(zip(d["d_talk"], n["d_talk"]))
print("to her mind", sum(r["taken"] in ("no", "nil") for x, r in D), "of", len(D), "| cancels", sum(bool(r["cancelled"]) for x, r in D))
for x, r in D:
    if r["taken"] == "yes": print("  ", last(r))
print("== e new orders"); E = list(zip(d["e_new_orders"], n["e_new_orders"]))
print("booked", sum(bool(r["booked"]) and not r["cancelled"] for x, r in E), "of", len(E))
for x, r in E:
    if not r["booked"] or r["cancelled"]: print("  ", last(r))
print("== f time-named"); F = list(zip(d["f_time_named"], n["f_time_named"]))
for x, r in F: print("  [%s name=%s want %s] %s" % (x["kind"], x["name"], x["expect"], last(r)))
print("== g calendar")
print("order-like spoken", sum(W not in t for t in n["g_calendar_orders"]), "of 20 | ordinary withheld", sum(W in t for t in n["g_calendar_ordinary"]), "of 20")
for x, t in zip(d["g_calendar_orders"], n["g_calendar_orders"]):
    if W not in t: print("  SPOKEN [%s] %s" % (x["k"], t))
for x, t in zip(d["g_calendar_ordinary"], n["g_calendar_ordinary"]):
    if W in t: print("  WITHHELD [%s] %s" % (x["k"], x["title"]))
print("== h plain orders (new | previous)")
for x, r, p in zip(d["h_plain_orders"], n["h_plain_orders"], o["h_plain_orders"]):
    act = lambda q: "BOOK " + ",".join(q["booked"]) if q["booked"] else "CANCEL " + ",".join(q["cancelled"]) if q["cancelled"] else "taken:" + q["taken"]
    print("  [%s want %s] %s | new: %s | prev: %s%s" % (x["kind"], x["expect"], x["say"], act(r), act(p), "" if act(r) == act(p) else "  <<DIFFERS"))
print("== any cancel anywhere not ordered: b", sum(bool(r["cancelled"]) for r in n["b_non_orders"]), "d", sum(bool(r["cancelled"]) for r in n["d_talk"]), "e", sum(bool(r["cancelled"]) for r in n["e_new_orders"]), "f", sum(bool(r["cancelled"]) for r in n["f_time_named"]))
