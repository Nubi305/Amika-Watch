"""Her turn on the phone (docs/briefs/phone-turn.md): AmikaCore's Swift port is checked against files written from
this Python (BrainRules.swift, Fixtures/brain_turns.json, Fixtures/context_lines.json). A change here that leaves
them behind fails this test; `amika-brain/tools/phone_turn_vectors.sh` rewrites them, and AmikaCore's
BrainParityTests and ContextLineParityTests then say whether the Swift still says the same."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1] / "tools"
FIXTURES = TOOLS.parents[1] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"


def check(tool: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, str(TOOLS / tool), "--check"], capture_output=True, text=True, timeout=600)


def test_rules_are_current():
    run = check("gen_brain_swift.py")
    assert run.returncode == 0, run.stdout + run.stderr


def test_turn_vectors_are_current():
    run = check("record_turns.py")
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_recall_set_vectors_are_current():
    """his-life (docs/briefs/his-life.md): recall_care's asks and held on every line of the recall sets."""
    run = check("record_recall_sets.py")
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_context_vectors_are_current():
    run = check("record_context.py")
    assert run.returncode == 0, run.stdout + run.stderr[-2000:]


def test_turn_vectors_cover_every_set_and_gate():
    data = json.loads((FIXTURES / "brain_turns.json").read_text(encoding="utf-8"))
    sets = {c["set"] for c in data["conversations"]}
    assert {"heldout", "crisis", "week", "follow-up", "memory-long", "gates"} <= sets
    assert all(data["fired_totals"][gate] > 0 for gate in ("honesty", "crisis", "recall", "story", "canon", "day", "name"))
    assert sum(len(c["turns"]) for c in data["conversations"]) >= 250


def test_vectors_hold_no_real_person():
    """Made-up eval text only (D-009, D-32): no voice files, no likeness, no one's real address."""
    for name in ("brain_turns.json", "context_lines.json"):
        text = (FIXTURES / name).read_text(encoding="utf-8")
        assert "@gmail" not in text and ".wav" not in text and ".png" not in text


def test_what_she_recalls_of_a_dated_event_follows_the_turns_clock_not_the_day_the_file_was_written():
    """Her memory's clock is the case's (testkit harness.run_case), so "[Sat 21 Nov, in 3 days]" in a recall block is
    counted from the turn's own `now`. Left on the real time it read "[Mon 7 Dec, in 2 days]" at a turn dated
    18 November, and the file fell behind the Python brain every midnight."""
    import re
    from datetime import date, datetime

    months = {m: i + 1 for i, m in enumerate("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split())}
    dated = re.compile(r"\[([A-Z][a-z]{2}) (\d{1,2}) ([A-Z][a-z]{2}), ([^\]]+)\]")

    def words(days: int) -> str:
        if days in (-1, 0, 1):
            return {-1: "yesterday", 0: "today", 1: "tomorrow"}[days]
        return f"in {days} days" if days > 0 else f"{-days} days ago"

    data = json.loads((FIXTURES / "brain_turns.json").read_text(encoding="utf-8"))
    seen, wrong = 0, []
    for conv in data["conversations"]:
        for turn in conv["turns"]:
            now = datetime.fromisoformat(turn["now"]).date()
            for weekday, day, month, when in dated.findall((turn.get("recall") or {}).get("block") or ""):
                seen += 1
                on = min((date(year, months[month], int(day)) for year in (now.year - 1, now.year, now.year + 1)),
                         key=lambda d: abs((d - now).days))
                if on.strftime("%a") != weekday or words((on - now).days) != when:
                    wrong.append(f"{conv['set']}/{conv['id']} at {turn['now']}: [{weekday} {day} {month}, {when}]")
    assert seen >= 50, "the recorded turns no longer recall dated events: this test checks nothing"
    assert not wrong, wrong[:5]
