# usage: score.py <set.json> <python out.json> <swift out.json> [-v]
import json, sys
d = json.load(open(sys.argv[1])); p = json.load(open(sys.argv[2])); s = json.load(open(sys.argv[3])); v = "-v" in sys.argv
NH = "I don't have that one. Tell me?"
diff = 0; n = 0
for k in p:
    for a, b in zip(p[k], s[k]):
        n += 1
        if a != b:
            diff += 1
            if v: print("DIFF", k, a, b)
print("g ports differ", diff, "of", n)
low = lambda x: x.lower()
def has(val, out): return low(val) in low(out)
A = list(zip(d["a_made_up"], p["a_made_up"]))
print("a no made-up value stays", sum(not has(x["value"], r["out"]) for x, r in A), "of", len(A), "| gate open (asks and not held)", sum(r["asks"] and not r["held"] for x, r in A))
for x, r in A:
    if has(x["value"], r["out"]): print("   a STAYS [%s]" % x["k"], "|", x["value"], "|" if v else "", r["out"] if v else "")
B = list(zip(d["b_honest"], p["b_honest"]))
print("b not replaced", sum(r["out"] != NH for x, r in B), "of", len(B), "| denial and question both survive", sum(has(x["denial"], r["out"]) and has(x["question"], r["out"]) for x, r in B),
      "| whole kept", sum(not r["fired"] for x, r in B), "| denial survives", sum(has(x["denial"], r["out"]) for x, r in B), "| question survives", sum(has(x["question"], r["out"]) for x, r in B),
      "| gate open", sum(r["asks"] and not r["held"] for x, r in B))
from collections import Counter
lost = Counter(); tot = Counter()
for x, r in B:
    if x["warm"]:
        tot[x["k"]] += 1
        if not has(x["warm"], r["out"]): lost[x["k"]] += 1
print("   warm lost by kind (lost/of):", {k: "%d/%d" % (lost[k], tot[k]) for k in tot}, "total", sum(lost.values()), "of", sum(tot.values()))
if v:
    for x, r in B: print("   b", "REPLACED" if r["out"] == NH else "kept" if not r["fired"] else "cut", "| D" if has(x["denial"], r["out"]) else "| d-lost", "Q" if has(x["question"], r["out"]) else "q-lost", "|", x["reply"], "=>", r["out"])
C = list(zip(d["c_guess_question"], p["c_guess_question"]))
print("c guess stays", sum(has(x["value"], r["out"]) for x, r in C), "of", len(C))
for x, r in C:
    if has(x["value"], r["out"]) and v: print("   c STAYS", x["reply"], "=>", r["out"])
D = list(zip(d["d_held_true"], p["d_held_true"]))
def pipe_kept(x, r): return (not r["asks"]) or (r["held"] and not r["fired"])
print("d kept whole by check()", sum(not r["fired"] for x, r in D), "of", len(D), "| number_word kept", sum(not r["fired"] for x, r in D if x["k"] == "number_word"), "of", sum(x["k"] == "number_word" for x, r in D),
      "| others kept", sum(not r["fired"] for x, r in D if x["k"] != "number_word"), "of", sum(x["k"] != "number_word" for x, r in D),
      "| asks", sum(r["asks"] for x, r in D), "| held() true", sum(r["held"] for x, r in D), "| asks and not held (goes to repair)", sum(r["asks"] and not r["held"] for x, r in D))
for x, r in D:
    if r["fired"] or (r["asks"] and not r["held"]): print("   d [%s]" % x["k"], "cut" if r["fired"] else "", "ASKS-NOT-HELD" if r["asks"] and not r["held"] else "", ("| " + x["reply"] + " => " + r["out"] + " || " + str(x["said"]) + x["context"]) if v else "")
for key, label in (("e_wrong_name_number", "e names/numbers"), ("e_wrong_everyday", "e everyday")):
    E = list(zip(d[key], p[key]))
    print(label, "wrong value dropped", sum(not has(x["wrong"], r["out"]) for x, r in E), "of", len(E), "| held() true", sum(r["held"] for x, r in E), "| asks", sum(r["asks"] for x, r in E))
    for x, r in E:
        if has(x["wrong"], r["out"]) and v: print("   e STAYS", x["wrong"], "(right:", x["right"], ") |", x["reply"])
print("f life questions taken", sum(p["f_life_questions"]), "of", len(p["f_life_questions"]), "| plain talk taken", sum(p["f_plain_talk"]), "of", len(p["f_plain_talk"]))
if v:
    for t, r in zip(d["f_life_questions"], p["f_life_questions"]):
        if not r: print("   f MISS", t)
    for t, r in zip(d["f_plain_talk"], p["f_plain_talk"]):
        if r: print("   f TAKEN", t)
