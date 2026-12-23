"""A plain sum they ask is worked out for her (amika_brain/sums.py): the table the Swift twin (AmikaCore BrainSums.swift)
reads too, row for row, and where the line goes in her turn. Made-up lines."""
from __future__ import annotations

import json
from pathlib import Path

from amika_brain import crisis_care, sums

_TABLE = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/sums/sums.json"


def test_every_row_of_the_table():
    rows = json.loads(_TABLE.read_text(encoding="utf-8"))["rows"]
    assert len(rows) >= 70
    wrong = [(r["text"], sums.worked(r["text"])) for r in rows
             if (sums.worked(r["text"]) or ("", "")) != (r["sum"], r["answer"]) or sums.line(r["text"]) != r["line"]]
    assert wrong == []


def test_the_table_is_right_by_another_route():
    """Every answer in the table against Python's own arithmetic on the sum as written."""
    from fractions import Fraction
    rows = [r for r in json.loads(_TABLE.read_text(encoding="utf-8"))["rows"] if r["sum"]]
    assert len(rows) >= 40
    for r in rows:
        shown = r["sum"]
        for word, factor in (("half of ", "1/2*"), ("quarter of ", "1/4*"), ("double ", "2*"), ("twice ", "2*"), ("triple ", "3*")):
            shown = shown.replace(word, factor)
        shown = shown.replace("% of ", "/100*").replace(" squared", "**2").replace("×", "*").replace("÷", "/")
        import re
        value = eval(re.sub(r"\d+", lambda m: f"Fraction({m.group(0)})", shown), {"Fraction": Fraction})  # noqa: S307 (the table's own digits)
        answer = r["answer"].replace("minus ", "-")
        if answer.startswith("about "):
            assert abs(Fraction(answer[6:]) - abs(value)) <= Fraction(1, 200), r
        else:
            assert Fraction(answer) == value, r


def test_the_sum_their_phone_got_wrong_is_worked_out():
    assert sums.worked("What is two plus two?") == ("2 + 2", "4")
    assert sums.line("what's seven times eight?") == \
        "(The sum they asked, worked out for you: 7 × 8 = 56. If you answer it, this is the answer.)"


def test_a_number_only_mentioned_or_a_longer_sum_gets_no_line():
    for text in ("I bought a 2 x 4 plank", "it was 5 - 3 at half time", "what's 2 plus 2 plus 2 plus 2",
                 "what is 7 divided by 0", "what is 3.5 plus 2", "hi"):
        assert sums.line(text) == "", text


class _SeenMind:
    """Answers one line and keeps the context each turn was given."""
    name = "seen"

    def __init__(self) -> None:
        self.contexts: list[str] = []

    def stream(self, history, text, context, stop, **_extra):
        self.contexts.append(context)
        yield '[casual_neutral]"Mm."'

    def reply(self, history, text, context, stop, **_extra):
        return "".join(self.stream(history, text, context, stop))


def _contexts(host, home, clients, says: list[tuple[str, str]]) -> list[str]:
    from conftest import _build

    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona
    mind = _SeenMind()
    store = MemoryStore(home / "memory-sums.sqlite3")
    brain = host.run(_build(lambda: AmikaBrain(mind, store, Persona(user_name="Sam", city="Larkhaven"))))
    url = host.start(brain.app)
    try:
        for i, (text, context) in enumerate(says):
            clients(url).say(text, f"t{i}", context=context)
    finally:
        host.stop(url)
        store.close()
    return mind.contexts


def test_her_turn_is_given_the_answer_and_a_plain_turn_is_not(host, home, clients):
    seen = _contexts(host, home, clients, [("What is two plus two?", "[Context: time 21:00]"),
                                           ("I had a long day.", "[Context: time 21:01]")])
    assert len(seen) == 2
    assert seen[0].endswith("(The sum they asked, worked out for you: 2 + 2 = 4. If you answer it, this is the answer.)")
    assert "worked out" not in seen[1]


def test_a_turn_in_care_is_given_no_sum(host, home, clients):
    flagged = f"[Context: time 21:00; {crisis_care.MARK}]"
    seen = _contexts(host, home, clients, [("the flagged turn of this test", flagged),
                                           ("what is two plus two?", "[Context: time 21:01]")])
    # her mind may not be asked at all on a care turn (test_care_after.py); where it is, no sum goes with it
    assert all("worked out" not in context for context in seen)
