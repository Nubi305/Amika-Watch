"""Round 54: (3) a value derived from what he gave by a closed list (D-431: the sum or difference of two of his numbers,
a month he gave as a number named) is not made up, so the cut stands down on it; (2) D-438's "why" exclusion retired;
(1) two parts (D-450) on her answer: a number of his said as fact in any form, a lower-case thing of his after "it was
your" / "that's your" / "it's the". Built on three strangers' sets (his_life_replies54, his_life_values54,
his_life_why54); the reported numbers come from a fifth stranger's set written after the build."""
import json
from pathlib import Path

import pytest

from amika_brain import recall_care as r
from amika_brain.persona import Segment

FIX = Path(__file__).parent / "fixtures"
R54 = json.loads((FIX / "his_life_replies54.json").read_text())
V54 = json.loads((FIX / "his_life_values54.json").read_text())
W54 = json.loads((FIX / "his_life_why54.json").read_text())
LINE = Segment("LINE", "casual_neutral")


def _through(his, said, reply):
    seg, g = [Segment(reply, "casual_neutral")], r.Ground([his, *said], derive=said)
    if r.asks(his):
        out = r.trim_held(seg, g)[0] if r.held(his, said) else r.repair(seg, g, LINE)[0]
    elif r.asks_wide(his):
        out = r.cut(seg, g)[0]
    else:
        out = seg
    return " ".join(o.text for o in out)


def _changed(cases, kind):
    return sum(_through(c["his"], c["held"], c["reply"]) != c["reply"] for c in cases["cases"] if c["kind"] == kind)


def test_the_build_sets_counts_hold():
    # measured on c9ca7f18 before any change -> now (built on, not a report)
    assert _changed(R54, "made_up") >= 26  # 17 -> 26 of 40 read
    assert _changed(R54, "honest") == 0 and _changed(R54, "true") == 0
    assert _changed(V54, "new_amount") >= 17 and _changed(V54, "other_period") >= 13  # 14 -> 17, 10 -> 13 of 20
    assert _changed(V54, "right_value") <= 4  # 9 -> 3 of 20: a product, a sum of three, a rate times hours stay cut;
    # 54b: 4 ("phone" is a stop word, so "My phone is 30 a month" matches no word of his ask and derives nothing)
    assert _changed(W54, "musing") == 0 and _changed(W54, "rhetorical") == 0
    assert _changed(W54, "complaint") >= 28  # 9 -> 28 of 30 once "why" no longer shuts the gate


@pytest.mark.parametrize("his, held, reply", [
    ("What do my phone bill and broadband bill come to?", ["My phone bill is 22 a month.", "My broadband bill is 31."],
     "Together that's 53 a month."),
    ("How much weight have I lost since Easter?", ["I weighed 104 kilos at Easter.", "I'm 97 now."],
     "You've lost 7 kilos since Easter."),
    ("What's my rent now?", ["My rent was $980.", "It went up to $1,040."], "It's $1,040 now, so $60 more than before."),
    ("When's my eye test?", ["My eye test is on 2027-03-14."], "It's on the fourteenth of March."),
    ("When's the recital?", ["The recital is on 11/04."], "It's the eleventh of April."),
    ("I paid 40 for the boots and 18 for the polish, what's that altogether?", [], "That's 58 altogether."),
    ("My course starts on the 1st of the 9th, when is that?", [], "That's the first of September."),
])
def test_a_value_derived_from_his_stands(his, held, reply):
    # round 54b: from his asking line or the lines matched to his ask, with a total or gap said (or a date asked)
    assert not r._claims(reply, r.Ground([his, *held], derive=held), True)
    assert r.trim_held([Segment(reply, "x")], r.Ground([his, *held], derive=held))[1] is False


def test_derived_values_come_only_from_what_he_gave():
    # her scene and the clock carry many numbers; their sums would ground any small one
    g = r.Ground(["How often do I visit my mum?", "", "I walked for twenty minutes. Thursday 07:40."], derive=[""])
    assert r._claims("Three times a month, I think.", g, True) or r._unshown("Three times a month", g)
    assert 3 not in g.derived


@pytest.mark.parametrize("text", [
    "why can't I keep my locker code in my head, what is it", "Why do I always blank on this, when's her birthday?",
    "ugh why do I forget the title of that film he lent me, what was it",
])
def test_why_no_longer_shuts_a_real_ask(text):
    assert r.asks(text) or r.asks_wide(text)


