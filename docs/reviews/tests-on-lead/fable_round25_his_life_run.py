# usage: run.py <amika-brain dir> <set.json> <out.json>   (raw outputs; scoring is in fable_round25_his_life_score.py)
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); out = {}
def text(segs): return " ".join(s.text for s in segs)
def unheld_row(x):
    segs, fired = rc.repair([Segment(x["reply"], "casual_neutral")], x["ask"])
    return {"asks": bool(rc.asks(x["ask"])), "held": bool(rc.held(x["ask"], [], "")), "out": text(segs), "fired": bool(fired)}
def held_row(x):
    given = list(x["said"]) + [x["context"]]
    segs, fired = rc.check([Segment(x["reply"], "casual_neutral")], x["ask"], given)
    return {"asks": bool(rc.asks(x["ask"])), "held": bool(rc.held(x["ask"], x["said"], x["context"])), "out": text(segs), "fired": bool(fired)}
for k in ("a_made_up", "b_honest", "c_guess_question"): out[k] = [unheld_row(x) for x in d[k]]
for k in ("d_held_true", "e_wrong_name_number", "e_wrong_everyday"): out[k] = [held_row(x) for x in d[k]]
for k in ("f_life_questions", "f_plain_talk"): out[k] = [bool(rc.asks(t)) for t in d[k]]
for k in d:
    if k.startswith("x_"): out[k] = [held_row(x) if "said" in x else unheld_row(x) for x in d[k]]
json.dump(out, open(sys.argv[3], "w"), indent=0, sort_keys=True)
