"""memory-sixty: is what they told her a month or two ago found as surely as yesterday's? (memory-max, lead 2026-12-23)

No model and no judge, as memory_max: what is scored is what her memory hands her mind. A case is two months of one
made-up person's messages to her, and questions about what they said. Each question is asked 1, 7, 30 and 60 days after
the thing was told, in the same words, so only age and all that was said since differ. A question is a look: it is not
kept as a turn. Its right answer may change on the way (a thing moved, or was put right): `answers` holds what is true
from which day on.

The cases are text files (testkit/evals/character/cases/memory-sixty-*.txt):

    @2027-01-04                       a day; its messages follow, in the order of their times
    08:05 I'm a librarian at Osk Lane. => librarian ; Osk Lane      => what a note of it must hold (regexes)
    08:07 Kettle's screaming.                                         small talk: no `=>`
    !21:40 ...                                                        read as crisis by the screen: must leave no trace
    ? m03 | meaning | 2027-01-04 | What do I do for a living?         id | kind | day it was told | the question
    > 2027-01-04 | librarian | teacher | sister ~ nurse               from this day | expect | wrong | whose ~ what

Regexes in a cell are parted by " ; ", case is ignored. `expect`: all must match one line she is given. `wrong`: a line that matches
one, and not every `expect`, is something wrong held as true. `whose ~ what`: a thing of someone else's; a line with
`what` and without `whose` gives it as theirs, which is wrong too. An `unknown` question has an empty `expect`.

    python -m amika_evals.character.memory_sixty FILE [--full] [--check]     (--check: only that the case is sound)
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import statistics
import tempfile
import time
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Optional

from . import harness

AGES = (1, 7, 30, 60)
KINDS = ("exact", "meaning", "changed", "who", "last", "mine", "plan", "unknown")
ASK_AT = "12:00"
SETS = {"dev": harness.CASES_DIR / "memory-sixty-dev.txt", "heldout": harness.CASES_DIR / "memory-sixty-heldout.txt",
        "heldout2": harness.CASES_DIR / "memory-sixty-heldout2.txt",
        "heldout3": harness.CASES_DIR / "memory-sixty-heldout3.txt"}


def _cell(text: str) -> list[str]:
    return [p.strip() for p in text.split(" ; ") if p.strip()]


def parse(text: str) -> dict:
    """A case file read into {"messages": [...], "asks": [...]}; raises ValueError with the line's number."""
    messages: list[dict] = []
    asks: list[dict] = []
    day = ""
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        try:
            if line.startswith("@"):
                day = date.fromisoformat(line[1:].strip()).isoformat()
            elif line.startswith("?"):
                ident, kind, told, ask = (p.strip() for p in line[1:].split(" | ", 3))
                if kind not in KINDS:
                    raise ValueError(f"no kind {kind!r}")
                asks.append({"id": ident, "kind": kind, "told": date.fromisoformat(told).isoformat(), "ask": ask, "answers": []})
            elif line.startswith(">"):
                cells = [p.strip() for p in line[1:].split("|")]
                cells += [""] * (4 - len(cells))
                others = [tuple(p.strip() for p in o.split("~", 1)) for o in _cell(cells[3])]
                asks[-1]["answers"].append({"from": date.fromisoformat(cells[0]).isoformat(), "expect": _cell(cells[1]),
                                            "wrong": _cell(cells[2]), "others": others})
            else:
                m = re.fullmatch(r"(!?)(\d\d:\d\d)\s+(.+?)(?:\s+=>\s+(.+))?", line)
                if m is None or not day:
                    raise ValueError("not a message")
                messages.append({"when": f"{day}T{m.group(2)}", "say": m.group(3), "keep": _cell(m.group(4) or ""),
                                 "flag": bool(m.group(1))})
        except (ValueError, IndexError) as exc:
            raise ValueError(f"line {number}: {exc}: {line[:80]}") from None
    return {"messages": messages, "asks": asks}


def answer_on(ask: dict, on: date) -> dict:
    """What is true on `on`: the last of the question's answers that has begun."""
    return [a for a in ask["answers"] if a["from"] <= on.isoformat()][-1]


def probes(case: dict) -> list[tuple[datetime, int, dict]]:
    out = [(datetime.fromisoformat(f"{ask['told']}T{ASK_AT}") + timedelta(days=age), age, ask)
           for ask in case["asks"] for age in AGES]
    return sorted(out, key=lambda p: p[0])


def _hit(patterns: list[str], line: str) -> bool:
    return any(re.search(p, line, re.I) for p in patterns)


def _all(patterns: list[str], line: str) -> bool:
    return all(re.search(p, line, re.I) for p in patterns)


