"""A year said in words is read by value wherever it stands (lead's year class, after round 31): with and without
"and", hyphens or none, "two thousand and <n>", "nineteen hundred and <n>", after "in", "back in", "since", at a
sentence end and before a comma; on either side (his words or hers), against the digit form of the same year."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

LINE = Segment("I'd rather not guess. Tell me?", "casual_neutral")
_U = "zero one two three four five six seven eight nine".split()
_T = "ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
_D = dict(zip(range(20, 100, 10), "twenty thirty forty fifty sixty seventy eighty ninety".split()))


def _two(n: int, h: str = "-") -> str:
    if n < 10:
        return _U[n]
    if n < 20:
        return _T[n - 10]
    t, u = divmod(n, 10)
    return _D[t * 10] + (h + _U[u] if u else "")


def year_forms(y: int) -> list[str]:
    hi, lo = divmod(y, 100)
    out = set()
    for h in ("-", " "):
        if y < 2000 or y >= 2010:
            if lo >= 10:
                out.add(f"{_two(hi)} {_two(lo, h)}")
            elif lo:
                out.add(f"{_two(hi)} oh {_U[lo]}")
            if lo:
                out |= {f"{_two(hi)} hundred and {_two(lo, h)}", f"{_two(hi)} hundred {_two(lo, h)}"}
        if y >= 2000:
            th = f"{_U[y // 1000]} thousand"
            out |= {f"{th} and {_two(lo, h)}", f"{th} {_two(lo, h)}"} if lo else {th}
    return sorted(out)


FRAMES = ["{w}.", "In {w}.", "Back in {w}.", "Since {w}.", "In {w}, you said.", "Since {w} — and you loved it."]
YEARS = [1901, 1905, 1950, 1984, 1999, 2000, 2001, 2009, 2010, 2015, 2021, 2029]


def _kept(reply: str, ground: list[str]) -> bool:
    out, _ = recall_care.check([Segment(reply, "x")], recall_care.Ground(ground), LINE)
    return [s.text for s in out] == [reply]


@pytest.mark.parametrize("year", YEARS)
def test_a_year_in_words_is_held_by_its_digits_and_the_other_way(year):
    for w in year_forms(year):
        for frame in FRAMES:
            reply = frame.format(w=w)
            reply = reply[0].upper() + reply[1:]
            assert _kept(reply, ["what year did i move there", f'They said: "I moved there in {year}."']), reply
        assert _kept(f"In {year}.", ["what year did i move there", f"I moved there in {w}"]), w


def test_a_year_ending_one_message_does_not_run_into_the_next():
    ground = ["what year did i move to tarn", "I moved to Tarn in two thousand and nine", "Nine years on, still here"]
    assert 2009 in recall_care.Ground(ground).numbers
    assert _kept("In two thousand and nine.", ground)


def test_a_run_that_is_not_one_number_is_read_as_the_numbers_in_it():
    assert recall_care._numbers("in two thousand and nine and nine months later") == [{2009}, {9}]
    ground = ["what year did i move", "I moved in two thousand and nine and nine months later Ana came"]
    assert {2009, 9} <= recall_care.Ground(ground).numbers
    assert not _kept("Two thousand and nine and three months later.", ["what year did i move", "2009"])
