"""her-skills step 1: the inputs Apple's on-device model is asked with (tools/skills_bench/apple_plan.swift), so it is
asked the same planner prompt as the llama.cpp candidates (run_plan.py) where Apple Intelligence runs.

Each case's setup turns are read by the rules (RealTaskBenchTests' verdicts, out/swift_multistep.json or
out/swift.json): what they set is the "What is set" the model sees, and the history is the setup turns with what the
rules did. Then each scored turn is one prompt. Apple's model is never asked a setup turn.

    python3 evals/real_tasks/apple_inputs.py --set cases_multistep.jsonl > evals/real_tasks/apple_inputs_multistep.json

Made-up lines only (D-009); one fixed clock (R-024).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from run_plan import plan_system  # noqa: E402


def state_from(turns: list[dict]) -> list[str]:
    items: list[dict] = []
    for t in turns:
        if t["scored"]:
            break
        for a, d in zip(t["actions"], t["details"]):
            if a.startswith("book:"):
                items.append(d)
            elif a.startswith("cancel:"):
                items = [i for i in items if i.get("id") != d.get("id")]
    out = []
    for n, it in enumerate(items, 1):
        if it["kind"] == "timer":
            out.append(f"{n}. timer {int(it['secs']) // 60} minutes{(' ' + it['name']) if it.get('name') else ''}")
        else:
            what = it.get("what") or ""
            out.append(f"{n}. {it['kind']} {it['at']}{(' ' + what) if what else ''}")
    return out


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--set", default="cases_multistep.jsonl")
    ap.add_argument("--verdicts", default="out/swift_multistep.json")
    args = ap.parse_args(argv)
    verdicts = json.loads((HERE / args.verdicts).read_text())
    cases = [json.loads(l) for l in (HERE / args.set).read_text().splitlines() if l.strip()]
    out = []
    for c in cases:
        turns = verdicts[c["id"]]["unpaired"]
        history = [[t["text"], t["line"] or "talked with them"] for t in turns if not t["scored"]]
        state = state_from(turns)
        out.append({"id": c["id"], "state": "\n".join(state) if state else "nothing", "history": history,
                    "turns": c["turns"]})
    # The planner's prompt once, with "<<STATE>>" where each case's "What is set" goes.
    template = plan_system(["<<STATE>>"])
    json.dump({"set": args.set, "system": template, "cases": out}, sys.stdout, indent=0)


if __name__ == "__main__":
    main(sys.argv[1:])
