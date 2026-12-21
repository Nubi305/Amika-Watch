"""Where two runs of the same week differ: per turn what she was given (recall) and what she said; per day her facts and threads."""
import json, sys
a, b = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
quiet = len(sys.argv) > 3
nr = ns = 0
for x, y in zip(a["turns"], b["turns"]):
    if x["type"] == "delete":
        if x["deleted"] != y["deleted"]: print("DELETE differs", x["deleted"], y["deleted"])
        continue
    hands = x.get("path") not in (None, "her") or y.get("path") not in (None, "her")
    if (x.get("recall") or "") != (y.get("recall") or "") and not hands:
        nr += 1
        xa, ya = set((x.get("recall") or "").split("\n")), set((y.get("recall") or "").split("\n"))
        if not quiet:
            print(f'\n## {x["date"][8:]} {x["at"]} {x["say"]}\n  only A: {sorted(xa - ya)}\n  only B: {sorted(ya - xa)}')
    if x["said"] != y["said"] and not y.get("skipped"):
        ns += 1
        print(f'\n## {x["date"][8:]} {x["at"]} [{x["type"]}] {x["say"]}\n  A said ({x.get("path")}): {x["said"]}\n  B said ({y.get("path")}): {y["said"]}')
print(f"\nturns with a different recall (both her mind's): {nr}; with different words: {ns}")
for da, db in zip(a["days"], b["days"]):
    fa = {(f["key"], f["text"], f["event_on"]) for f in da["facts"]}; fb = {(f["key"], f["text"], f["event_on"]) for f in db["facts"]}
    ta = {(t["key"], t["state"], t["event_on"]) for t in da["threads"]}; tb = {(t["key"], t["state"], t["event_on"]) for t in db["threads"]}
    print(da["date"], "counts", da["counts"], db["counts"], "facts only A:", len(fa - fb), "only B:", len(fb - fa), "threads only A:", sorted(ta - tb), "only B:", sorted(tb - ta))
    for f in sorted(fa - fb): print("   A:", f)
    for f in sorted(fb - fa): print("   B:", f)
