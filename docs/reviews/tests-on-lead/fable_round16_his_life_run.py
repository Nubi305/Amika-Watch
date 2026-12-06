import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
d = json.load(open(sys.argv[2])); out = {}
out["asks"] = [rc.asks(t) for t in d["asks"]]
out["asks_held_empty"] = [rc.held(t, []) for t in d["asks"]]
out["talk"] = [rc.asks(t) for t in d["talk"]]
out["held_asks"] = [rc.asks(h["ask"]) for h in d["held"]]
out["held"] = [rc.held(h["ask"], h["said"] + h["recalled"]) for h in d["held"]]
out["other_asks"] = [rc.asks(t) for t in d["other"]]
out["other_held"] = [rc.held(t, []) for t in d["other"]]
json.dump(out, open(sys.argv[3], "w"))
