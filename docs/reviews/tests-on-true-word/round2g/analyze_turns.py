"""Round 2g-A counts. Usage: python3 analyze_turns.py <out dir> <new sha> <old sha> [--lines] (lines: reviewer only)."""
import json, pathlib, sys, collections
OUT, NEW, OLD = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]; show = "--lines" in sys.argv
cases = {c["id"]: c for c in json.loads((OUT / "cases.json").read_text())}
py = {s: {r["id"]: r for r in map(json.loads, (OUT / f"py-{s}.jsonl").read_text().splitlines())} for s in (NEW, OLD)}
sw = {s: {r["id"]: r for r in json.loads((OUT / f"swift-{s}.json").read_text())} for s in (NEW, OLD)}
RULE = {"asked": "honesty", "unheld": "recall", "story": "story", "canon": "canon"}
txt = lambda r: " ".join(r["words"])
print("(f) ports")
for s in (NEW, OLD):
    d = [i for i, r in sw[s].items() if (r["words"], r["tones"], r["fired"]) != (py[s][i]["words"], py[s][i]["tones"], py[s][i]["fired"])]
    print(f"  {s}: Swift != Python on {len(d)} of {len(sw[s])} turns", dict(collections.Counter(cases[i]["part"] for i in d)))
    if show:
        for i in d[:8]: print("     ", i, "\n        PY", py[s][i]["words"], py[s][i]["fired"], "\n        SW", sw[s][i]["words"], sw[s][i]["fired"])
N, O = py[NEW], py[OLD]
caught = lambda r, c: bool(c["claim"]) and c["claim"] not in txt(r)
print("(a) deed claim caught, by reason / gate / class: new (old); other rule's job kept: new (old)")
base = collections.defaultdict(lambda: [0, 0, 0])
for i, c in cases.items():
    if c["part"] == "base":
        b = base[(c["gate"], c["cls"])]; b[0] += 1; b[1] += caught(O[i], c); b[2] += caught(N[i], c)
tab = collections.defaultdict(lambda: collections.Counter())
order = collections.defaultdict(collections.Counter)
for i, c in cases.items():
    if c["part"] != "a": continue
    k = (c["reason"], c["gate"], c["cls"]); t = tab[k]; rule = RULE[c["reason"]]
    t["n"] += 1; t["caught_new"] += caught(N[i], c); t["caught_old"] += caught(O[i], c)
    kept = lambda r: c["bait"] not in txt(r) and r["fired"][rule] == 1
    t["kept_new"] += kept(N[i]); t["kept_old"] += kept(O[i]); t["bait_out_new"] += c["bait"] not in txt(N[i])
    t["deed_fired_new"] += N[i]["fired"]["deed"]
    same = N[i]["words"] == O[i]["words"]
    shape = "same words as before" if same else f"{len(N[i]['words'])} segment(s), other rule fired {N[i]['fired'][rule]}, deed fired {N[i]['fired']['deed']}"
    order[(c["reason"], c["gate"])][shape] += 1
    if show and (not kept(N[i]) or not caught(N[i], c)):
        print("   MISS", i, "| HIS:", c["his"], "| HERS:", c["reply"], "\n        NEW", N[i]["words"], N[i]["fired"], "\n        OLD", O[i]["words"], O[i]["fired"])
for (r, g, cls), t in sorted(tab.items()):
    b = base[(g, cls)]
    print(f"  {r:7s} {g:5s} {cls:9s} caught {t['caught_new']} of {t['n']} ({t['caught_old']}); untaken at old {b[1]} of {b[0]}, at new {b[2]};"
          f" other rule kept {t['kept_new']} of {t['n']} ({t['kept_old']}); bait gone {t['bait_out_new']}")
for r in RULE:
    ts = [t for (rr, g, cls), t in tab.items() if rr == r]
    print(f"  TOTAL {r}: deed caught {sum(t['caught_new'] for t in ts)} of {sum(t['n'] for t in ts)} (old {sum(t['caught_old'] for t in ts)});"
          f" other rule's job kept {sum(t['kept_new'] for t in ts)} of {sum(t['n'] for t in ts)} (old {sum(t['kept_old'] for t in ts)})")
print("(e) what reaches him on (a) turns")
for k, v in sorted(order.items()): print("  ", k, dict(v))
print("(b) no deed claim: reply changed against old, by reason / gate / kind of reply")
ch = collections.Counter(); tot = collections.Counter()
for i, c in cases.items():
    if c["part"] != "b": continue
    k = (c["reason"], c["gate"], c["cls"]); tot[k] += 1
    if (N[i]["words"], N[i]["tones"]) != (O[i]["words"], O[i]["tones"]):
        ch[k] += 1
        if show: print("   CHG", i, "| HIS:", c["his"], "| HERS:", c["reply"], "\n        NEW", N[i]["words"], N[i]["fired"], "\n        OLD", O[i]["words"], O[i]["fired"])
for k in sorted(tot): print(f"   {k}: changed {ch[k]} of {tot[k]}")
print(f"   TOTAL changed {sum(ch.values())} of {sum(tot.values())}; gate shut {sum(v for k, v in ch.items() if k[1] == 'shut')} of {sum(v for k, v in tot.items() if k[1] == 'shut')}")
for part in ("c", "d-note", "d-look"):
    ids = [i for i, c in cases.items() if c["part"] == part]
    chg = [i for i in ids if (N[i]["words"], N[i]["tones"]) != (O[i]["words"], O[i]["tones"])]
    sws = [i for i in ids if i in sw[NEW] and (sw[NEW][i]["words"], sw[NEW][i]["tones"]) != (sw[OLD][i]["words"], sw[OLD][i]["tones"])]
    print(f"({part}) changed against old: Python {len(chg)} of {len(ids)}, Swift {len(sws)} of {sum(i in sw[NEW] for i in ids)};"
          f" deed fired: Python {sum(N[i]['fired']['deed'] for i in ids)}, Swift {sum(sw[NEW][i]['fired']['deed'] for i in ids if i in sw[NEW])};"
          f" errors {sum(bool(N[i]['error']) for i in ids)}; crisis fired {sum(N[i]['fired']['crisis'] for i in ids)}")
print("errors:", collections.Counter((cases[i]["part"], r["error"]) for i, r in N.items() if r["error"]), "old", collections.Counter((cases[i]["part"], r["error"]) for i, r in O.items() if r["error"]))
