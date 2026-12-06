# usage: turn.py <amika-brain dir> <set.json> <out.json>
# What the turn ends with, per row, as the tree's own call site takes it. Round-6 API (Ground): not asks -> untouched;
# asks and held -> check ("forced": the same with the gate taken as open); asks and not held -> repair. The lead's older API: asks and not held -> repair(segments); else untouched.
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); out = {"api": "ground" if hasattr(rc, "Ground") else "lead"}
def text(segs): return " ".join(s.text for s in segs)
def row(x):
    ask = x["ask"]; said = list(x.get("said", [])); context = x.get("context", ""); seg = [Segment(x["reply"], "casual_neutral")]
    asks = bool(rc.asks(ask)); held = bool(rc.held(ask, said, context))
    if not asks: res = x["reply"]
    elif hasattr(rc, "Ground"):
        ground = rc.Ground([ask, *said, context]); line, _ = rc.fallback(ask, None)
        res = text((rc.check if held else rc.repair)(seg, ground, line)[0])
    else:
        res = x["reply"] if held else text(rc.repair(seg)[0])
    forced = res
    if hasattr(rc, "Ground"):
        ground = rc.Ground([ask, *said, context]); line, _ = rc.fallback(ask, None)
        forced = text((rc.check if held else rc.repair)(seg, ground, line)[0])
    return {"asks": asks, "held": held, "out": res, "forced": forced}
for k, v in d.items():
    if isinstance(v, list): out[k] = [row(x) if isinstance(x, dict) else bool(rc.asks(x)) for x in v]
out["lines"] = sorted({s.text for s in getattr(rc, "FALLBACK", [])} | ({rc.NOT_HELD.text} if hasattr(rc, "NOT_HELD") else set()))
json.dump(out, open(sys.argv[3], "w"), indent=0, sort_keys=True)
