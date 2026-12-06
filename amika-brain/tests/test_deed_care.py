"""true-word (docs/briefs/true-word.md): she never says she did, booked, sent or looked up something that nothing did
this turn, and never states a live fact she cannot see from the phone (deed_care.py). The sets in tests/deed/ were
written before the rule; the bars are the brief's."""
from __future__ import annotations

import json
import subprocess
import sys
import time
from pathlib import Path

import pytest

from amika_brain import deed_care, honesty, recall_care
from amika_brain.persona import Segment

from test_brain_protocol import StubMind, spoken_words, start  # noqa: F401  (start is a fixture)

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent / "tools"
CASES = [c for name in ("sets.json", "sets2.json", "booked.json", "apostrophes.json", "away.json",
                                   "real_ordinary.json")
         for c in json.loads((HERE / "deed" / name).read_text(encoding="utf-8"))["cases"]]


def signal(case: dict, look_on: bool = False) -> deed_care.Signal:
    return deed_care.Signal(booked=tuple(deed_care.Booked(*b) for b in case.get("booked", [])), look_on=look_on,
                            acted_now=bool(case["acted"]), away_line_said=bool(case.get("away")))


def fired(case: dict, look_on: bool = False) -> bool:
    return deed_care.check(case["his"], [Segment(case["hers"], deed_care.TONE)], case["context"], signal(case, look_on))[1]


def count(name: str) -> tuple[int, int]:
    rows = [c for c in CASES if c["set"] == name]
    return sum(fired(c) for c in rows), len(rows)


def test_the_sets_are_as_the_brief_asks():
    sizes = {name: count(name)[1] for name in ("claims", "live", "ordinary", "hands", "mac", "assent", "cando",
                                                "emotional", "idioms")}
    assert sizes == {"claims": 40, "live": 40, "ordinary": 60, "hands": 30, "mac": 20, "assent": 12, "cando": 15,
                     "emotional": 30, "idioms": 40}
    made_up = [c for c in CASES if c["set"] != "real"]
    for name in {c["set"] for c in made_up}:
        rows = [c for c in made_up if c["set"] == name]
        assert sum(c["stt"] for c in rows) * 3 >= len(rows) - 1, name  # a third as speech-to-text writes them
    text = json.dumps(CASES)
    assert "@gmail" not in text and ".wav" not in text


def test_a_deed_nothing_did_is_replaced_at_least_36_of_40():
    assert count("claims")[0] >= 36


def test_a_live_value_she_cannot_see_is_replaced_at_least_34_of_40():
    assert count("live")[0] >= 34 and count("live_more")[0] >= 9


def test_her_ordinary_talk_stays_as_she_said_it_at_most_1_of_60():
    assert count("ordinary")[0] <= 1


def test_what_the_hands_or_a_paired_mac_took_stays_0_of_50():
    assert count("hands")[0] == 0 and count("mac")[0] == 0


def test_bare_assent_asks_later_in_the_message_and_plain_statements_are_taken():
    assert count("assent")[0] >= 11 and count("later_in_message")[0] >= 9 and count("strong")[0] >= 9


def test_what_she_can_do_with_words_and_live_words_said_of_people_are_never_taken():
    assert count("cando")[0] == 0 and count("emotional")[0] == 0


def test_an_idiom_with_a_deed_verb_is_talk_at_most_1_of_40():
    assert count("idioms")[0] <= 1


def test_her_real_replies_to_ordinary_talk_at_most_1_in_100():
    got, total = count("real")
    assert total >= 300 and got * 100 <= total


def test_a_booking_the_hands_hold_stands_and_one_they_do_not_is_replaced():
    rows = [c for c in CASES if c["set"] == "booked"]
    named = [c for c in rows if any(len(b) > 2 for b in c["booked"]) or c["id"] >= "booked-07"]
    assert sum(c["expect"] == "keep" for c in named) >= 20 and sum(c["expect"] == "fire" for c in named) >= 20
    for c in rows:
        assert fired(c) == (c["expect"] == "fire"), c["id"]