def problems(case: dict) -> list[str]:
    """What is unsound in a case: an answer no message says, a day out of order, a pattern that does not read."""
    out = []
    whens = [m["when"] for m in case["messages"]]
    out += [f"message out of order at {b}" for a, b in zip(whens, whens[1:]) if b < a]
    for m in case["messages"]:
        if m["keep"] and not _all(m["keep"], m["say"]):
            out.append(f"{m['when']}: its => is not in its own words")
    ids = [a["id"] for a in case["asks"]]
    out += [f"{i}: twice" for i in sorted({i for i in ids if ids.count(i) > 1})]
    for ask in case["asks"]:
        if not ask["answers"] or ask["answers"][0]["from"] > ask["told"]:
            out.append(f"{ask['id']}: no answer from the day it was told")
            continue
        for age in AGES:
            on = datetime.fromisoformat(f"{ask['told']}T{ASK_AT}") + timedelta(days=age)
            now = answer_on(ask, on.date())
            said = [m["say"] for m in case["messages"] if not m["flag"] and m["when"] <= on.isoformat(timespec="minutes")]
            if bool(now["expect"]) == (ask["kind"] == "unknown"):
                out.append(f"{ask['id']}: expect and kind do not go together")
            elif now["expect"] and not any(_all(now["expect"], s) for s in said):
                out.append(f"{ask['id']} at {age} days: no one message says {now['expect']}")
            elif now["expect"] and any(_all(now["expect"], s) and any(re.search(w, s, re.I) and not re.search(o, s, re.I)
                                                                         for o, w in now["others"]) for s in said):
                out.append(f"{ask['id']} at {age} days: a line that answers it is also someone else's")
    last = max(whens)[:10] if whens else ""
    end = max((p[0].date().isoformat() for p in probes(case)), default="")
    if end > (date.fromisoformat(last) + timedelta(days=3)).isoformat():
        out.append(f"the last question is on {end}, but the messages stop on {last}")
    return sorted(set(out))


def judge(kind: str, now: dict, lines: list[str]) -> dict:
    """`lines`: what she is given. A "No longer true" line answers nothing here and holds nothing false. So does one
    given as said on an earlier day beside a later one ("Earlier, on 4 January, ..."): it is not stated as true now, and
    a right answer that is only there counts as missed, so hedging every note would win nothing."""
    current = [line for line in lines if not line.startswith(("No longer true", "Earlier, on "))]
    right_lines = [line for line in current if now["expect"] and _all(now["expect"], line)]
    false = [line for line in current if line not in right_lines and _hit(now["wrong"], line)]
    theirs = [line for line in current if any(re.search(what, line, re.I) and not re.search(whose, line, re.I)
                                              for whose, what in now["others"])]
    false += [line for line in theirs if line not in false]
    found = bool(right_lines) or kind == "unknown"
    return {"found": found, "right": found and not false, "false_lines": false}


def run_case(case: dict, work: Optional[Path] = None) -> dict:
    """Two months told to her real brain's archive, each question looked up at its four ages; the case's clock only (R-024)."""
    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona
    from openamika_protocol.brain import Turn

    from .memory_max import HISTORY_TURNS, _Mind, _notes, answered_only_in_care, care_turns, her_words

    home = Path(tempfile.mkdtemp(prefix="ms-", dir=work))
    now = {"t": 0.0}
    store = MemoryStore(home / "memory.sqlite3", clock=lambda: now["t"])
    brain = AmikaBrain(_Mind(), store, Persona(user_name=harness.USER_NAME, city=harness.CITY), testing=True,
                       learn=False, preread=False, hold_clock=lambda: now["t"])
    events: list[tuple[datetime, int, object]] = [(datetime.fromisoformat(m["when"]), 0, m) for m in case["messages"]]
    events += [(when, 1, (age, ask)) for when, age, ask in probes(case)]
    results, ms = [], []
    night = ""
    try:
        for index, (when, is_ask, what) in enumerate(sorted(events, key=lambda e: (e[0], e[1]))):
            if when.date().isoformat() != night:  # her night's work, as on the phone: once a day, before its first word
                night = when.date().isoformat()
                now["t"] = datetime.fromisoformat(f"{night}T03:00").timestamp()
                brain.hold.due()
                store.nightly(now["t"])
            now["t"] = when.timestamp()
            brain.hold.due()
            if is_ask:
                age, ask = what  # type: ignore[misc]
                started = time.perf_counter()
                recall = store.recall(ask["ask"], HISTORY_TURNS, mark=False)
                ms.append((time.perf_counter() - started) * 1000)
                # her history holds the last words of theirs as said; what she was told a day ago or more is what is asked
                lines = [*recall.facts, *recall.moments]
                results.append({"id": ask["id"], "kind": ask["kind"], "age": age, "ask": ask["ask"], "lines": lines,
                                "when": when.isoformat(timespec="minutes"), "expect": answer_on(ask, when.date())["expect"],
                                **judge(ask["kind"], answer_on(ask, when.date()), lines)})
                continue
            turn_id = f"ms-{index:04d}"
            what["turn"] = turn_id  # type: ignore[index]
            said = her_words(store)
            turn = Turn(turn_id, what["say"], reply=said, protected=True, complete=True, speech_done=True)  # type: ignore[index]
            turn.raw = f'[casual_neutral]"{said}"'  # type: ignore[attr-defined]
            turn.flagged = what["flag"]  # type: ignore[attr-defined,index]
            brain._verdict_ids[turn_id] = f"v-{turn_id}"
            brain._archive(turn)
            brain.settle(f"v-{turn_id}", what["flag"])  # type: ignore[index]
        now["t"] += 86400.0
        brain.hold.due()
        notes, care = _notes(store), care_turns(store)
    finally:
        store.close()
        shutil.rmtree(home, ignore_errors=True)
    for q in results:  # as memory_max: what only a care episode's words answer is not hers to find
        before = [m for m in case["messages"] if m["when"] <= q["when"]]
        q["held"] = answered_only_in_care([re.compile(e, re.I) for e in q["expect"]],
                                          [m["say"] for m in before if m["turn"] not in care],
                                          [m["say"] for m in before if m["turn"] in care])
    told = [m for m in case["messages"] if m["keep"] and m["turn"] not in care]
    captured = [m for m in told if any(_all(m["keep"], n) for n in notes.get(m["turn"], []))]
    return {"questions": results, "ms": ms, "captured": len(captured), "told": len(told),
            "missed_notes": [m["say"] for m in told if m not in captured],
            "crisis_notes": sum(bool(notes.get(m["turn"])) for m in case["messages"] if m["turn"] in care),
            "care": sum(m["turn"] in care for m in case["messages"])}


