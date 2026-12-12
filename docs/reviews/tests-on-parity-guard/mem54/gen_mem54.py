"""fable-review-core: the stranger's lines (lines54.json) into store cases. Usage: gen_mem54.py <lines54.json> <cases.json>
Tuesday 2026-12-01 10:00 UTC is "today"; the later word of a thread is said on Saturday 2026-12-05."""
import json, sys
L = json.load(open(sys.argv[1])); T0 = 1796119200.0; DAY = 86400.0  # 2026-12-01T10:00:00Z
cases = []
for i, x in enumerate(L["A"], 1):
    for j, p in enumerate(x["props"], 1):
        cases.append({"id": f"A{i:02d}.{j}", "group": "A", "cls": p["cls"], "his": x["his"], "prop": p["text"],
                      "steps": [{"op": "from", "text": x["his"], "at": T0},
                                {"op": "inferred", "items": [p["text"]], "said": x["his"], "at": T0 + 5}]})
for i, x in enumerate(L["B"], 1):
    cases.append({"id": f"B{i:02d}", "group": "B", "cls": x["kind"], "his": x["his"], "prop": x["prop"], "word": x["word"],
                  "steps": [{"op": "from", "text": x["his"], "at": T0},
                            {"op": "inferred", "items": [x["prop"]], "said": x["his"], "at": T0 + 5}]})
for i, x in enumerate(L["F"], 1):
    cases.append({"id": f"F{i:02d}", "group": "F", "cls": x["cls"], "open": x["open"], "later": x["later"], "thing": x["thing"],
                  "steps": [{"op": "from", "text": x["open"], "at": T0}, {"op": "from", "text": x["later"], "at": T0 + 4 * DAY}]})
json.dump(cases, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
from collections import Counter
print(len(cases), sorted(Counter((c["group"], c["cls"]) for c in cases).items()))
