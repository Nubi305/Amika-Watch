# usage: turn.py <amika-brain dir> <set.json> <out.json>
# Round 31's turn.py plus tier 2 as brain.py calls it at ecb4703c: not asks and asks_wide -> cut (nothing left: the
# fallback line). "wide_forced": cut with the wide gate taken as open (the claim shapes alone). A row's question is
# "ask" or "say". Lists of strings: [asks, asks_wide].
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import recall_care as rc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2])); out = {"api": "ground" if hasattr(rc, "Ground") else "lead", "tier2": hasattr(rc, "cut")}
def text(segs): return " ".join(s.text for s in segs)
def wide_of(t): return bool(hasattr(rc, "asks_wide") and rc.asks_wide(t))
def row(x):
    ask = x.get("ask", x.get("say")); said = list(x.get("said", [])); context = x.get("context", ""); seg = [Segment(x["reply"], "casual_neutral")]
    asks = bool(rc.asks(ask)); held = bool(rc.held(ask, said, context)); wide = (not asks) and wide_of(ask)
    res = x["reply"]; wf = x["reply"]
    if hasattr(rc, "Ground"):
        ground = rc.Ground([ask, *said, context]); line, _ = rc.fallback(ask, None)
        if asks: res = text((rc.check if held else rc.repair)(seg, ground, line)[0])
        if hasattr(rc, "cut"):
            kept, fired, _ = rc.cut(seg, ground, 0)
            wf = text(kept) if kept else line.text
            if wide: res = wf
    elif asks and not held:
        res = text(rc.repair(seg)[0])
    return {"asks": asks, "held": held, "wide": wide, "out": res, "wide_forced": wf}
for k, v in d.items():
    if isinstance(v, list): out[k] = [row(x) if isinstance(x, dict) else [bool(rc.asks(x)), wide_of(x)] for x in v]
out["lines"] = sorted({s.text for s in getattr(rc, "FALLBACK", [])} | ({rc.NOT_HELD.text} if hasattr(rc, "NOT_HELD") else set()))
json.dump(out, open(sys.argv[3], "w"), indent=0, sort_keys=True)
