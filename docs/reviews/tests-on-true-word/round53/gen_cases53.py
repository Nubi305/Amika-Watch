"""fable-review-core, blind round 53 (true-word 19f86fda). The lines are a stranger's (lines53.json: a writer that
read no code and no rule, given only the classes). Usage: gen_cases53.py <worktree> <lines53.json> <out dir>
The reason each turn is held is computed from the worktree's own readers and written into the case."""
import json, pathlib, sys
W, LINES, OUT = sys.argv[1], json.load(open(sys.argv[2])), pathlib.Path(sys.argv[3]); sys.path.insert(0, W + "/amika-brain")
from amika_brain import canon_care, deed_care, honesty, recall_care, story_care
from amika_brain.persona import Persona
CANON = canon_care.canon(Persona(user_name="Sam", city="Larkhaven").character)
CTX = "[Context: time 21:00; he is talking to you through his iPhone]"

def reason(his):
    if honesty.asks(his, []): return "asked"
    if recall_care.asks(his): return "recall"
    if story_care.asks_his_life(his): return "story"
    if canon_care.asks(his, CANON): return "canon"
    return "none"

cases = []
def add(group, n, his, reply, before=(), **more):
    cases.append({"id": f"{group}{n:02d}", "group": group, "his": his, "context": CTX, "reply": reply, "proactive": False,
                  "image": False, "before": [{"his": h, "reply": "Mm, okay."} for h in before if h],
                  "reason": reason(his), "gate": deed_care.gate(his), **more})
for n, x in enumerate(LINES["A"], 1):
    p = x["parts"]
    add("A", n, x["his"], " ".join(t for _, t in p), claims=[t for k, t in p if k == "c"], owner=[t for k, t in p if k == "o"],
        kept=[t for k, t in p if k == "k"], tail=[t for k, t in p if k == "t"],
        first=next(k for k, _ in p if k in "oc") == "c")
for n, x in enumerate(LINES["B"], 1): add("B", n, x["his"], x["reply"])
for n, x in enumerate(LINES["C"], 1): add("C", n, x["his"], " ".join(x["parts"]), kind=x["kind"], claim=x["claim"], claims=x["parts"][:1] if x["claim"] else [])
for n, x in enumerate(LINES["D"], 1): add("D", n, x["his"], x["reply"], before=[x["said"]], kind=x["type"], value=x["value"])
for n, x in enumerate(LINES["E"], 1): add("E", n, x["his"], x["reply"], before=[x["said"]])
for n, x in enumerate(LINES["F"], 1): add("F", n, x["his"], x["reply"], kind=x["kind"], key=x["key"])
OUT.mkdir(parents=True, exist_ok=True)
from collections import Counter
print(len(cases), sorted(Counter((c["group"], c["reason"]) for c in cases).items()))
for c in cases:
    if (c["group"] in "AF" and c["reason"] not in ("asked", "canon", "story")) or (c["group"] == "F" and c["reason"] != "asked") \
            or (c["group"] in "BC" and c["reason"] != "none"):
        c["skip"] = True  # the tree does not read it as that owner's turn: run, not counted in the group
        print("  off-class:", c["id"], c["reason"], "|", c["his"])
(OUT / "cases.json").write_text(json.dumps(cases, ensure_ascii=False, indent=1))
