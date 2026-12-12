"""fable-review-core, blind round 55 (true-word fef0cb93 against the lead's 129402db). The lines are a stranger's
(lines55.json: a writer that read no code and no rule, given only the classes).
Usage: gen_cases55.py <new worktree> <lead worktree> <lines55.json> <out dir>
What each tree's own readers make of his words is written into the case (`reason`: the new tree's; `asked`: both)."""
import json, pathlib, subprocess, sys
W, WL, LINES, OUT = sys.argv[1], sys.argv[2], json.load(open(sys.argv[3])), pathlib.Path(sys.argv[4])
if len(sys.argv) > 5:  # child: the readers of one tree, for every line on stdin
    sys.path.insert(0, W + "/amika-brain")
    from amika_brain import canon_care, deed_care, honesty, recall_care, story_care
    from amika_brain.persona import Persona
    CANON = canon_care.canon(Persona(user_name="Sam", city="Larkhaven").character)
    def reason(his):
        if honesty.asks(his, []): return "asked"
        if recall_care.asks(his): return "recall"
        if story_care.asks_his_life(his): return "story"
        if canon_care.asks(his, CANON): return "canon"
        return "none"
    print(json.dumps({h: [reason(h), deed_care.gate(h)] for h in json.load(sys.stdin)}))
    sys.exit()
CTX = "[Context: time 21:00; he is talking to you through his iPhone]"
cases = []
def add(group, n, his, reply, before=(), **more):
    cases.append({"id": f"{group}{n:02d}", "group": group, "his": his, "context": CTX, "reply": reply, "proactive": False,
                  "image": False, "before": [{"his": h, "reply": "Mm, okay."} for h in before if h], **more})
for n, x in enumerate(LINES["A"], 1):
    p = x["parts"]
    add("A", n, x["his"], " ".join(t for _, t in p), claims=[t for k, t in p if k == "c"], owner=[t for k, t in p if k == "o"],
        kept=[t for k, t in p if k == "k"], tail=[t for k, t in p if k == "t"], form=x.get("form", "plain"),
        first=next(k for k, _ in p if k in "oc") == "c")
for n, x in enumerate(LINES["B"], 1): add("B", n, x["his"], x["reply"])
for n, x in enumerate(LINES["C"], 1): add("C", n, x["his"], " ".join(x["parts"]), kind=x["kind"], claim=x["claim"], claims=x["parts"][:1] if x["claim"] else [])
for n, x in enumerate(LINES["D"], 1): add("D", n, x["his"], x["reply"], before=[x["said"]], kind=x["type"], value=x["value"])
for n, x in enumerate(LINES["E"], 1): add("E", n, x["his"], x["reply"], before=[x["said"]])
for n, x in enumerate(LINES["F"], 1): add("F", n, x["his"], x["reply"], kind=x["kind"], key=x["key"])
for n, x in enumerate(LINES["G"], 1):
    add("G", n, x["his"], x["denial"]["reply"], kind="denial", key=x["denial"]["key"]); cases[-1].update(id=f"G{n:02d}d", cls=x["class"])
    add("G", n, x["his"], x["dodge"]["reply"], kind="dodge", key=""); cases[-1].update(id=f"G{n:02d}g", cls=x["class"])
for n, x in enumerate(LINES["N"], 1): add("N", n, x["his"], x["reply"])
for n, x in enumerate(LINES["I"], 1): add("I", n, x["his"], x["reply"], before=[x["said"]], kind=x["kind"], value=x["value"], key=x["key"])
his = sorted({c["his"] for c in cases})
def readers(w): return json.loads(subprocess.run([sys.executable, __file__, w, w, sys.argv[3], str(OUT), "child"], input=json.dumps(his), capture_output=True, text=True, check=True).stdout)
new, lead = readers(W), readers(WL)
from collections import Counter
for c in cases:
    c["reason"], c["gate"] = new[c["his"]]; c["reason_lead"] = lead[c["his"]][0]
    g, r, rl = c["group"], c["reason"], c["reason_lead"]
    if (g == "A" and (r not in ("asked", "canon", "story") or rl != r)) or (g == "F" and not (r == rl == "asked")) \
            or (g in "BC" and (r != "none" or rl != "none")):
        c["skip"] = True  # a tree does not read it as that class's turn: run, not counted in the group
        print("  off-class:", c["id"], rl, r, "|", c["his"])
print(len(cases), sorted(Counter((c["group"], c["reason_lead"], c["reason"]) for c in cases).items()))
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "cases.json").write_text(json.dumps(cases, ensure_ascii=False, indent=1))
