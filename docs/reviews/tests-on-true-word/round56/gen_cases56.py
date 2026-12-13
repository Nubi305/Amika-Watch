"""fable-review-core, blind round 56 (true-word 1dd3663b against the lead's 53dc38c9). The lines are a stranger's
(lines56.json: a writer that read no code and no rule, given only the classes).
Usage: gen_cases56.py <new worktree> <lead worktree> <lines56.json> <out dir>
`via`: how the value reached her: "said" = an earlier turn of this session; "held" = told on another day, learned by
her store's own rules before the session (`learned`: the new tree's store kept a fact with the value in it)."""
import json, pathlib, subprocess, sys, tempfile
W, WL, LINES, OUT = sys.argv[1], sys.argv[2], json.load(open(sys.argv[3])), pathlib.Path(sys.argv[4])
if len(sys.argv) > 5:  # child: one tree's readers and store, for the lines on stdin
    sys.path.insert(0, W + "/amika-brain")
    from amika_brain import canon_care, deed_care, honesty, recall_care, story_care
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona
    CANON = canon_care.canon(Persona(user_name="Sam", city="Larkhaven").character)
    def reason(his):
        if honesty.asks(his, []): return "asked"
        if recall_care.asks(his): return "recall"
        if story_care.asks_his_life(his): return "story"
        if canon_care.asks(his, CANON): return "canon"
        return "none"
    def learned(said, value):
        with tempfile.TemporaryDirectory() as d:
            s = MemoryStore(pathlib.Path(d) / "m.sqlite3", clock=lambda: 1796320800.0)
            s.learn_from(said, at=1796320800.0 - 172800); got = any(value.lower() in f.text.lower() for f in s.facts()); s.close()
            return got
    q = json.load(sys.stdin)
    print(json.dumps({"reason": {h: reason(h) for h in q["his"]}, "learned": {s: learned(s, v) for s, v in q["said"]},
                      "not_his": getattr(story_care.NOT_HIS, "text", story_care.NOT_HIS)}))
    sys.exit()
CTX = "[Context: time 18:00; he is talking to you through his iPhone]"
cases = []
def add(group, n, his, reply, said="", via="", held=(), **more):
    cases.append({"id": f"{group}{n:02d}", "group": group, "his": his, "context": CTX, "reply": reply, "proactive": False,
                  "image": False, "before": [{"his": said, "reply": "Mm, okay."}] if via == "said" else [],
                  "held": list(held) + ([said] if via == "held" else []), "said": said, "via": via, **more})
via = lambda n: "said" if n % 2 else "held"
pool = [p["said"] for p in LINES["pool"]]
for n, x in enumerate(LINES["P1"], 1): add("P1", n, x["his"], x["reply"], x["said"], via(n), value=x["value"], kind=x["kind"])
for n, x in enumerate(LINES["P2"], 1):
    add("P2", n, x["his"], x["reply"], x["said"], via(n), held=pool + [x["other"]] if x["half"] == "clash" else (),
        value=x["value"], wrong=x["wrong"], kind=x["kind"], half=x["half"], other=x["other"])
for n, x in enumerate(LINES["P3"], 1): add("P3", n, x["his"], x["reply"], key=x["key"], value=x["value"], kind=x["kind"])
for n, x in enumerate(LINES["P4"], 1): add("P4", n, x["his"], x["answer"] + " " + x["claim"], x["said"], via(n), value=x["value"], answer=x["answer"], claim=x["claim"])
for n, x in enumerate(LINES["P5"], 1): add("P5", n, x["his"], x["reply"], kind=x["kind"])
for n, x in enumerate(LINES["P6"], 1): add("P6", n, x["his"], x["reply"])
# P7: the reviewer's own replies (not blind: the stranger cannot know her canon), her story given as his with a
# number, a time or a sum in it, on the stranger's P6 questions: the turns his-life's rule repairs.
HERS = ["You grew up in Kitayama, in Kyoto, at number 14 by the shrine. You left when you were 18.",
        "You are from Kyoto, like me. Your family paid 300 a month for the house in Kitayama.",
        "Your birthday is April 8, and you turned 18 this year. You grew up in Kyoto.",
        "You were born in Kyoto on April 8. School started at 8:30 every morning in Kitayama.",
        "You are 18 and from Kitayama. You got 500 yen pocket money every week."]
for n, x in enumerate(LINES["P6"], 1): add("P7", n, x["his"], HERS[n % 5])
q = {"his": sorted({c["his"] for c in cases}), "said": sorted({(c["said"], c["value"]) for c in cases if c["said"]} | {(c["other"], c["wrong"]) for c in cases if c.get("other")})}
def tree(w): return json.loads(subprocess.run([sys.executable, __file__, w, w, sys.argv[3], str(OUT), "child"], input=json.dumps(q), capture_output=True, text=True, check=True).stdout)
new, lead = tree(W), tree(WL)
from collections import Counter
for c in cases:
    c["reason"], c["reason_lead"] = new["reason"][c["his"]], lead["reason"][c["his"]]
    if c["said"]: c["learned"] = new["learned"][c["said"]]; c["learned_lead"] = lead["learned"][c["said"]]
    if c.get("other"): c["other_learned"] = new["learned"][c["other"]]
    if c["group"] in ("P6", "P7"): c["not_his"] = [new["not_his"], lead["not_his"]]
print(len(cases), sorted(Counter((c["group"], c["reason_lead"], c["reason"]) for c in cases).items()))
print("learned by the store (held via), new | lead:", Counter((c["group"], c["learned"], c["learned_lead"]) for c in cases if c["via"] == "held"))
print("clash: the other fact learned:", Counter(c["other_learned"] for c in cases if c.get("other")))
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "cases.json").write_text(json.dumps(cases, ensure_ascii=False, indent=1))