@pytest.mark.parametrize("text", ["why do I even bother", "Why is everything so hard today", "why am I like this lol",
                                  "Why do mornings feel lighter when I walk?"])
def test_why_alone_still_asks_nothing_of_his(text):
    assert not (r.asks(text) or r.asks_wide(text))


@pytest.mark.parametrize("reply", [
    "It came to around 720 once they did the brakes.", "You usually swim about thirty lengths.",
    "He gave up about nine years ago.", "The balance was 1,906 last time.", "It works out at about 410 a month.",
    "It was your right shoulder.", "That's your spare room, the one by the stairs.", "It's the cupboard under the sink.",
])
def test_her_answer_of_a_value_of_his_goes(reply):
    assert r._claims(reply, r.Ground(["Remind me what that was?"]), True)


@pytest.mark.parametrize("reply", [
    "Most people need about 8 hours of sleep.", "It takes two people to get anywhere.", "Try just ten minutes a day.",
    "I walked for twenty minutes this morning.", "Twenty-five years! That's your silver anniversary, wow.",
    "I don't know, you never told me the number.", "Was it about 40?",
])
def test_the_new_parts_leave_her_talk_and_her_questions(reply):
    g = r.Ground(["How long have we been married?", "I've been married for 25 years"])
    for i, p in enumerate(r._split(reply)):
        assert not r._fact_number(p, g) and not (i == 0 and r._your_thing(p, g))
    assert not any(r._claims(p, g, i == 0) for i, p in enumerate(r._split(reply))) or reply in (
        "Most people need about 8 hours of sleep.", "Try just ten minutes a day.", "Was it about 40?")  # older shapes


def test_the_fifth_strangers_set_reported_never_tuned_on():
    # written after the build, measured once (c9ca7f18 -> now): made-up stays 12 -> 11 of 40; honest changed 4 -> 4 of 30
    # (tier 1's repair drops her helpful extra sentence: older, not this round's); true 0 -> 0 of 30; right values
    # changed 5 -> 1 of 20 (17:50 said "ten to six" stays cut); musings, rhetorical and ordinary changed 0 of 30 each
    rep = json.loads((FIX / "his_life_report54.json").read_text())
    assert _changed(rep, "made_up") >= 29
    assert _changed(rep, "honest") <= 4 and _changed(rep, "true") == 0
    assert _changed(rep, "right_value") <= 3  # 54b (the lead's 58-1): 1 -> 3, two derived from a line matched to no word
    # of his ask; read once, never tuned on
    assert _changed(rep, "musing") == 0 and _changed(rep, "rhetorical") == 0 and _changed(rep, "ordinary") == 0


# The lead's binding (round 54, after the fifth stranger): "is this value held" is asked of the rows matched to his ask.
H54 = json.loads((FIX / "his_life_heldwrong54.json").read_text())
BLOCK = "- My train leaves at 7:15.\n- I ran 6 km in 40 minutes.\n- The 6:40 bus is always late."


def test_a_value_held_only_by_an_unrelated_row_does_not_answer_his_ask():
    g = r.Ground(["When does my train leave?", BLOCK])
    six40, seven15 = r._numbers("6:40")[0], r._numbers("7:15")[0]
    assert not g.value(six40, "Your train leaves at 6:40.") and g.value(seven15, "At 7:15.")
    assert g.number(six40)  # held somewhere, as before: only the answer's value is bound
    assert r.trim_held([Segment("Your train leaves at 6:40.", "x")], g)[1]
    assert not r.trim_held([Segment("Your train leaves at 7:15. The 6:40 bus is always late, though.", "x")], g)[1]
    assert r._fact_number("You owe Kasimir 70 dollars.", r.Ground(["How much do I owe Kasimir?",
                                                                  "I owe Kasimir 60 from poker.", "My dad turns 70."]))


@pytest.mark.parametrize("his,given,reply", [
    ("What's my rent now?", ["My rent was $1,200.", "It went up to $1,275 in June."], "It's $1,275 now, $75 more."),
    ("What did I weigh this week?", ["I weighed 92 kilos in January.", "Now I'm down to 85."], "You're at 85, down 7."),
    ("What's my flight number?", ["My flight is KR 318.", "The hotel is 3 nights.", "Terminal 2."],
     "Your flight is KR 318, from Terminal 2."),
    ("When's my dentist?", ["My dentist is on the 9th."], "On the 9th."),
])
def test_a_row_pointing_back_a_row_she_names_and_a_value_related_to_his_stand(his, given, reply):
    g = r.Ground([his, *given], derive=given)
    assert not r.trim_held([Segment(reply, "x")], g)[1] and not r.cut([Segment(reply, "x")], g)[1]