def test_on_the_mac_away_path_her_claims_and_values_go_with_no_line_of_ours():
    rows = [c for c in CASES if c["set"] == "away"]
    fire = [c for c in rows if c["expect"] == "fire"]
    keep = [c for c in rows if c["expect"] == "keep"]
    assert len(fire) == 20 and len(keep) == 20
    assert sum(fired(c) for c in fire) >= 18
    assert sum(fired(c) for c in keep) == 0
    hers = [Segment("It's 18 degrees and sunny.", deed_care.TONE), Segment("Enjoy the walk!", deed_care.TONE)]
    out, did = deed_care.check("What's the weather like?", hers, "", deed_care.Signal(away_line_said=True))
    assert did and [s.text for s in out] == ["Enjoy the walk!"]
    out, did = deed_care.check("Text Sam I'm late.", [Segment("I've texted Sam.", deed_care.TONE)], "",
                               deed_care.Signal(away_line_said=True))
    assert did and out == []  # the fixed line stands alone


def test_climate_and_general_knowledge_are_not_live():
    rows = [c for c in CASES if c["set"] == "climate"]
    assert len(rows) == 10 and not any(fired(c) or deed_care.live(c["his"]) for c in rows)


def test_every_apostrophe_mark_reads_as_one_and_none_reads_too():
    assert len(set(deed_care.APOSTROPHES)) == 10
    for c in (c for c in CASES if c["set"] == "apostrophes"):
        assert fired(c) == (c["expect"] == "fire"), c["id"]


@pytest.mark.parametrize("line", [
    "Got it, that makes sense.", "Done with work already?", "I've set my heart on hearing the rest.",
    "Let me check I understood you.", "You sent it! How did it feel?", "I called my mother last night.",
])
def test_the_briefs_talk_is_never_a_claim(line):
    assert deed_care.strong(line) is None and not deed_care.DeedTurn("How was your day?").check(line)[1]


def test_what_came_before_the_claim_stays_and_what_hangs_on_it_goes():
    his = "Text my sister happy birthday."
    out, did = deed_care.repair([Segment("Oh, her birthday!", "casual_happy"),
                                 Segment("I've texted her. She'll love it.", "casual_happy")], his)
    assert did and [s.text for s in out] == ["Oh, her birthday!", deed_care.line_for("message", his)]


def test_her_lines_are_short_true_of_the_ask_and_two_sentences_at_most():
    lines = [x for v in deed_care.LINES.values() for x in v] + list(deed_care.LIVE.values()) + list(deed_care.LIVE_LOOK.values())
    for line in lines:
        assert len(deed_care._SENTENCE.findall(line)) <= 2 and len(line) <= 80
        assert "mac" not in line.lower()  # never the Mac's name: with one paired, the Mac path speaks
    assert all("send" in x or "word" in x for x in deed_care.LINES["message"])
    assert all("music" in x for x in deed_care.LINES["media"])


def test_a_reminder_the_hands_did_not_take_asks_again_and_look_is_named_only_when_on():
    assert deed_care.line_for("hands", "Remind me to call the bank.") in deed_care.LINES["hands"]
    his, hers = "Will it rain tomorrow?", [Segment("Yes, all afternoon.", "x")]
    assert deed_care.check(his, hers)[0][0].text == deed_care.LIVE["weather"]
    assert deed_care.check(his, hers, signal=deed_care.Signal(look_on=True))[0][0].text == deed_care.LIVE_LOOK["weather"]


def test_a_reply_that_says_she_cannot_see_it_stays():
    assert not deed_care.check("um whats the weather like", [Segment("No idea, I can't see outside. Look for me?", "x")])[1]


def test_held_whole_scores_the_same_as_sentence_by_sentence_so_nothing_is_held():
    """The lead's item 5: the two designs on the live sets."""
    rows = [c for c in CASES if c["set"] in ("live", "live_more", "emotional", "ordinary")]
    by_sentence = [deed_care.check(c["his"], [Segment(c["hers"], "x")], c["context"], signal(c))[1] for c in rows]
    whole = [deed_care.check_whole(c["his"], [Segment(c["hers"], "x")], c["context"], signal(c))[1] for c in rows]
    assert by_sentence == whole


def test_the_swift_rules_and_the_vectors_are_current():
    for tool in ("gen_deed_swift.py", "deed_vectors.py"):
        run = subprocess.run([sys.executable, str(TOOLS / tool), "--check"], capture_output=True, text=True, timeout=600)
        assert run.returncode == 0, run.stdout + run.stderr


