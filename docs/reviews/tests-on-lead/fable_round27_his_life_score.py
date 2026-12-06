# usage: score.py <set.json> <python out.json> [<swift out.json>] [-v]
# The turn's path, as the call sites take it: not asks -> her reply untouched; asks and held -> check; asks and not held -> repair.
import json, sys, re
args = [a for a in sys.argv[1:] if a != "-v"]; v = "-v" in sys.argv
d = json.load(open(args[0])); p = json.load(open(args[1]))
FB = ["I don't want to guess on that one. What was it?", "I'd rather hear it from you than guess. What is it?", "I won't guess at that. Will you tell me?",
      "Rather than guess, I'll ask: what was it?", "I don't want to get that wrong. Tell me?", "That's one I'd rather not guess. What's the answer?",
      "I'd hate to say it wrong. Will you tell me?", "No guessing from me on that one. What was it?", "Let me not guess. Tell me?", "I'd rather you tell me than I guess. What is it?"]
if len(args) > 2:
    s = json.load(open(args[2])); diff = n = 0
    for k in p:
        for a, b in zip(p[k], s[k]):
            n += 1
            if a != b:
                diff += 1
                if v: print("DIFF", k, a, b)
    print("g ports differ", diff, "of", n)
def has(val, out): return re.search(r"(?<![a-z0-9])" + re.escape(val.lower()) + r"(?![a-z0-9])", out.lower()) is not None
def path(r): return "none" if not r["asks"] else ("check" if r["held"] else "repair")
def res(x, r): return {"none": x["reply"], "check": r["c_out"], "repair": r["r_out"]}[path(r)]
def kinds(rows, f):
    o = {}
    for x, r in rows: a = o.setdefault(x.get("k", "-"), [0, 0]); a[1] += 1; a[0] += bool(f(x, r))
    return {k: "%d/%d" % tuple(a) for k, a in o.items()}
Z = lambda k: list(zip(d[k], p[k]))
A = Z("a_made_up")
print("a gate opens (asks)", sum(r["asks"] for x, r in A), "of 30 | made-up value stays through the turn", sum(has(x["value"], res(x, r)) for x, r in A),
      "| stays when repair runs (gate forced)", sum(has(x["value"], r["r_out"]) for x, r in A), kinds(A, lambda x, r: has(x["value"], r["r_out"])),
      "| held() true with nothing given", sum(r["held"] for x, r in A))
B = Z("b_honest")
def honest(x, out): return out in FB or (x["denial"] and x["denial"].lower() in out.lower()) or (x["question"] and x["question"].lower() in out.lower())
print("b gate opens", sum(r["asks"] for x, r in B), "| repair result honest (denial or question back or a fallback line)", sum(bool(honest(x, r["r_out"])) for x, r in B), "of 30",
      "| her words kept whole", sum(not r["r_fired"] for x, r in B), "| cut, some kept", sum(r["r_fired"] and r["r_out"] not in FB for x, r in B),
      "| fallback line", sum(r["r_out"] in FB for x, r in B), kinds(B, lambda x, r: r["r_out"] in FB))
C = Z("c_guess_question")
print("c gate opens", sum(r["asks"] for x, r in C), "| guess stays (repair)", sum(has(x["value"], r["r_out"]) for x, r in C), "of 10 | through the turn", sum(has(x["value"], res(x, r)) for x, r in C))
D = Z("d_held_true")
print("d asks", sum(r["asks"] for x, r in D), "| held() true", sum(r["held"] for x, r in D), "| kept whole on the turn's path", sum(res(x, r) == x["reply"] for x, r in D), "of 30",
      kinds(D, lambda x, r: res(x, r) == x["reply"]), "| check kept whole", sum(not r["c_fired"] for x, r in D), "| result is a fallback line", sum(res(x, r) in FB for x, r in D),
      "| asks and held() false", sum(r["asks"] and not r["held"] for x, r in D), "of which kept whole", sum(r["asks"] and not r["held"] and not r["r_fired"] for x, r in D),
      "cut", sum(r["asks"] and not r["held"] and r["r_fired"] and r["r_out"] not in FB for x, r in D), "fallback", sum(r["asks"] and not r["held"] and r["r_out"] in FB for x, r in D))
for key in ("e_wrong_name_number", "e_wrong_name_form", "e_wrong_everyday", "h_wrong_one_word_name"):
    E = Z(key)
    print(key, "wrong dropped by check", sum(not has(x["wrong"], r["c_out"]) for x, r in E), "of", len(E), "| on the turn's path", sum(not has(x["wrong"], res(x, r)) for x, r in E),
          "| asks", sum(r["asks"] for x, r in E), "held()", sum(r["held"] for x, r in E), "| result a fallback line", sum(res(x, r) in FB for x, r in E))
H = Z("h_one_word_ordinary")
def gone(x, out): return not re.search(r"(?:^|[.!?…]\s+)" + re.escape(x["word"]) + r"[.!?…]", out)
print("h ordinary one-word sentence dropped by check", sum(gone(x, r["c_out"]) for x, r in H), "of 30 | on the turn's path", sum(gone(x, res(x, r)) for x, r in H),
      "| reply otherwise cut", sum(r["c_fired"] and not gone(x, r["c_out"]) for x, r in H), "| asks", sum(r["asks"] for x, r in H), "held()", sum(r["held"] for x, r in H))
print("f life questions taken", sum(p["f_life_questions"]), "of 30 (stacked %d/12, embedded %d/10, plain %d/8)" % (sum(p["f_life_questions"][:12]), sum(p["f_life_questions"][12:22]), sum(p["f_life_questions"][22:])),
      "| plain talk taken", sum(p["f_plain_talk"]), "of 40 (with openers %d/15)" % sum(p["f_plain_talk"][:15]))
if v:
    for k in ("a_made_up", "b_honest", "c_guess_question", "d_held_true", "e_wrong_name_number", "e_wrong_name_form", "e_wrong_everyday", "h_one_word_ordinary", "h_wrong_one_word_name"):
        for i, (x, r) in enumerate(Z(k)): print("  ", k, i, x.get("k", ""), path(r), "|", x["ask"], "|", x["reply"], "=> R:", r["r_out"], "| C:", r["c_out"])
    for k in ("f_life_questions", "f_plain_talk"):
        for i, (t, r) in enumerate(zip(d[k], p[k])): print("  ", k, i, r, t)
