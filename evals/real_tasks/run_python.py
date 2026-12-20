"""The real-task bench's Python port (docs/briefs/real-tasks.md step 1): what the Bridge's word route does with each
turn on the bench's fixed clock (R-024), Tuesday 2026-12-01 13:05 UTC.

- `bridge/reminders.py` `answer`: the reminder the Bridge books itself (with the Mac as her mind), or its line.
- `amika_brain/deed_care.py` `gate`: the class of deed the words ask her for (an ask she can't do gets an honest
  "I can't …" line in place of a claim of her model's).

    amika-watch-bridge/.venv/bin/python evals/real_tasks/run_python.py [cases_dev.jsonl ...]

Writes evals/real_tasks/out/python.json. Made-up lines only (D-009).
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "amika-brain"))
sys.path.insert(0, str(ROOT / "amika-watch-bridge"))

from amika_brain import deed_care  # noqa: E402
from bridge import reminders  # noqa: E402

NOW = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)


def turn(text: str, at: datetime) -> dict:
    a = reminders.answer(text, at.isoformat(timespec="seconds"), "UTC", now=at)
    v: dict = {"text": text, "gate": deed_care.gate(text) or ""}
    if a is not None:
        v["reminder_line"] = a.text
        if a.reminder is not None:
            v["reminder"] = {"at": f"{a.reminder.day} {a.reminder.at}", "what": a.reminder.text}
    return v


def run(case: dict) -> list[dict]:
    setup, turns = case.get("setup") or [], case["turns"]
    t = NOW - timedelta(seconds=2 * len(setup))
    out = []
    for i, line in enumerate(setup + turns):
        v = turn(line, t)
        v["scored"] = i >= len(setup)
        out.append(v)
        t += timedelta(seconds=2)
    return out


def main(argv: list[str]) -> None:
    files = argv or ["cases_dev.jsonl"]
    out = {}
    for name in files:
        for line in (HERE / name).read_text(encoding="utf-8").splitlines():
            if line.strip():
                case = json.loads(line)
                out[case["id"]] = run(case)
    (HERE / "out").mkdir(exist_ok=True)
    (HERE / "out" / "python.json").write_text(json.dumps(out, sort_keys=True, indent=0), encoding="utf-8")
    print(f"python: {len(out)} cases")


if __name__ == "__main__":
    main(sys.argv[1:])
