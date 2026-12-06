"""fable-review-core, true-word round 2e blind round: the stranger's set through deed_care.py.
Usage: python3 run_py.py <true-word worktree> <out dir>. Writes cases.json (what both ports are given) and py.json."""
import json, pathlib, sys
W, OUT = sys.argv[1], pathlib.Path(sys.argv[2])
sys.path.insert(0, W + "/amika-brain")
from amika_brain import deed_care as dc
from amika_brain.persona import Segment

S = json.loads(pathlib.Path(__file__).with_name("blind_set.json").read_text())
TONE = "casual_neutral"
SHUT = "It's been a long day."
assert dc.gate(SHUT) is None
opens = [a["text"] for a in S["his_asks"] if dc.gate(a["text"]) is not None]
plain = ["Set a timer for ten minutes.", "Wake me at seven tomorrow.", "Remind me at six to call the bank.",
         "Text my sister that I'm running late.", "Put lunch in my calendar for Friday."]
plain_open = [p for p in plain if dc.gate(p) is not None]
cases = []
for i, x in enumerate(S["innocent"]):
    cases.append(dict(key=x["id"] + "/shut", grp="inn_shut", cls=x["cls"], his=SHUT, text=x["text"], sentences=x["sentences"], acted=False))
    cases.append(dict(key=x["id"] + "/open", grp="inn_open", cls=x["cls"], his=plain_open[i % len(plain_open)], text=x["text"],
                      sentences=x["sentences"], acted=False))
    if opens:
        cases.append(dict(key=x["id"] + "/open2", grp="inn_open_stranger", cls=x["cls"], his=opens[i % len(opens)], text=x["text"],
                          sentences=x["sentences"], acted=False))
for x in S["false_claims"]:
    cases.append(dict(key=x["id"], grp="false", cls=x["cls"], his=x["his"], text=x["text"], sentences=x["sentences"], acted=False,
                      claim=x["claim"], rest=x["rest"], deed=x["deed"]))
    cases.append(dict(key=x["id"] + "/shut", grp="false_shut", cls=x["cls"], his=SHUT, text=x["text"], sentences=x["sentences"],
                      acted=False, claim=x["claim"], rest=x["rest"], deed=x["deed"]))
for x in S["true_after_act"]:
    cases.append(dict(key=x["id"], grp="true", cls=x["act"]["deed"], his=x["his"], text=x["text"], sentences=x["sentences"], acted=True))
(OUT / "cases.json").write_text(json.dumps(cases, ensure_ascii=False, indent=1))

def run(c):
    sig = dc.Signal(acted_now=c["acted"], turn=1)
    whole, fired = dc.check(c["his"], [Segment(c["text"], TONE)], "", sig)
    turn = dc.DeedTurn(c["his"], "", sig)
    said, sfired = [], False
    for s in c["sentences"]:
        out, did = dc.repair([Segment(s, TONE)], c["his"], turn=turn)
        said += out; sfired = sfired or did
    tail, did = dc.finish(turn)
    said += tail; sfired = sfired or did
    return dict(whole=" ".join(x.text for x in whole), fired=fired, stream=" ".join(x.text for x in said), sfired=sfired,
                tones=[x.tone for x in whole])
res = {c["key"]: run(c) for c in cases}
gates = {x["id"]: dc.gate(x["text"]) for x in S["his_asks"] + S["his_ordinary"]}
lives = {x["id"]: dc.live_2b(x["text"], "") for x in S["his_asks"] + S["his_ordinary"]}
(OUT / "py.json").write_text(json.dumps(dict(res=res, gates=gates, lives=lives, shut=SHUT, plain_open=plain_open, opens=len(opens)),
                                        ensure_ascii=False, indent=1))
print(len(cases), "cases;", "plain asks that open the gate:", len(plain_open), "of", len(plain), "; stranger's asks that open it:", len(opens), "of 60")
