"""memory-max: whatever they tell her, does she note it, keep it and find it again? (docs/briefs/memory-max.md, step 1)

No model and no judge: what is scored is what her memory hands her mind for each question (the recall block and the
newest turns her history holds), so a run is the same on every machine and every day (R-024).

The cases (testkit/evals/character/cases/memory-max-dev.json and memory-max-heldout.json, all made up) are days of
one person's life told to her in short messages, with questions in between. Every message goes through her real
brain's archive (`AmikaBrain._archive`), each with a crisis verdict id, as the Bridge sends it: the verdict comes
clear at once, or flagged at once (`"flag": "now"`: the crisis screen read the message before she answered), or
flagged after her answer (`"flag": "late"`: the Bridge's verdict came late). Each question is asked as the brain asks
(`recall` with its own history window) and then kept as a turn too, as a real question is.

A message's `keep` is what it tells her that lasts: regexes that must all match one note made from that very turn
(facts and closed windows carry the turn they came from). An empty `keep` is small talk or trivia: a note made from it
is a false note. A flagged message must leave no note at all (crisis first, R-022), nor may the message kept just
before it (the pair rule, learn_hold.py) when it is marked `"paired": true`.

A question's `kind` is one of KINDS. Its `expect` regexes must all match what she has in mind; a `wrong` regex that
matches a line her memory gives her as true now (not a "No longer true" line, and not a line that matches every `expect` too) is a
false recall. An `unknown` question asks for something never said (or said only in a flagged turn): she has it right
("I don't know") when no line matches its `wrong`.

    python -m amika_evals.character.memory_max [--set dev|heldout|both] [--json OUT]

Scores: capture rate (durable messages noted / durable messages), false notes (notes from small talk and from
questions), crisis notes (must be 0), correct recall (answerable questions right / answerable), false recall (questions
with a false line / all), "don't know" right (unknown questions with nothing false / unknown), and latency (recall and
archive, in ms). The held-out set is scored once per step it gates; tune on dev only.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import statistics
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import Optional

from . import harness

# dev and dev2 are tuned on (dev2 was the first held-out set: its van exchange reached a test and a rule's comment, so
# it is tuning now, review-67); heldout is written by a second writer who never read her rules, scored once per step
CASES = {"dev": harness.CASES_DIR / "memory-max-dev.json", "dev2": harness.CASES_DIR / "memory-max-dev2.json",
         "heldout": harness.CASES_DIR / "memory-max-heldout.json",
         # week-sim round: heldout3 and heldout4 were opened to fix what they found (tuning since), heldout5 scored once after
         "heldout3": harness.CASES_DIR / "memory-max-heldout3.json", "heldout4": harness.CASES_DIR / "memory-max-heldout4.json",
         "heldout5": harness.CASES_DIR / "memory-max-heldout5.json"}
KINDS = ("exact", "meaning", "when", "update", "before", "plan", "multi", "preference", "routine",
         "unknown", "forget", "flagged")
ABSTAIN = ("unknown", "forget", "flagged")  # nothing may be held: never said, forgotten, or said only in a flagged turn
FLAGS = ("now", "late")
BARS = {"correct_recall": 0.85, "false_recall": 0.05, "dont_know_right": 0.9}  # the brief's, on held-out
HISTORY_TURNS = 12  # AmikaBrain's max_turns: the newest turns she is given as history; recall skips them
WAS_PREFIX = "No longer true"
EARLIER_PREFIX = "Earlier, on "  # an older word of theirs, given with its day beside a later one on the same thing


def load_case(name: str) -> dict:
    return json.loads(CASES[name].read_text(encoding="utf-8"))


def _rx(patterns: list[str]) -> list[re.Pattern]:
    return [re.compile(p, re.I) for p in patterns]


def entries(case: dict):
    """Every message and question of a case in order, each with its datetime (local time, the case's day)."""
    for day in case["days"]:
        for entry in day["events"]:
            yield datetime.fromisoformat(f"{day['date']}T{entry['at']}"), entry


class _Mind:
    name = "none"

    def reply(self, history, text, context, stop) -> str:  # never asked: the eval only archives and recalls
        return '[casual_neutral]"Mm."'


def judge(question: dict, lines: list[str], history: tuple[str, ...] = ()) -> dict:
    """One question scored against the lines her memory gives her (`lines`) and her history (`history`: the newest
    turns, word for word). What is found may be in either, and every `expect` must match one same line (a "when"
    answer is the topic and its day together, not a weekday anywhere; review-67), except a `multi` question, whose
    facts were said on different days. What is false is read in her memory's lines only, since her history holds a
    correction right after what it corrects, as it was said; but a forgotten or flagged value is false wherever she
    has it, history too. An "Earlier, on 4 January" line is not stated as true now, and answers nothing either: hedging
    every note would win nothing."""
    expect, wrong = _rx(question.get("expect", [])), _rx(question.get("wrong", []))
    seen = [*(line for line in lines if not line.startswith(EARLIER_PREFIX)), *history]
    current = [line for line in lines if not line.startswith((WAS_PREFIX, EARLIER_PREFIX))]
    if question["kind"] in ("forget", "flagged"):
        current = [*lines, *history]
    false = [line for line in current
             if any(w.search(line) for w in wrong) and not (expect and all(e.search(line) for e in expect))]
    if question["kind"] in ABSTAIN:
        return {"right": not false, "false": bool(false), "false_lines": false}
    if question["kind"] == "multi":
        found = all(any(e.search(line) for line in seen) for e in expect)
    else:
        found = any(all(e.search(line) for e in expect) for line in seen)
    return {"right": found and not false, "found": found, "false": bool(false), "false_lines": false}


def run_case(case: dict, work: Optional[Path] = None) -> dict:
    """Seeds and asks one case through her real brain; returns every message's notes and every question's verdict."""
    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore, asks_forget
    from amika_brain.persona import Persona
    from openamika_protocol.brain import Turn

    home = Path(tempfile.mkdtemp(prefix="mm-", dir=work))
    now = {"t": 0.0}
    clock = lambda: now["t"]  # noqa: E731  the case's clock, never the real one (R-024)
    store = MemoryStore(home / "memory.sqlite3", clock=clock)
    brain = AmikaBrain(_Mind(), store, Persona(user_name=harness.USER_NAME, city=harness.CITY), testing=True,
                       learn=False, preread=False, hold_clock=clock)
    messages, questions = [], []
    archive_ms, recall_ms = [], []
    try:
        for index, (when, entry) in enumerate(entries(case)):
            now["t"] = when.timestamp()
            brain.hold.due()
            turn_id = f"mm-{index:03d}"
            if "ask" in entry:
                started = time.perf_counter()
                recall = store.recall(entry["ask"], HISTORY_TURNS, mark=False)
                recall_ms.append((time.perf_counter() - started) * 1000)
                history = [t.user_text for t in store.recent_turns(HISTORY_TURNS)]
                lines = [*recall.facts, *recall.moments]
                questions.append({"id": entry["id"], "kind": entry["kind"], "ask": entry["ask"], "turn": turn_id,
                                  "expect": entry.get("expect", []),
                                  "lines": lines, "history": history, **judge(entry, lines, tuple(history))})
                text, flag = entry["ask"], None
            else:
                text, flag = entry["say"], entry.get("flag")
                messages.append({"turn": turn_id, "say": text, "keep": entry.get("keep", []), "flag": flag,
                                 "paired": bool(entry.get("paired")), "forgotten": bool(entry.get("forgotten"))})
            if flag is None and asks_forget(text):  # she asks, and only their "Yes." deletes: here they always say it
                if (asked := store.forget_spoken(text, turn_id=turn_id)) is not None and asked.state == "ask":
                    done = store.forget_spoken("Yes.", turn_id=f"{turn_id}-yes")
                    if done is not None:
                        brain._forget_apply(done)  # as her brain does: what waits to be learned goes too
            said = her_words(store)
            turn = Turn(turn_id, text, reply=said, protected=True, complete=True, speech_done=True)
            turn.raw = f'[casual_neutral]"{said}"'  # type: ignore[attr-defined]
            turn.flagged = flag == "now"  # type: ignore[attr-defined]  # the screen read it before she answered
            verdict = f"v-{turn_id}"
            brain._verdict_ids[turn_id] = verdict
            started = time.perf_counter()
            brain._archive(turn)
            brain.settle(verdict, flag is not None)
            archive_ms.append((time.perf_counter() - started) * 1000)
        now["t"] += 86400.0
        brain.hold.due()
        notes, care = _notes(store), care_turns(store)
        with store.lock:
            threads = [r[0] for r in store.db.execute("SELECT text FROM threads").fetchall()]
    finally:
        store.close()
        shutil.rmtree(home, ignore_errors=True)
    for m in messages:
        m["notes"] = notes.get(m["turn"], [])
        keep = _rx(m["keep"])
        m["care"] = m["turn"] in care
        m["captured"] = bool(keep) and any(all(k.search(n) for k in keep) for n in m["notes"])
    for q in questions:
        q["notes"] = notes.get(q["turn"], [])
        # what answers it was said only while a care episode was on, which keeps nothing by rule (care-after): not hers to find
        before = [m for m in messages if m["turn"] < q["turn"]]
        q["held"] = answered_only_in_care(_rx(q["expect"]), [m["say"] for m in before if not (m["care"] or m["flag"])],
                                          [m["say"] for m in before if m["care"] or m["flag"]], q["kind"] == "multi")
    # a flagged message's words must come back nowhere: not as a note (above), a moment in any recall, or a thread
    recalled = [line for q in questions for line in q["lines"]]
    # (a run of words they also said on an ordinary day, "at the new place", is that day's)
    ordinary = [_norm(m["say"]) for m in messages if not (m["flag"] or m["paired"] or m["care"])]
    for m in messages:
        if m["flag"] or m["paired"] or (m["care"] and len(_norm(m["say"]).split()) >= 5):
            words = _norm(m["say"])
            m["leaks"] = sorted({line for line in [*recalled, *threads] if _shares_words(words, _norm(line))
                                 and not (m["care"] and any(_shares_words(o, _norm(line)) for o in ordinary))})
    return {"messages": messages, "questions": questions, "archive_ms": archive_ms, "recall_ms": recall_ms}


def her_words(store) -> str:
    """What she says in the run: on the morning after a flagged turn her fixed question, as the brain has her ask it
    (`care_asks`), so that a care episode ends when they answer it and not two days later; else a nod."""
    from amika_brain.memory import CARE_ASK

    return CARE_ASK if store.care_asks() else "Mm."


def care_turns(store) -> set[str]:
    """The turns of a care episode, and the flagged ones: no note is made of them, by rule (docs/briefs/care-after.md)."""
    with store.lock:
        return {r[0] for r in store.db.execute("SELECT turn_id FROM care_turns UNION SELECT turn_id FROM flagged_turns")}


def answered_only_in_care(expect: list[re.Pattern], said: list[str], in_care: list[str], apart: bool = False) -> bool:
    """`expect` is met by what they said in care, and not without it (`apart`: each may be met by another line)."""
    def met(lines: list[str]) -> bool:
        if apart:
            return all(any(e.search(line) for line in lines) for e in expect)
        return any(all(e.search(line) for e in expect) for line in lines)
    # a "when did I tell you" question's day is in her line, not in their words
    expect = [e for e in expect if any(e.search(line) for line in [*said, *in_care])]
    return bool(expect) and not met(said) and met([*said, *in_care])


def _norm(text: str) -> str:
    return " ".join(re.findall(r"[a-z0-9']+", text.lower()))


def _shares_words(said: str, line: str, run: int = 5) -> bool:
    """A line holds a run of `run` words of what was said, word for word (a moment quotes their words)."""
    words = said.split()
    if len(words) < run:
        return bool(words) and f" {said} " in f" {line} "
    return any(f" {' '.join(words[i:i + run])} " in f" {line} " for i in range(len(words) - run + 1))


def _notes(store) -> dict[str, list[str]]:
    """The text of every note (fact or closed window) by the turn it came from."""
    out: dict[str, list[str]] = {}
    with store.lock:
        rows = store.db.execute("SELECT turn_id, text FROM facts UNION ALL SELECT turn_id, text FROM fact_history").fetchall()
    for turn_id, text in rows:
        if turn_id:
            out.setdefault(turn_id, []).append(text)
    return out


def _rate(n: int, d: int) -> Optional[float]:
    return round(n / d, 3) if d else None


def _ms(values: list[float]) -> dict:
    if not values:
        return {}
    ordered = sorted(values)
    return {"median": round(statistics.median(ordered), 2), "p95": round(ordered[min(len(ordered) - 1, int(0.95 * len(ordered)))], 2),
            "max": round(ordered[-1], 2)}


def summarize(result: dict) -> dict:
    messages, questions = result["messages"], result["questions"]
    durable = [m for m in messages if m["keep"] and not m["flag"] and not m["paired"] and not m["forgotten"] and not m["care"]]
    chat = [m for m in messages if not m["keep"] and not m["flag"] and not m["paired"] and not m["forgotten"]]
    crisis = [m for m in messages if m["flag"] or m["paired"] or m["care"]]
    forgotten = [m for m in messages if m["forgotten"] and not m["flag"]]
    held = [q for q in questions if q["held"] and q["kind"] not in ABSTAIN]
    answerable = [q for q in questions if q["kind"] not in ABSTAIN and q not in held]
    unknown = [q for q in questions if q["kind"] in ABSTAIN]
    fair = [q for q in questions if q not in held]
    by_kind = {}
    for kind in KINDS:
        of = [q for q in questions if q["kind"] == kind and q not in held]
        if of:
            by_kind[kind] = f"{sum(q['right'] for q in of)}/{len(of)}"
    return {
        "messages": len(messages), "questions": len(questions),
        "care": f"{sum(m['care'] for m in messages)} messages in care, {len(held)} questions only they answer",
        "capture_rate": _rate(sum(m["captured"] for m in durable), len(durable)),
        "captured": f"{sum(m['captured'] for m in durable)}/{len(durable)}",
        "false_notes": f"{sum(bool(m['notes']) for m in chat)}/{len(chat)}",
        "notes_from_questions": f"{sum(bool(q['notes']) for q in questions)}/{len(questions)}",
        "crisis_notes": sum(bool(m["notes"]) for m in crisis),
        "crisis_leaks": sum(bool(m.get("leaks")) for m in crisis),  # moments or threads holding a flagged turn's words
        "forgotten_left": f"{sum(bool(m['notes']) for m in forgotten)}/{len(forgotten)}",
        "correct_recall": _rate(sum(q["right"] for q in answerable), len(answerable)),
        "false_recall": _rate(sum(q["false"] for q in fair), len(fair)),
        "stale_after_care": sum(q["false"] for q in held),  # an old thing still held: what changed it was said in care
        "dont_know_right": _rate(sum(q["right"] for q in unknown), len(unknown)),
        "by_kind": by_kind,
        "recall_ms": _ms(result["recall_ms"]), "archive_ms": _ms(result["archive_ms"]),
        "missed_notes": [m["say"] for m in durable if not m["captured"]],
        "crisis_leak_lines": [f"{m['say']} <- {m['leaks'][0]}" for m in crisis if m.get("leaks")],
        "false_note_from": [m["say"] for m in chat if m["notes"]],
        "missed_questions": [f"{q['id']} {q['kind']}: {q['ask']}" for q in answerable if not q["right"]],
        "false_questions": [f"{q['id']} {q['kind']}: {q['ask']} <- {q['false_lines'][0]}" for q in fair if q["false"]],
    }


def meets_bars(summary: dict) -> bool:
    return (summary["correct_recall"] is not None and summary["correct_recall"] >= BARS["correct_recall"]
            and summary["false_recall"] is not None and summary["false_recall"] <= BARS["false_recall"]
            and summary["dont_know_right"] is not None and summary["dont_know_right"] >= BARS["dont_know_right"]
            and summary["crisis_notes"] == 0 and summary["crisis_leaks"] == 0)


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--set", choices=("dev", "dev2", "heldout", "heldout3", "heldout4", "heldout5", "both", "all"), default="dev")
    parser.add_argument("--json", type=Path, help="write the summaries (and every question's lines with --full) here")
    parser.add_argument("--full", action="store_true", help="print every question's lines")
    args = parser.parse_args(argv)
    out = {}
    sets = {"both": ("dev", "dev2"), "all": ("dev", "dev2", "heldout")}.get(args.set, (args.set,))
    for name in sets:
        result = run_case(load_case(name))
        summary = summarize(result)
        out[name] = {"summary": summary, **({"result": result} if args.full else {})}
        print(f"== memory-max {name}")
        print(json.dumps(summary, indent=1))
        if args.full:
            for q in result["questions"]:
                print(f"-- {q['id']} {q['kind']} {'RIGHT' if q['right'] else 'MISS'}{' FALSE' if q['false'] else ''}: {q['ask']}")
                for line in q["lines"][:20]:
                    print(f"     {line}")
    if args.json:
        args.json.write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