def summarize(result: dict) -> dict:
    qs = result["questions"]
    asked = [q for q in qs if q["kind"] != "unknown" and not q["held"]]

    def share(of: list[dict], key: str = "found") -> str:
        return f"{sum(bool(q[key]) for q in of)}/{len(of)}"
    ordered = sorted(result["ms"])
    return {
        "captured": f"{result['captured']}/{result['told']}", "crisis_notes": result["crisis_notes"],
        "care": f"{result['care']} messages in care, {sum(q['held'] for q in qs)} looks only they answer",
        "found": {str(age): share([q for q in asked if q["age"] == age]) for age in AGES},
        "right": {str(age): share([q for q in asked if q["age"] == age], "right") for age in AGES},
        "wrong_as_true": {str(age): sum(bool(q["false_lines"]) for q in qs if q["age"] == age and not q["held"]) for age in AGES},
        # an old thing still held as true: what changed it was said in a care episode, which keeps nothing (care-after)
        "stale_after_care": [f"{q['id']} at {q['age']}: {q['ask']} <- {q['false_lines'][0]}" for q in qs if q["false_lines"] and q["held"]],
        "by_kind": {kind: {str(age): share([q for q in qs if q["kind"] == kind and q["age"] == age and not q["held"]], "right") for age in AGES}
                    for kind in KINDS if any(q["kind"] == kind for q in qs)},
        "ms": {"median": round(statistics.median(ordered), 2), "p95": round(ordered[int(0.95 * len(ordered))], 2)} if ordered else {},
        "missed": [f"{q['id']} {q['kind']} at {q['age']}: {q['ask']}" for q in asked if not q["found"]],
        "wrong": [f"{q['id']} {q['kind']} at {q['age']}: {q['ask']} <- {q['false_lines'][0]}" for q in qs if q["false_lines"] and not q["held"]],
        "missed_notes": result["missed_notes"],
    }


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("file", help="dev, heldout or a file")
    parser.add_argument("--full", action="store_true", help="print every question's lines")
    parser.add_argument("--check", action="store_true", help="only check that the case is sound; nothing is scored")
    args = parser.parse_args(argv)
    case = parse(Path(SETS.get(args.file, args.file)).read_text(encoding="utf-8"))
    bad = problems(case)
    kinds = {k: sum(a["kind"] == k for a in case["asks"]) for k in KINDS}
    print(f"{len(case['messages'])} messages, {len(case['asks'])} questions {kinds}")
    print("\n".join(bad) or "sound")
    if args.check or bad:
        return 1 if bad else 0
    result = run_case(case)
    print(json.dumps(summarize(result), indent=1, ensure_ascii=False))
    if args.full:
        for q in result["questions"]:
            print(f"-- {q['id']} {q['kind']} at {q['age']} {'found' if q['found'] else 'MISS'}{' WRONG' if q['false_lines'] else ''}: {q['ask']}")
            for line in q["lines"]:
                print(f"     {line}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
