# usage: run.py <amika-brain dir> <set.json> <out.json>   (raw outputs of both gate paths per row; scoring is in fable_round27_his_life_score.py)
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); out = {}
def text(segs): return " ".join(s.text for s in segs)
def row(x):
    said = list(x.get("said", [])); context = x.get("context", ""); ask = x["ask"]
    ground = rc.Ground([ask, *said, context])
    line, idx = rc.fallback(ask, None)
    seg = [Segment(x["reply"], "casual_neutral")]
    r, rf = rc.repair(seg, ground, line); c, cf = rc.check(seg, ground, line)
    return {"asks": bool(rc.asks(ask)), "held": bool(rc.held(ask, said, context)), "idx": idx,
            "r_out": text(r), "r_fired": bool(rf), "c_out": text(c), "c_fired": bool(cf)}
for k, v in d.items():
    if not isinstance(v, list): continue
    out[k] = [row(x) if isinstance(x, dict) else bool(rc.asks(x)) for x in v]
json.dump(out, open(sys.argv[3], "w"), indent=0, sort_keys=True)
