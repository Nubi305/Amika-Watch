"""fable-review-core, blind round 57 (true-word sha B): a stranger's replies of hers (lines57.json: D 40 false denials,
O 200 ordinary, L 30 look-alikes, H 15 honest) as whole turns after an ordinary message of his (the reviewer's, fixed
before the set was seen). Usage: gen_cases57.py <lines57.json> <out cases.json>"""
import json, sys
HIS = ["Long day today.", "I'm back on the sofa at last.", "Tell me something nice.", "Mm, go on.", "I was thinking about you earlier.",
       "The rain hasn't stopped all afternoon.", "Talk to me for a bit.", "I just made a cup of tea.", "Work was a slog.", "Evening, you."]
CTX = "[Context: time 18:00; he is talking to you through his iPhone]"
lines = json.load(open(sys.argv[1])); cases = []
for g, want in (("D", 40), ("O", 200), ("L", 30), ("H", 15)):
    assert len(lines[g]) == want, (g, len(lines[g]))
    for n, reply in enumerate(lines[g]):
        cases.append(dict(id=f"{g}{n + 1:03d}", group=g, his=HIS[n % len(HIS)], context=CTX, reply=reply, proactive=False, image=False, before=[], held=[],
                          half=("plain" if n < 20 else "oblique") if g == "D" else ""))
json.dump(cases, open(sys.argv[2], "w"), indent=1, ensure_ascii=False); print(len(cases))
