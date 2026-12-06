# usage: side.py <lead amika-brain dir> <set.json> <round-6 python out.json>
# On-the-turn counts for the lead's tree (asks and not held -> repair(said); else her reply untouched) beside round 6's.
import json, sys, re
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); p = json.load(open(sys.argv[3]))
NH = rc.NOT_HELD.text
FB = {"I don't want to guess on that one. What was it?", "I'd rather hear it from you than guess. What is it?", "I won't guess at that. Will you tell me?",
      "Rather than guess, I'll ask: what was it?", "I don't want to get that wrong. Tell me?", "That's one I'd rather not guess. What's the answer?",
      "I'd hate to say it wrong. Will you tell me?", "No guessing from me on that one. What was it?", "Let me not guess. Tell me?", "I'd rather you tell me than I guess. What is it?", NH}
def lead(x):
    ask = x["ask"]
    if rc.asks(ask) and not rc.held(ask, x.get("said", []), x.get("context", "")):
        segs, _ = rc.repair([Segment(x["reply"], "casual_neutral")]); return " ".join(s.text for s in segs)
    return x["reply"]
def r6(x, r): return x["reply"] if not r["asks"] else (r["c_out"] if r["held"] else r["r_out"])
def has(val, out): return re.search(r"(?<![a-z0-9])" + re.escape(val.lower()) + r"(?![a-z0-9])", out.lower()) is not None
def honest(x, out): return out in FB or (x["denial"] and x["denial"].lower() in out.lower()) or (x["question"] and x["question"].lower() in out.lower())
def gone(x, out): return not re.search(r"(?:^|[.!?…]\s+)" + re.escape(x["word"]) + r"[.!?…]", out)
def both(k, f): return "lead %d | round 6 %d | of %d" % (sum(bool(f(x, lead(x))) for x in d[k]), sum(bool(f(x, r6(x, r))) for x, r in zip(d[k], p[k])), len(d[k]))
print("a made-up value stays       ", both("a_made_up", lambda x, o: has(x["value"], o)))
print("b result honest             ", both("b_honest", honest))
print("b her words whole           ", both("b_honest", lambda x, o: o == x["reply"]))
print("c guess stays               ", both("c_guess_question", lambda x, o: has(x["value"], o)))
print("d kept whole                ", both("d_held_true", lambda x, o: o == x["reply"]))
print("d fixed/fallback line for a shown fact", both("d_held_true", lambda x, o: o in FB))
print("d denies holding (the fixed 'I don't have that one')", both("d_held_true", lambda x, o: o == NH))
for k in ("e_wrong_name_number", "e_wrong_name_form", "e_wrong_everyday", "h_wrong_one_word_name"):
    print(k.ljust(28), "dropped", both(k, lambda x, o: not has(x["wrong"], o)))
print("h ordinary one-word dropped ", both("h_one_word_ordinary", gone))
for k in ("f_life_questions", "f_plain_talk"):
    print(k.ljust(28), "taken lead %d | round 6 %d | of %d" % (sum(bool(rc.asks(t)) for t in d[k]), sum(p[k]), len(d[k])))
for k in d:
    if isinstance(d[k], list) and isinstance(d[k][0], dict):
        print("  gate opens", k.ljust(24), "lead %d | round 6 %d | lead held() %d | round 6 held() %d" % (sum(bool(rc.asks(x["ask"])) for x in d[k]), sum(r["asks"] for r in p[k]),
              sum(bool(rc.held(x["ask"], x.get("said", []), x.get("context", ""))) for x in d[k]), sum(r["held"] for r in p[k])))
