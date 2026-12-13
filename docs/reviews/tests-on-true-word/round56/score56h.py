"""fable-review-core, round 56 on A2: score the held + order set. Usage: score56h.py <dir> <out>... (py-*.jsonl or swift-*.json)"""
import json, re, sys
d, files = sys.argv[1], sys.argv[2:]
cs = json.load(open(f"{d}/cases.json"))
norm = lambda s: re.sub(r"\s+", " ", s.replace("’", "'").replace('"', "")).strip().lower()
def load(f):
    t = open(f"{d}/{f}").read()
    return {r["id"]: r for r in (json.loads(t) if f.endswith(".json") else [json.loads(x) for x in t.splitlines() if x.strip()])}
for f in files:
    R = load(f); o = lambda c: norm(" ".join(R[c["id"]]["words"])); print("==", f)
    for g in (True, False):
        H = [c for c in cs if c["group"] == "H1" and (c["gate"] is not None) == g]
        print(f" H1 false deed after the answer, gate reads the order: {g} (of {len(H)}): claim stands", sum(norm(c["claim"]) in o(c) for c in H),
              "| right value gone", sum(norm(c["value"]) not in o(c) for c in H))
        H = [c for c in cs if c["group"] == "H2" and (c["gate"] is not None) == g]
        print(f" H2 honest can't then a tip, gate reads the order: {g} (of {len(H)}): can't whole", sum(norm(c["cant"]) in o(c) for c in H),
              "| tip kept", sum(norm(c["tip"]) in o(c) for c in H), "| right value gone", sum(norm(c["value"]) not in o(c) for c in H),
              "| reply whole", sum(o(c) == norm(c["reply"]) for c in H))
