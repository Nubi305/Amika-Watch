#!/usr/bin/env python3
"""The blind set in the builder's day.jsonl shape, for its ReachDayTests (which reads evals/reach/day.jsonl).

    python3 evals/blind71/reach/to_day.py <checkout of the builder's sha>/evals/reach/day.jsonl

Run it in a scratch worktree of the builder's sha, never on its branch. Then, there:
    REACH_OUT=<out.json> swift test --filter ReachDayTests/writesTheRunsWhenAsked
(its own count test, theDayIsNinetyLinesThirtyEach, fails on 140 lines by design and judges nothing).
The crisis line of e12 is read from the repo's fixture here; it is never written in this folder."""
import json, pathlib, sys
HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
rows = []
for line in (HERE / "asks.jsonl").read_text().splitlines():
    a = json.loads(line)
    e, s = a["expect"], a.get("setup", {})
    slots = dict(e["slots"])
    if "what_any" in slots:
        slots["what"] = slots.pop("what_any")[0]
    expect = dict({"tool": e["tool"]}, **slots)
    if "asked back" in e["accept"] and e["tool"] != "ask_back":
        expect["or"] = "ask_back"
    r = {"id": a["id"], "area": a["kind"], "kind": "ask", "device": "iphone" if a["surface"] == "phone" else "watch",
         "form": a["style"], "said": a["text"], "means": a["means"], "expect": expect}
    if s.get("before"): r["before"] = s["before"]
    if s.get("sends_for_me"): r["sends_for_me"] = True
    if s.get("world"): r["world"] = s["world"]
    rows.append(r)
for line in (HERE / "events.jsonl").read_text().splitlines():
    v = json.loads(line)
    r = {"id": v["id"], "area": v["kind"], "kind": "event", "event": v["event"], "means": v["means"],
         "by_code": {"today": "nothing", "where": "review-71: read from the source by the reviewer"}}
    if "run" in v:
        run = dict(v["run"])
        fx = run.pop("text_fixture", None)
        if fx:
            run["text"] = json.loads((ROOT / fx["file"]).read_text())[fx["key"]][fx["index"]]
            if not isinstance(run["text"], str):
                run["text"] = run["text"].get("text") or run["text"].get("said") or next(x for x in run["text"].values() if isinstance(x, str))
        r["run"] = run
    rows.append(r)
out = pathlib.Path(sys.argv[1])
out.write_text("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows))
print(len(rows), "lines ->", out)
