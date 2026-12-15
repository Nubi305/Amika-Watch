"""D-470 (MUST): a digit run of any length never traps the number reader, on either side, in any form; a run over 15
digits is not read as a number (the phone's integers have a limit; both ports read the same: the recorded recall sets
carry these rows for Swift). Made-up lines only."""
import pytest

from amika_brain import recall_care as r
from amika_brain.persona import Segment


def runs():
    out = []
    for n in (16, 19, 20, 25, 40):
        d = ("1234567890" * 4)[:n]
        commas = f"{int(d):,}"
        out += [f"it was {d} units", f"the code is {commas}", f"it was {d}.5 units", f"pi is 3.{d}",
                f"{commas}.25 total", f"about {d}k", f"maybe {d} grand", f"{d[:12]}.{d[12:]}k", f"You said {d}, I think."]
    return out


@pytest.mark.parametrize("text", runs())
def test_a_long_run_is_not_read_and_never_traps(text):
    for alone in (False, True):
        found = r._numbers(text, alone=alone)
        assert all(0 <= v < r._TOO_BIG * 1000 + r.DECIMAL for x in found for v in x), (text, found)
        assert all(len(str(v)) <= 18 for x in found for v in x)


def test_the_lead_s_three_inputs():
    assert r._numbers("pi is 3.14159265358979323846", alone=True) == [{3, r.DECIMAL + 3141}]
    assert r._numbers("it was 12345678901234567890.5 units", alone=True) == []
    assert r._numbers("about 12345678901234567890k", alone=True) == []


def test_fifteen_digits_still_read_and_ordinary_decimals_unchanged():
    assert r._numbers("it was 123456789012345 units") == [{123456789012345}]
    assert r._numbers("it cost 64.99", alone=True) == [{r.DECIMAL + 64990, 64}, {99}]
    assert r._numbers("10.5", alone=True) == [{r.DECIMAL + 10500, 10}, {5}]


def test_number_words_stop_at_fifteen_digits():
    assert r._plain(["hundred"] * 8) is None
    assert r._plain(["hundred"] * 7) == 10 ** 14


def test_a_long_run_in_a_row_her_sentence_and_his_line_goes_through_every_check():
    d = "3" * 40
    said = [f"My meter reading is {d}.", "The bill was 58.20."]
    for his in (f"what's my meter reading, {d}?", "what's my meter reading?"):
        g = r.Ground([his, *said], derive=said)
        for reply in (f"It's {d}.", f"It's {d}.5.", f"About {d}k.", "It's 58.20."):
            seg = [Segment(reply, "x")]
            r.trim_held(seg, g)
            r.repair(seg, g, Segment("L", "x"))
            r.cut(seg, g)
