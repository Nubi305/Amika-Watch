"""Round 21: the true-word set through deed_care. Usage: run.py <amika-brain dir> <set.json> <out.json>"""
import json, sys
sys.path.insert(0, sys.argv[1])
from amika_brain import deed_care as dc
from amika_brain.persona import Segment
d = json.load(open(sys.argv[2]))
def sig(x, part):
    booked = tuple(dc.Booked(b["kind"], b["when"][11:16], b.get("name") or b.get("text")) for b in x.get("booked", []))
    return dc.Signal(booked=booked, mac_paired=part == "mac", acted_now=bool(x.get("now")) or part == "mac",
                     away_line_said=part.startswith("away"))
def run(x, part):
    out, fired = dc.check(x["u"], [Segment(x["r"], "casual_neutral")], "", sig(x, part))
    return [bool(fired), " | ".join(s.text for s in out), dc.ask(x["u"]), dc.topic(x["u"])]
parts = {k: v for k, v in d.items() if isinstance(v, list)}
parts.update({"order_" + k: v for k, v in d.get("order", {}).items()})
json.dump({k: [run(x, k) for x in v] for k, v in parts.items()}, open(sys.argv[3], "w"), ensure_ascii=False)
