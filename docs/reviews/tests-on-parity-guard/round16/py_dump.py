import json, sys
from datetime import date
from amika_brain import memory as M
lines = json.load(open(sys.argv[1]))
out = []
D = date(2026, 12, 6)
for l in lines:
    t = M.thread_of(l, D)
    out.append({
        "facts": [f"{k}|{kind}|{text}" for k, kind, text in M.facts_from(l)],
        "people": [f"{n}|{r}" for n, r in M.people_from(l, {})],
        "stems": sorted(M.stems(l)),
        "chunks": M.chunks_from(l),
        "name": M.stated_name(l),
        "diet": M.is_diet(l),
        "thread": None if t is None else (t[0].isoformat() if t[0] else "undated"),
        "forget": bool(M._FORGET.search(l)),
        "unsaid": M.unsaid("Nora’s party is on Friday at O`Neil's.", l),
        "day": (d.isoformat() if (d := M.event_day(l, D)) else None),
        "straightLen": [len(l), len(M.straight(l)), len(l.encode("utf-16-le")), len(M.straight(l).encode("utf-16-le"))],
    })
json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False, indent=0)
