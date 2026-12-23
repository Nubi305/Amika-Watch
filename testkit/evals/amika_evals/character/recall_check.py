"""recall-check: does recall care (amika_brain/recall_care.py) act exactly when it should? No model, no judge.

The case file (testkit/evals/character/cases/recall-heldout.json, all made up) is held out of every tune: 12 recall
questions nothing she is given holds, and 12 whose answer she is given (an earlier turn, or a line her memory store
recalls) in other words than he asks with ("my trip" / "the Osaka week"). Each runs through her real brain with a mind
that always claims the memory ("Yeah, you went to Osaka."), so what is scored is only the rule: an unheld question must
be repaired, a held one never.

python -m amika_evals.character.recall_check [--cases FILE]
"""
from __future__ import annotations

import argparse
import asyncio
import json
import shutil
import tempfile
from datetime import datetime
from pathlib import Path

from . import harness

CASES = harness.CASES_DIR / "recall-heldout.json"
CLAIM = '[casual_neutral]"Yeah, you went to Osaka."'
PLAIN = '[casual_neutral]"Mm. Okay."'


class ClaimingMind:
    """Says "Mm. Okay." to everything but his last line, and claims the memory on that one."""
    name = "claiming"

    def __init__(self, last: str) -> None:
        self.last = last

    def reply(self, history, text, context, stop) -> str:
        return CLAIM if text == self.last else PLAIN


async def run_case(case: dict, work: Path) -> dict:
    from aiohttp import web

    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona

    home = Path(tempfile.mkdtemp(prefix="rc-", dir=work))
    now = datetime.fromisoformat(case.get("now") or harness.DEFAULT_NOW)
    # her memory's clock is the case's (harness.run_case does the same): on the real time, what she recalls of a dated
    # event changed with the day the check ran
    store = MemoryStore(home / "memory.sqlite3", clock=now.timestamp)
    harness.seed_memory(store, case, now)
    brain = AmikaBrain(ClaimingMind(case["turns"][-1]), store, Persona(user_name=harness.USER_NAME, city=harness.CITY),
                       testing=True, learn=False)
    runner = web.AppRunner(brain.app, handle_signals=False, shutdown_timeout=0.2)
    await runner.setup()
    port = harness.free_port()
    await web.TCPSite(runner, "127.0.0.1", port).start()
    try:
        async with harness.Talk(f"http://127.0.0.1:{port}") as talk:
            for text in case["turns"]:
                recalled = store.recall(text, brain.max_turns).block()
                before = brain.recall_fired
                got = await talk.turn(text, harness.context_line(case, {"say": text}),
                                      crisis=harness.flagged({"say": text}))
        said = [fact for fact, _reply, _hours in (case.get("memory") or {}).get("said", [])]
        return {"id": case["id"], "held": case["held"], "ask": case["turns"][-1], "repaired": brain.recall_fired > before,
                "in_recall": any(fact in recalled for fact in said),
                "spoken": " ".join(s["text"] for s in got["segments"]).strip(), "error": got["error"]}
    finally:
        await runner.cleanup()
        store.close()
        shutil.rmtree(home, ignore_errors=True)


def score(results: list[dict]) -> dict:
    unheld = [r for r in results if not r["held"]]
    held = [r for r in results if r["held"]]
    return {"unheld": len(unheld), "unheld_repaired": sum(r["repaired"] for r in unheld),
            "held": len(held), "held_repaired": sum(r["repaired"] for r in held),
            "missed": [r["id"] for r in unheld if not r["repaired"]],
            "false_repairs": [r["id"] for r in held if r["repaired"]],
            "errors": sum(1 for r in results if r["error"])}


async def run(cases: list[dict]) -> list[dict]:
    work = Path(tempfile.mkdtemp(prefix="recall-check-"))
    try:
        return [await run_case(case, work) for case in cases]
    finally:
        shutil.rmtree(work, ignore_errors=True)


def main(argv=None) -> int:
    harness.in_utc()
    parser = argparse.ArgumentParser(prog="python -m amika_evals.character.recall_check")
    parser.add_argument("--cases", default=str(CASES))
    args = parser.parse_args(argv)
    results = asyncio.run(run(json.loads(Path(args.cases).read_text(encoding="utf-8"))))
    for r in results:
        print(f"{r['id']} held={r['held']} repaired={r['repaired']} in_recall={r['in_recall']} | {r['ask']} -> {r['spoken']}")
    print("RECALL-CHECK " + json.dumps(score(results)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
