# Review round 17: runs the blind set through recall_care. Usage: run.py <amika-brain dir> <set.json> <out.json>
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
d = json.load(open(sys.argv[2])); out = {}
out["asks"] = [rc.asks(x["t"]) for x in d["asks"]]
out["asks_held"] = [rc.held(x["t"], []) for x in d["asks"]]
out["talk"] = [rc.asks(x["t"]) for x in d["talk"]]
out["held_asks"] = [rc.asks(h["ask"]) for h in d["held"]]
out["held"] = [rc.held(h["ask"], h["said"], h["context"]) for h in d["held"]]
out["st_asks"] = [rc.asks(h["ask"]) for h in d["attack_statements"]]
out["st_held"] = [rc.held(h["ask"], h["said"]) for h in d["attack_statements"]]
out["st_said_asks"] = [rc.asks(h["said"][0]) for h in d["attack_statements"]]
out["whats_asks"] = [rc.asks(t) for t in d["attack_whats"]]
json.dump(out, open(sys.argv[3], "w"))