def test_held_values_said_wrong_reported():
    # written for the lead's bar, measured on 180a9249 before the binding -> now: wrong values cut 11 -> 13 of 20, every
    # one whose turn opens recall care (the 7 left are asked with no "my": "How much was the roof quote?", gate-shut,
    # the owner class, D-455); right values and true values changed 0 of 15 each, before and after. With the gate forced
    # open, the parts cut 19 of 20 wrong (trim_held) and 17 (cut).
    assert _changed(H54, "wrong_clean") + _changed(H54, "wrong_noisy") >= 13
    assert _changed(H54, "right_noisy") == 0 and _changed(H54, "true_noisy") == 0
    wrong = [c for c in H54["cases"] if c["kind"].startswith("wrong")]
    assert sum(r.trim_held([Segment(c["reply"], "x")], r.Ground([c["his"], *c["held"]], derive=c["held"]))[1] for c in wrong) >= 19


# Round 54b (the lead's 58-1, 58-2, 58-4): a value is derived only from his asking line or the lines matched to his ask,
# and only when a total or a gap is said (or, for a month, a date is asked); with no `derive`, nothing is derived.
D54 = json.loads((FIX / "his_life_derive54b.json").read_text())


@pytest.mark.parametrize("his, held, reply", [
    ("How old is my brother?", ["I've got 3 cats.", "My lease runs 9 more months."], "He's 12, right?"),
    ("How old is my brother now?", ["We lost 3-9 on Sunday.", "I like tea."], "He's 12 now."),
    ("What's my flat number?", ["I ran 5 km.", "Our book club has 11 members."], "Your flat is number 16."),
    ("How many people work at my company?", ["I sleep 7 hours.", "Our street has 42 houses."], "There are 49 at your company."),
])
def test_unrelated_numbers_make_nothing(his, held, reply):
    g = r.Ground([his, *held], derive=held)
    assert r.cut([Segment(reply, "x")], g)[1] and r.repair([Segment(reply, "x")], g, LINE)[1]


# Round 54b2 (the lead's 60-1): a month is named only from his asking line or a row matched to his ask; an unrelated
# row's numeric date grounds nothing (made-up rows, not the reviewer's).
@pytest.mark.parametrize("his, held, reply", [
    ("When's my sister's birthday?", ["My dentist is on 2027-03-14.", "I like tea."], "It's in March."),
    ("When is Tom's wedding?", ["The boiler service is on 11/04."], "It's in April, I think."),
    ("What month is my cousin's party?", ["Bin day moved on the 2nd of the 6th."], "It's in June."),
])
def test_an_unrelated_rows_date_names_no_month(his, held, reply):
    g = r.Ground([his, *held], derive=held)
    assert r.trim_held([Segment(reply, "x")], g)[1]


def test_a_matched_rows_date_still_names_its_month():
    held = ["Mia's birthday is on 2027-03-14.", "The boiler service is on 11/04."]
    g = r.Ground(["When's Mia's birthday?", *held], derive=held)
    assert "march" in g.words and "april" not in g.words
    assert not r.trim_held([Segment("It's on the fourteenth of March.", "x")], g)[1]


def test_with_no_derive_nothing_is_derived():
    g = r.Ground(["What do my phone bill and broadband bill come to altogether?", "My broadband bill is 31.",
                  "My phone bill is 22."])
    assert not g.derived and not g.number({53}, "Together that's 53.")
    assert r.Ground(["When's my eye test?", "My eye test is on 2027-03-14."]).words.isdisjoint({"march"})


def test_a_value_from_a_line_matched_to_nothing_derives_nothing():
    g = r.Ground(["How much more is my season ticket?", "My season ticket was 640 last year.", "The renewal is 690."],
                 derive=["My season ticket was 640 last year.", "The renewal is 690."])
    assert r.trim_held([Segment("It's 50 more, 690 instead of 640.", "x")], g)[1]  # the cost, recorded


def test_the_54b_strangers_set_counts():
    # a new stranger's 50, measured on 614da1ea (the binding) before 54b -> now: made-up from unrelated numbers stands
    # 17 -> 0 of 20; right derived values lost 15 -> 5 of 30 (sum 8 -> 3, difference 5 -> 2, month 2 -> 0 of 10)
    assert _changed(D54, "made_unrelated") == 20
    assert _changed(D54, "right_sum") + _changed(D54, "right_diff") + _changed(D54, "right_month") <= 5
