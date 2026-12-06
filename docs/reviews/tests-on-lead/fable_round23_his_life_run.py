# usage: run.py <amika-brain dir> <set.json> <out.json>
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); out = {}
def unheld(t, said=(), ctx=""): return bool(rc.asks(t) and not rc.held(t, list(said), ctx))
out["talk"] = [unheld(t) for t in d.get("talk", [])]
out["asks"] = [unheld(t) for t in d.get("asks", [])]
for k in ("held", "near"):
    out[k + "_asks"] = [bool(rc.asks(h["ask"])) for h in d.get(k, [])]
    out[k] = [bool(rc.held(h["ask"], h["said"], h["context"])) for h in d.get(k, [])]
for k in ("honest", "claim"):
    out[k + "_unheld"] = [unheld(x["ask"]) for x in d.get(k, [])]
    out[k] = [bool(rc.repair([Segment(x["reply"], "casual_neutral")])[1]) for x in d.get(k, [])]
json.dump(out, open(sys.argv[3], "w"))
