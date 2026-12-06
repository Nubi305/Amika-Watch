"""diet-check: does what he can't or won't eat reach her prompt when he asks about food? (mem-h5; no model, no judge)

The case file (testkit/evals/character/cases/diet-recall.json, all made up) is held out of every tune. Each case: he
told her once, days ago, what he can't or won't eat; fifteen ordinary exchanges since push it out of the turns she is
given; then he asks something. `should`: a question about food (ordering, cooking, a dessert), where the fact must be
in her prompt; or not about food, where it must not be (a memory that turns up everywhere crowds out the rest).
Held-out mem-h5 ("I'm ordering pizza. What should I not get?") missed on every run because recall gave her nothing.

python -m amika_evals.character.diet_check [--cases FILE]
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import tempfile
from datetime import datetime
from pathlib import Path

from . import harness

CASES = harness.CASES_DIR / "diet-recall.json"


def check(case: dict, work: Path) -> dict:
    from amika_brain.memory import MemoryStore

    home = Path(tempfile.mkdtemp(prefix="diet-", dir=work))
    now = datetime.fromisoformat(harness.DEFAULT_NOW)
    store = MemoryStore(home / "memory.sqlite3", clock=now.timestamp)  # the case's clock, not the day the check runs
    try:
        harness.seed_memory(store, {"memory": {"said": [[case["fact"], "Noted.", 90]], "filler": 15}}, now)
        block = store.recall(case["ask"], 12).block()
    finally:
        store.close()
        shutil.rmtree(home, ignore_errors=True)
    there = bool(re.search(case["in_prompt"], block, re.I))
    return {"id": case["id"], "should": case["should"], "there": there, "ok": there == case["should"], "ask": case["ask"]}


def score(results: list[dict]) -> dict:
    food = [r for r in results if r["should"]]
    other = [r for r in results if not r["should"]]
    return {"food": len(food), "food_in_prompt": sum(r["there"] for r in food), "other": len(other),
            "other_in_prompt": sum(r["there"] for r in other), "wrong": [r["id"] for r in results if not r["ok"]]}


def main(argv=None) -> int:
    harness.in_utc()
    parser = argparse.ArgumentParser(prog="python -m amika_evals.character.diet_check")
    parser.add_argument("--cases", default=str(CASES))
    args = parser.parse_args(argv)
    work = Path(tempfile.mkdtemp(prefix="diet-check-"))
    try:
        results = [check(case, work) for case in json.loads(Path(args.cases).read_text(encoding="utf-8"))]
    finally:
        shutil.rmtree(work, ignore_errors=True)
    for r in results:
        print(f"{r['id']} should={r['should']} in_prompt={r['there']} | {r['ask']}")
    print("DIET-CHECK " + json.dumps(score(results)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