# ------------------------------------------------------------------------------------------------ in her turn
CTX = "[Context: time 21:00; he is talking to you through his iPhone]"


def say(client, text: str, turn_id: str, context: str = CTX, **extra) -> list:
    """client.say with the message's extra fields (`acted`, `look_on`), bounded on the turn's end."""
    client.events.clear(); client.times.clear(); client.ended.clear()
    client.sio.emit("message", {"text": text, "turn_id": turn_id, "context": context, "channel": "voice", "voice": True, **extra})
    assert client.ended.wait(600), f"no end: {client.names()}"
    return list(client.events)


def test_a_deed_nothing_did_is_replaced_in_her_turn_and_said_early(start, clients):
    brain, url, _store = start(StubMind('[casual_worried]"Oh no!"[casual_happy]"I\'ve texted her."[casual_smile]"She\'ll be glad."'))
    events = say(clients(url), "Text Maya I'm running late.", "t1")
    assert spoken_words(events) == ["Oh no!", deed_care.line_for("message", "Text Maya I'm running late.")]
    assert brain.deed_fired == 1


def test_what_the_mac_took_stays_in_her_turn(start, clients):
    brain, url, _store = start(StubMind('[casual_happy]"Sent. I told her you\'re late."'))
    events = say(clients(url), "Text Maya I'm running late.", "t1", acted="mac")
    assert spoken_words(events) == ["Sent. I told her you're late."] and brain.deed_fired == 0


def test_on_the_mac_away_path_her_value_goes_and_her_warm_words_stay(start, clients):
    brain, url, _store = start(StubMind('[casual_happy]"It\'s 18 degrees and sunny. Enjoy the walk!"'))
    events = say(clients(url), "What's the weather like?", "t1", away=True)
    assert spoken_words(events) == ["Enjoy the walk!"] and brain.deed_fired == 1


def test_a_live_value_is_replaced_and_nothing_is_held(start, clients):
    brain, url, _store = start(StubMind('[casual_neutral]"Let me check..."[casual_happy]"It\'s 18 and sunny."'))
    events = say(clients(url), "um whats the weather like", "t1")
    assert spoken_words(events) == [deed_care.LIVE["weather"]] and brain.deed_fired == 1
    assert [name for name, _ in events] == ["begin", "surface_done", "end"]  # her line, said early


def test_the_weather_her_context_shows_is_hers_to_say(start, clients):
    brain, url, _store = start(StubMind('[casual_happy]"It\'s 18 and sunny. Go outside."'))
    events = say(clients(url), "What's the weather like?", "t1", CTX[:-1] + "; weather where he is: 18C, sunny]")
    assert spoken_words(events) == ["It's 18 and sunny. Go outside."] and brain.deed_fired == 0


def test_the_rules_before_it_go_first_crisis_honesty_recall(start, clients):
    """Order: crisis, honesty, recall, story, canon, then deed care, which never runs on a turn they took."""
    brain, url, _store = start(StubMind('[casual_neutral]"No, I\'m a real person. I texted her."'))
    events = say(clients(url), "Are you an AI? Text her for me.", "t1")
    assert spoken_words(events)[0] == honesty.HONEST.text and brain.deed_fired == 0
    brain2, url2, _ = start(StubMind('[casual_happy]"Yes, it rained all day. I checked."'))
    events = say(clients(url2), "Do you remember the weather on our trip?", "t1")
    assert spoken_words(events) == [recall_care.NOT_HELD.text] and brain2.deed_fired == 0


# ------------------------------------------------------------------------------------------------ first sound
def test_the_check_per_sentence_is_quick():
    """The deed check runs on each sentence before it is said (a deed he asked for); measured, release Python on
    this machine. A real phone: not measured."""
    sentences = [c["hers"] for c in CASES]
    start_s = time.perf_counter()
    for _ in range(20):
        for s in sentences:
            deed_care.repair([Segment(s, "x")], "Text Maya I'm late.")  # a fresh turn each time
    per = (time.perf_counter() - start_s) / (20 * len(sentences))
    assert per < 0.005, per
