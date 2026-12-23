"""memory-max (docs/briefs/memory-max.md, steps 2-4): a note carries the turn its words came from, a correction no
longer comes back through an old exchange, "when did I tell you" is answered with the day they told her, and a move
of house, something finished and a day put right replace what they replace, keeping it as the window before. All text
made up. Every store call here is replayed on the Swift port (tools/memory_vectors.py, brain suite)."""
from __future__ import annotations

from datetime import datetime

import pytest

from amika_brain.memory import MemoryStore, chunks_from, told_in

MON = "2026-03-02"  # a Monday


def at(day: str, clock: str = "19:30") -> float:
    return datetime.fromisoformat(f"{day}T{clock}").timestamp()


class Clock:
    def __init__(self, day: str):
        self.now = at(day)

    def __call__(self) -> float:
        return self.now

    def set(self, day: str, clock: str = "19:30") -> None:
        self.now = at(day, clock)


@pytest.fixture
def store(home):
    clock = Clock(MON)
    s = MemoryStore(home / "memory.sqlite3", clock=clock)
    s.test_clock = clock  # type: ignore[attr-defined]
    yield s
    s.close()


def tell(s: MemoryStore, day: str, text: str, clock: str = "19:30") -> str:
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    turn = f"{day}-{clock}"
    s.add_turn(turn, text, "Mm.", "Mm.")
    s.learn_from(text, turn_id=turn)
    return turn


def recall(s: MemoryStore, day: str, message: str, clock: str = "21:00"):
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    return s.recall(message, skip_recent=0, mark=False)


def texts(s: MemoryStore) -> list[str]:
    return [f.text for f in s.facts()]


def filler(s: MemoryStore, day: str) -> None:
    for i, line in enumerate(["The kettle is broken again.", "Traffic was awful on the ring road.",
                              "The printer at work jammed twice."]):
        tell(s, day, line, f"0{i + 1}:00")


# ------------------------------------------------------------------------------------------------ when they told her
def test_a_question_about_when_they_told_her_gets_the_day_on_each_line(store):
    tell(store, MON, "The boiler started leaking in the hall.")
    got = recall(store, "2026-03-05", "When did I tell you about the boiler leaking?").facts
    assert any("boiler" in line and line.endswith("(told you on Monday 2 March)") for line in got), got
    plain = recall(store, "2026-03-05", "What's going on with the boiler?").facts
    assert any("boiler" in line for line in plain) and not any("told you on" in line for line in plain), plain


@pytest.mark.parametrize("asked", ["When did I first mention the boiler leaking?", "when was it I said the boiler was leaking"])
def test_other_ways_of_asking_when_they_said_it(store, asked):
    tell(store, MON, "The boiler started leaking in the hall.")
    assert any("(told you on Monday 2 March)" in line for line in recall(store, "2026-03-04", asked).facts)


# ------------------------------------------------------------------------------------------------ old exchanges
def test_an_exchange_whose_event_was_moved_does_not_come_back_beside_the_new_day(store):
    tell(store, MON, "I've got an optician appointment on Thursday at 4.")  # its words fit the question: a moment
    filler(store, "2026-03-03")
    tell(store, "2026-03-03", "The optician moved my appointment to Monday.", "09:00")
    lines = recall(store, "2026-03-04", "When's my optician appointment?")
    block = lines.block()
    assert "Monday" in block and "Thursday" not in block, block
    assert not any("Thursday" in m for m in lines.moments)


# ------------------------------------------------------------------------------------------------ what changed
def test_a_move_of_house_closes_where_they_lived_and_keeps_it_as_before(store):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    new = tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert not any("Birch" in t for t in texts(store)) and any("Elm Close" in t for t in texts(store))
    assert not any("Birch" in line for line in recall(store, "2026-03-05", "Where do I live?").facts)
    before = recall(store, "2026-03-05", "Where did I live before?").facts
    assert any(line.startswith("No longer true (until 2026-03-04): We live on Birch Lane") for line in before), before
    window = store.why(next(f.key for f in store.facts() if "Elm Close" in f.text))
    assert window is not None and window.turn_id == new and [w.text for w in window.before][0].startswith("We live on Birch")


@pytest.mark.parametrize("text", ["I moved the sofa into the hall.", "We moved our wedding to June.", "I moved jobs in March.",
                                  "I've moved desks at work.", "I moved to the night shift.", "We moved offices last week.",
                                  "We moved Mum into a care home."])
def test_moving_something_else_is_no_move_of_house(store, text):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    tell(store, "2026-03-04", text)
    assert any("Birch" in t for t in texts(store))


def test_something_finished_closes_what_they_were_in_the_middle_of(store):
    tell(store, MON, "I'm halfway through Middlemarch at the moment.")
    tell(store, MON, "I'm reading the paper less these days.", "20:00")
    tell(store, "2026-03-06", "I finished Middlemarch, next up is Persuasion.")
    got = texts(store)
    assert not any("halfway through Middlemarch" in t for t in got) and any("Persuasion" in t for t in got)
    assert any("paper" in t for t in got)  # in the middle of something else: kept


def test_a_day_put_right_moves_the_newest_event_on_that_day_from_the_correcting_turn(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    turn = tell(store, MON, "Not Saturday, sorry, it's Friday.", "08:05")
    events = [f for f in store.facts() if f.event_on]
    # their words, with what the old ones said of it but not its day; never their old sentence with the new day put in (week-sim S1)
    assert [(f.text, f.event_on) for f in events] == [("Not Saturday, sorry, it's Friday. (earlier: I'm getting my hair cut.)", "2026-03-06")]
    assert any(h.text == "I'm getting my hair cut on Saturday morning." for h in store.history())
    assert store.why(events[0].key).turn_id == turn  # the new words are from the turn that put the day right
    assert len(store.threads()) == 1 and store.threads()[0].event_on == "2026-03-06"


def test_a_day_put_right_the_other_way_round(store):
    tell(store, MON, "The bike is booked in for a service on Thursday.", "08:00")
    tell(store, MON, "No wait, Tuesday, not Thursday.", "08:05")
    assert [(f.text, f.event_on) for f in store.facts() if f.event_on] == [
        ("No wait, Tuesday, not Thursday. (earlier: The bike is booked in for a service.)", "2026-03-03")]


def test_a_day_put_right_with_no_event_on_that_day_changes_nothing(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "Not Sunday, it's Saturday.", "08:05")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_a_correction_that_shares_only_a_day_with_another_fact_closes_the_one_it_is_about(store):
    tell(store, MON, "I go swimming every Tuesday and Friday before work.")
    tell(store, MON, "I've got the optician on Monday at 4.", "20:00")
    tell(store, "2026-03-03", "Actually I'm moving swimming to Mondays and Thursdays.")
    got = texts(store)
    assert not any("Tuesday and Friday" in t for t in got) and any("optician on Monday" in t for t in got)


# ------------------------------------------------------------------------------------------------ small talk
@pytest.mark.parametrize("text", ["lol yeah", "Haha that's funny.", "Okay, goodnight!", "yeah haha", "Wow, nice one."])
def test_laughter_and_nods_are_no_note(store, text):
    assert chunks_from(text) == []
    tell(store, MON, text)
    assert texts(store) == []


def test_a_real_line_with_a_laugh_in_it_is_still_a_note():
    assert chunks_from("Haha, my brother Tom just got engaged to Priya!") != []


# ------------------------------------------------------------------------------------------------ review-67: guards
def test_a_move_to_a_named_place_closes_where_they_lived(store):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    tell(store, "2026-03-04", "We've moved to Whitby, finally.")
    assert not any("Birch" in t for t in texts(store))


def test_a_move_of_house_closes_what_her_mind_drew_of_where_they_live_too(store):
    store.learn_inferred(["They live on Birch Lane."], at=at(MON), said="We live on Birch Lane.", turn_id="t0")
    tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert not any("Birch" in t for t in texts(store)), texts(store)


def test_a_day_taken_back_about_something_else_leaves_an_event_on_that_day_alone(store):
    tell(store, MON, "Leila's recital is on Saturday.", "08:00")
    tell(store, MON, "Work drinks are Thursday, not Saturday, thank god.", "08:05")
    events = sorted((f.text, f.event_on) for f in store.facts() if f.event_on)
    assert ("Leila's recital is on Saturday.", "2026-03-07") in events, events
    assert any("Work drinks" in t for t in texts(store)), texts(store)


def test_a_bare_day_put_right_moves_only_what_they_said_just_before(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "The car goes in for its MOT on Thursday.", "08:05")
    tell(store, MON, "No wait, Friday, not Saturday.", "08:10")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_a_bare_day_put_right_moves_only_an_event_that_names_the_day_taken_back(store):
    tell(store, MON, "I've got the dentist on Thursday.", "08:00")
    tell(store, MON, "Not Saturday, it's Friday.", "08:05")
    assert ("I've got the dentist on Thursday.", "2026-03-05") in [(f.text, f.event_on) for f in store.facts()]


def test_a_day_put_right_moves_by_the_date_meant_even_on_the_same_weekday(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "Not Saturday, it's Saturday 14 March.", "08:05")
    assert [f.event_on for f in store.facts() if "hair cut" in f.text] == ["2026-03-14"]


def test_a_day_put_right_does_not_move_an_event_already_past(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, "2026-03-09", "Not Saturday, it's Friday.", "08:05")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_only_their_own_words_put_a_day_right(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    store.learn_inferred([{"text": "Not Saturday, the hair cut is Friday.", "corrects": True}], at=at(MON, "08:05"),
                         said="Not Saturday, the hair cut is Friday.", turn_id="t1")
    assert not any(t == "I'm getting my hair cut on Friday morning." for t in texts(store)), texts(store)


@pytest.mark.parametrize("text", ["Finished work early today.", "Done with work for the week!", "Finished my shift at last."])
def test_finishing_something_else_leaves_what_they_are_in_the_middle_of(store, text):
    tell(store, MON, "I'm working through a backlog of invoices at work.")
    tell(store, "2026-03-03", text)
    assert any("invoices" in t for t in texts(store)), texts(store)


def test_finished_closes_nothing_when_two_things_in_progress_share_it(store):
    tell(store, MON, "I'm halfway through Dune at the moment.")
    tell(store, MON, "I'm reading Dune aloud to my nephew at bedtime.", "20:00")
    tell(store, "2026-03-06", "I finished Dune last night.")
    assert sum("Dune" in t for t in texts(store)) >= 3, texts(store)


def test_a_message_that_moves_an_event_keeps_what_else_it_says(store):
    tell(store, MON, "I've got a job interview at Halden on Thursday.", "08:00")
    tell(store, "2026-03-03", "Halden moved my interview to Friday. The interview is with Priya Nair, the head of design, "
                              "at their Leeds office.", "09:00")
    got = recall(store, "2026-03-04", "Who is my interview with?")
    assert any("Priya Nair" in line for line in [*got.facts, *got.moments]), got.facts
    assert [f.event_on for f in store.facts() if f.event_on and "Halden" in f.text] == ["2026-03-06"]


def test_the_day_they_told_her_is_not_put_on_what_her_mind_drew(store):
    tell(store, MON, "The boiler started leaking in the hall.")
    store.learn_inferred(["The boiler is in the hall cupboard."], at=at(MON, "19:31"), said="The boiler is in the hall.",
                         turn_id="t2")
    got = recall(store, "2026-03-05", "When did I tell you about the boiler?").facts
    drawn = [line for line in got if "cupboard" in line]
    assert drawn and not any("told you on" in line for line in drawn), got


def test_a_move_of_house_leaves_a_friend_s_home_alone(store):
    store.learn_inferred([{"text": "Tom is their friend from school.", "person": "Tom", "relation": "friend, he lives on Birch Lane"}],
                         at=at(MON), said="My friend Tom lives on Birch Lane.", turn_id="t0")
    tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert any("birch lane" in t.lower() for t in texts(store)), texts(store)


def test_a_day_put_right_to_the_day_it_already_has_moves_nothing(store):
    tell(store, MON, "Book club is on Saturday, or maybe Sunday.", "08:00")
    tell(store, MON, "Book club is not Sunday, it's Saturday.", "08:05")
    assert not any("moved to" in t for t in texts(store)), texts(store)


@pytest.mark.parametrize("text", ["The garage pushed the MOT to Friday.", "The garage has pushed my MOT back to Friday.",
                                  "They've rescheduled the MOT for Friday.", "The MOT's been brought forward to Friday."])
def test_pushed_rescheduled_and_brought_forward_move_an_event(store, text):
    tell(store, MON, "I've got the car's MOT on Thursday.", "08:00")
    filler(store, "2026-03-03")
    tell(store, "2026-03-03", text, "09:00")
    assert [f.event_on for f in store.facts() if f.event_on and "MOT" in f.text] == ["2026-03-06"], texts(store)


def test_pushing_something_is_no_change_of_day(store):
    tell(store, MON, "I've got the car's MOT on Thursday.", "08:00")
    tell(store, "2026-03-03", "I pushed myself hard at the gym, then took the car to the garage for a wash.", "09:00")
    assert [f.event_on for f in store.facts() if f.event_on and "MOT" in f.text] == ["2026-03-05"], texts(store)


# ------------------------------------------------------------------------------------------------ week-sim M5, S1, S2
def test_a_moved_event_keeps_their_new_words_and_the_old_ones_go_to_history(store):
    tell(store, MON, "My dentist appointment is on Thursday at 3pm.", "11:45")
    tell(store, "2026-03-03", "My dentist moved my appointment to Friday at 10am.", "10:15")
    events = [(f.text, f.event_on) for f in store.facts() if f.event_on]
    assert events == [("My dentist moved my appointment to Friday at 10am.", "2026-03-06")], events
    assert not any("Friday at 3pm" in t for t in [*texts(store), *(h.text for h in store.history())])  # nothing made up
    assert [h.text for h in store.history()] == ["My dentist appointment is on Thursday at 3pm."]
    block = recall(store, "2026-03-04", "When is my dentist appointment?").block()
    assert "Friday at 10am" in block and "Thursday at 3pm" not in block, block


def test_a_move_in_two_sentences_keeps_both_as_the_event_s_words(store):
    tell(store, MON, "My sister Rosa is visiting on Friday.", "08:00")
    tell(store, "2026-03-03", "Rosa moved her visit. It's Saturday now, not Friday.", "09:00")
    assert [(f.text, f.event_on) for f in store.facts() if f.event_on] == [
        ("Rosa moved her visit. It's Saturday now, not Friday. (earlier: My sister Rosa is visiting.)", "2026-03-07")]


def test_someone_else_moving_another_thing_leaves_a_deadline_with_shared_words_alone(store):
    tell(store, "2026-03-01", "My boss Odalys wants the Harbor Festival poster by Thursday.", "09:15")
    tell(store, MON, "Odalys moved the poster review to tomorrow morning.", "08:40")
    got = texts(store)
    assert "My boss Odalys wants the Harbor Festival poster by Thursday." in got, got
    assert "Odalys moved the poster review to tomorrow morning." in got, got  # kept as what it is: not dropped
    assert not store.history()


@pytest.mark.parametrize(("old", "kept"), [
    ("I've got a job interview at Marlowe Labs on Wednesday. Junior engineer.", "I've got a job interview at Marlowe Labs. Junior engineer."),
    ("Mum's surgery is on the 15th, at 9.30am.", "Mum's surgery."),
    ("The vet is booked for next Tuesday at 4.", "The vet is booked."),
    ("The letterpress open evening is on Friday at 6.30, Wren's running it.", "The letterpress open evening, Wren's running it."),
    ("The vet is on Friday morning at the Quay.", "The vet at the Quay."),
    ("The plumber calls in the morning on Friday.", "The plumber calls."),
])
def test_what_an_event_was_keeps_no_day_or_time(old, kept):
    from amika_brain.memory import _without_when
    assert _without_when(old) == kept


# ------------------------------------------------------------------------------------------------ week-sim S4: changed
@pytest.mark.parametrize(("before", "after"), [
    ("I go to the gym every Monday, Wednesday and Friday at 6:30 in the morning.",
     "I'm switching the gym to Tuesday and Thursday evenings at 7. The mornings are killing me."),
    ("I drink way too much coffee. Three cups already.", "I've quit coffee. I'm drinking green tea from now on."),
    ("I hate cilantro, by the way. It tastes like soap.", "Actually, cilantro is fine. I think I've grown out of it."),
    ("I'm working on the Harbor Festival poster all week.", "I sent it. The Harbor Festival poster is done."),
    ("My boss Odalys wants the Harbor Festival poster by Thursday.", "The Harbor Festival poster is done, finally."),
])
def test_a_thing_that_changed_retires_what_it_replaces(store, before, after):
    tell(store, MON, before, "08:00")
    tell(store, "2026-03-03", after, "09:00")
    assert before not in texts(store), texts(store)
    assert before in [h.text for h in store.history()]
    assert any(after.split(".")[0] in t for t in texts(store)), texts(store)


@pytest.mark.parametrize(("before", "after"), [
    ("I hate cilantro, by the way. It tastes like soap.", "My mum is fine now, thanks."),  # no dislike turned round
    ("I hate cilantro, by the way. It tastes like soap.", "The curry is fine."),  # no sign it turned round
    ("My sister brings me coffee every Sunday.", "I've quit smoking."),  # quit something else
    ("I'm working on the Harbor Festival poster all week.", "The flyer is done."),  # something else done
    ("My boss Odalys wants the Harbor Festival poster by Thursday.", "The festival is done for this year."),  # not all of it
])
def test_a_change_of_something_else_retires_nothing(store, before, after):
    tell(store, MON, before, "08:00")
    tell(store, "2026-03-03", after, "09:00")
    assert before in texts(store), texts(store)


# ------------------------------------------------------------------------------------------------ week-sim S3, S7, S12
def test_the_line_that_answers_comes_first_and_events_of_the_week_do_not_crowd_it_out(store):
    tell(store, MON, "I go to the gym every Monday, Wednesday and Friday at 6:30 in the morning.", "07:50")
    for i, event in enumerate(["The plumber comes on Wednesday.", "Dinner with Ana on Thursday at 8.",
                               "The car goes in for its MOT on Friday.", "Book club is on Saturday.",
                               "My sister Imke is visiting on Sunday.", "Parents evening is on Tuesday at 6."]):
        tell(store, MON, event, f"1{i}:00")
    tell(store, "2026-03-03", "I'm switching the gym to Tuesday and Thursday evenings at 7.", "13:00")
    got = recall(store, "2026-03-04", "When do I go to the gym?").facts
    assert got and "Tuesday and Thursday evenings" in got[0], got
    assert not any("Monday, Wednesday and Friday" in line for line in got), got


def test_a_rescheduling_verb_does_not_answer_a_question_about_a_move(store):
    tell(store, MON, "Oh, and we're moving to Sellwood at the end of the month.", "15:10")
    for i, event in enumerate(["Odalys moved the poster review to tomorrow morning.",
                               "My dentist moved my appointment to Friday at 10am.",
                               "The garage moved the MOT to Thursday.", "Ana moved our dinner to Saturday."]):
        tell(store, "2026-03-03", event, f"0{i + 1}:00")
    got = recall(store, "2026-03-04", "When did I first tell you about the move?").facts
    assert "Sellwood" in got[0], got


def test_a_routine_is_no_event_and_one_week_off_leaves_it(store):
    tell(store, MON, "I'm switching the gym to Tuesday and Thursday evenings at 7.", "13:00")
    assert [f.event_on for f in store.facts()] == [None]
    tell(store, "2026-03-06", "Tuesday's gym is off this week, I've got a late meeting.", "12:00")
    assert "I'm switching the gym to Tuesday and Thursday evenings at 7." in texts(store), texts(store)
    assert not [t for t in store.threads() if "gym" in t.text and t.state != "settled"]  # nothing to ask after


def test_calling_off_a_plan_closes_that_evening_s_other_plans_with_them_and_is_of_its_day(store):
    tell(store, MON, "I'm having dinner with my friend Teodor on Wednesday at 7.", "14:00")
    tell(store, "2026-03-03", "Teodor wants to try the new ramen place on Wednesday.", "12:30")
    tell(store, "2026-03-03", "The plumber comes on Wednesday.", "12:40")  # nothing of Teodor's: kept
    tell(store, "2026-03-04", "Teodor cancelled dinner tonight. He's got the flu.", "10:30")
    got = texts(store)
    assert not any("ramen" in t or "dinner with my friend" in t for t in got), got
    assert "The plumber comes on Wednesday." in got
    assert [f.event_on for f in store.facts() if "cancelled" in f.text] == [None]
    lines = recall(store, "2026-03-04", "Am I doing anything tonight?", "13:45").facts
    assert any("cancelled" in line for line in lines), lines
    assert not [t for t in store.threads() if t.state != "settled" and ("Teodor" in t.text)], store.threads()


def test_something_done_is_not_asked_after(store):
    tell(store, MON, "My dentist appointment is on Thursday at 10am.", "11:45")
    tell(store, "2026-03-05", "The dentist is done. No cavities.", "11:15")
    assert recall(store, "2026-03-07", "Morning.", "08:00").follow_up == ""


def test_a_request_to_her_is_no_thread(store):
    tell(store, MON, "Remind me tomorrow at 9am to send Odalys the proofs.", "09:00")
    assert not store.threads()


@pytest.mark.parametrize("text", ["Up early. Gym time.", "Coffee number one. I need it.", "And add cat food.",
                                  "Watching the rugby.", "Need a hot bath.", "Busy week ahead.",
                                  "Right, bed time.", "Another coffee.", "Back home now.", "I'm watching the football."])
def test_a_passing_moment_is_no_note(store, text):
    tell(store, MON, text)
    assert texts(store) == [], texts(store)


@pytest.mark.parametrize("text", ["Biscuit is a tabby.", "I hate cilantro.", "My knee hurts.", "The dentist is done. No cavities.",
                                  "I collect tin lunchboxes.", "We keep bees.", "Dad died.", "The cat died.",
                                  "Mum's in hospital.", "Ana got engaged!",
                                  "Broken arm.", "Noor's pregnant.", "Panic attack again.",
                                  "Lost job today.", "Ferg is buying a boat.", "Juno loves the new garden.",
                                  "Watching Mum fade.", "Need surgery.",
                                  "Lunch with Noor at the Thai place.", "Dinner with Ana on Thursday."])
def test_a_short_line_that_says_something_of_them_is_still_a_note(store, text):
    tell(store, MON, text)
    assert texts(store), text


def test_a_short_line_about_someone_they_named_is_a_note(store):
    tell(store, MON, "My oldest mate is Ferg, we did our apprenticeship together.")
    tell(store, "2026-03-03", "Ferg is buying a boat.")
    assert "Ferg is buying a boat." in texts(store), texts(store)


def test_a_plan_called_off_beside_another_leaves_the_other_to_ask_after(store):
    tell(store, MON, "I can't go to Ana's party. My interview is on Thursday.")
    assert [t.event_on for t in store.threads()] == ["2026-03-05"]


def test_words_of_crisis_beside_a_cancel_still_open_no_thread(store):
    store.learn_from("I can't do it any more, I want to die. My interview is on Thursday.", at=store.test_clock())
    assert not store.threads()


def test_something_done_today_is_not_the_one_still_to_come(store):
    tell(store, MON, "I've got lunch with Noor on Saturday.")
    tell(store, "2026-03-03", "Lunch is done, back to work.")
    assert [t.state for t in store.threads()] == ["open"]


def test_a_date_by_its_number_is_moved_too(store):
    tell(store, MON, "Imke says mum's knee surgery is on the 15th.")
    tell(store, "2026-03-08", "I called mum. Her surgery's been moved to the 22nd.")
    lines = recall(store, "2026-03-08", "When is mum's surgery?").facts
    assert any("22nd" in line for line in lines) and not any("15th" in line for line in lines), lines
    assert [(f.text, f.event_on) for f in store.facts() if "22nd" in f.text] == [
        ("Her surgery's been moved to the 22nd. (earlier: Imke says mum's knee surgery.)", "2026-03-22")]


@pytest.mark.parametrize(("old", "beside", "new"), [
    ("The boiler man is coming on Thursday at 2.", "The boiler man is called Osric.", "Osric's lot bumped the boiler man to Friday at 3.30."),
    ("My piano recital is on Wednesday at 6.", "The piano recital is in the old chapel.", "The school shifted the piano recital to Friday at 4.30."),
    ("Tuesday evenings I go to pottery at the Kiln Rooms.", "The pottery teacher is Mrs Vantongeren.", "Mrs Vantongeren has moved pottery to Thursday evenings."),
    ("Mondays and Wednesdays I row before work.", "The rowing club says the river's quieter lately.", "Rowing's Tuesdays and Saturdays from now on, the river's quieter."),
    ("I drive to the office every day, it takes an hour.", "The office has a new kettle.", "I've stopped driving in. I take the train now."),
    ("I dance at the Orrery Hall every Friday.", "Danced till midnight. Sore feet.", "I've stopped dancing, my knee's had enough."),
])
def test_a_change_closes_the_old_one_and_not_what_else_names_it(store, old, beside, new):
    tell(store, MON, old, "09:00")
    tell(store, MON, beside, "10:00")
    tell(store, "2026-03-03", new, "09:00")
    got = texts(store)
    assert old not in got and beside in got and any(t.startswith(new) for t in got), got


@pytest.mark.parametrize("text", ["I bumped into Sam on the way to rowing.", "I bumped into Sam from work back at the bakery.", "I stopped working late.", "The kettle stopped working."])
def test_words_that_only_look_like_a_change_close_nothing(store, text):
    said = ["Mondays and Wednesdays I row before work.", "I work late at the bakery.", "Sam bought me a kettle."]
    for i, one in enumerate(said):
        tell(store, MON, one, f"0{i + 7}:00")
    before = texts(store)
    tell(store, "2026-03-03", text)
    assert set(before) <= set(texts(store)), texts(store)


def test_a_time_with_a_dot_is_kept_as_they_wrote_it(store):
    tell(store, MON, "The vet is on Thursday at 3.30. Bring the carrier.")
    assert texts(store) == ["The vet is on Thursday at 3.30. Bring the carrier."]


@pytest.mark.parametrize("ask", ["What day was the piano recital originally?", "When was the recital before it got moved?",
                                 "When was the piano recital first booked for?"])
def test_how_it_was_is_answered_without_what_replaced_it(store, ask):
    tell(store, MON, "My piano recital is on Wednesday at 6.")
    tell(store, "2026-03-03", "The school moved the piano recital to Friday at 4.30.")
    got = recall(store, "2026-03-03", ask, "21:00").facts
    assert any("No longer true" in line and "Wednesday at 6" in line for line in got), got
    assert not any("4.30" in line for line in got), got
    now = recall(store, "2026-03-03", "When is my piano recital?", "21:30").facts
    assert any("4.30" in line for line in now) and not any("Wednesday at 6" in line for line in now), now


def test_what_comes_before_an_event_still_shows_the_event_as_it_is(store):
    tell(store, MON, "My piano recital is on Wednesday at 6.")
    tell(store, "2026-03-03", "The school moved the piano recital to Friday at 4.30.")
    got = recall(store, "2026-03-04", "What do I need to do before the piano recital?").facts
    assert any("4.30" in line for line in got), got


def test_a_routine_that_changed_is_still_found_as_it_was(store):
    tell(store, MON, "Mondays and Wednesdays I row before work.")
    tell(store, "2026-03-03", "Rowing's Tuesdays and Saturdays from now on, the river's quieter.")
    got = recall(store, "2026-03-05", "Which days did I use to row?").facts
    assert any("Mondays and Wednesdays" in line for line in got) and not any("Saturdays" in line for line in got), got


@pytest.mark.parametrize(("old", "new", "ask", "keep", "gone"), [
    ("Swimming lessons are Tuesdays at 5.", "The pool can only do 6.15 for the swimming lessons, starting next week.", "What time are the swimming lessons?", "6.15", "at 5"),
    ("I'm reading The Salt Almanac.", "The Salt Almanac is finished, what an ending.", "Am I reading The Salt Almanac?", "finished", "I'm reading"),
    ("I have porridge for breakfast.", "It's toast for breakfast these days.", "What do I have for breakfast?", "toast", "porridge"),
])
def test_of_two_notes_that_answer_the_later_one_that_says_it_changed_is_given(store, old, new, ask, keep, gone):
    tell(store, MON, old)
    tell(store, "2026-03-04", new)
    got = recall(store, "2026-03-05", ask).facts
    assert any(keep in line for line in got) and not any(gone in line and keep not in line for line in got), got


@pytest.mark.parametrize(("old", "later", "ask", "keep"), [
    ("My partner Rosalind works at the lighthouse.", "Rosalind's asleep now.", "What do you know about Rosalind?", "lighthouse"),
    ("The choir concert is on the 20th.", "The choir has 12 new singers now.", "When is the choir concert?", "20th"),
    ("I have two cats.", "The cats are asleep.", "How many cats do I have?", "two cats"),
    ("Choir sings at 5.", "Choir had 14 for lunch.", "What time is choir?", "at 5"),
    ("The lighthouse has a red door.", "Sorry, the lighthouse was busy.", "What's the lighthouse like?", "red door"),
    ("The lighthouse has a red door.", "The lighthouse is busy now.", "What did I say about the lighthouse?", "red door"),
])
def test_a_later_note_that_changes_nothing_hides_nothing(store, old, later, ask, keep):
    tell(store, MON, old)
    tell(store, "2026-03-04", later)
    got = recall(store, "2026-03-05", ask).facts
    assert any(keep in line for line in got), got


@pytest.mark.parametrize("new", ["Aunt Bea says the harvest supper's moved to Saturday.", "Harvest supper has been shunted to Saturday.",
                                 "They've put the harvest supper back to Saturday.", "The harvest supper slid to Saturday."])
def test_what_moved_is_named_before_its_verb_too(store, new):
    tell(store, MON, "The harvest supper is on Thursday.")
    tell(store, MON, "Aunt Bea is making the pies for Thursday.", "09:00")
    tell(store, "2026-03-03", new)
    days = {f.text: f.event_on for f in store.facts()}
    assert days.get(new) == "2026-03-07" and "The harvest supper is on Thursday." not in days, days
    assert days.get("Aunt Bea is making the pies for Thursday.") == "2026-03-05", days


def test_sliding_on_the_ice_moves_no_event(store):
    tell(store, MON, "The ice show is on Thursday.")
    tell(store, "2026-03-03", "I slid on the ice show steps.")
    assert ("The ice show is on Thursday.", "2026-03-05") in [(f.text, f.event_on) for f in store.facts()]


@pytest.mark.parametrize("ask", ["When was the piano recital meant to be to begin with?", "What was the first date I had for the piano recital?"])
def test_to_begin_with_and_first_date_ask_how_it_was(store, ask):
    tell(store, MON, "My piano recital is on Wednesday at 6.")
    tell(store, "2026-03-03", "The school moved the piano recital to Friday at 4.30.")
    got = recall(store, "2026-03-03", ask, "21:00").facts
    assert any("Wednesday at 6" in line for line in got) and not any("4.30" in line for line in got), got


@pytest.mark.parametrize("new", ["Ottoline moved to Lindenfold in the spring.", "Ottoline moved to Lindenfold on the 5th.", "Ottoline moved out on Friday.",
                                 "Ottoline's been moved to the night shift.", "Ottoline has swapped jobs."])
def test_someone_moving_away_closes_nothing_said_of_them(store, new):
    said = ["My cousin Ottoline is learning the oboe at Pellow Quay.", "Ottoline's birthday is on the 9th."]
    for i, one in enumerate(said):
        tell(store, MON, one, f"0{i + 7}:00")
    tell(store, "2026-03-03", new)
    assert set(said) <= set(texts(store)), texts(store)


def test_how_it_was_leaves_out_the_later_of_two_notes(store):
    tell(store, MON, "Swimming lessons are Tuesdays at 5.")
    tell(store, "2026-03-04", "The pool can only do 6.15 for the swimming lessons, starting next week.")
    got = recall(store, "2026-03-05", "What time were the swimming lessons originally?").facts
    assert any("at 5" in line for line in got) and not any("6.15" in line for line in got), got


def test_an_event_said_again_with_another_day_and_no_number_is_the_later_one(store):
    tell(store, MON, "The chimney sweep comes tomorrow.")
    tell(store, MON, "Sorry, the chimney sweep comes the day after tomorrow.", "20:00")
    got = recall(store, MON, "When does the chimney sweep come?").facts
    assert any("day after" in line for line in got) and not any("comes tomorrow" in line for line in got), got


@pytest.mark.parametrize("mark", ["'", "\u2019", "\u02bc", "\u2018"])
def test_an_event_moved_is_read_the_same_with_every_apostrophe_mark(store, mark):
    tell(store, MON, f"I{mark}ve got Ana{mark}s recital at the chapel on Thursday.")
    tell(store, "2026-03-03", f"Ana{mark}s recital{mark}s moved to Saturday.")
    assert [(f.text, f.event_on) for f in store.facts() if "recital" in f.text] == [
        (f"Ana{mark}s recital{mark}s moved to Saturday. (earlier: I{mark}ve got Ana{mark}s recital at the chapel.)", "2026-03-07")]


# ---------------------------------------------------------------- week-sim's second run: what changed, and what is over
@pytest.mark.parametrize("disliked, now", [
    ("I hate fennel, it tastes like soap.", "I tried fennel again and I actually like it now."),
    ("I can't stand sardines.", "Had sardines at Mum's. I love them now."),
    ("I don't like kale because it's bitter.", "I used to hate kale but I like it these days."),
])
def test_it_that_they_like_now_is_the_thing_they_disliked(store, disliked, now):
    tell(store, "2026-11-02", disliked)
    tell(store, "2026-11-02", "I hate beetroot.", "19:40")
    tell(store, "2026-11-05", now)
    held = " | ".join(texts(store))
    assert disliked.rstrip(".") not in held and "beetroot" in held  # the one thing, not every dislike
    assert disliked in " ".join(f.text for f in store.history())


@pytest.mark.parametrize("now", ["I tried fennel again and I still don't like it now.", "I tried chard again and I like it now.",
                                 "Wren says she likes it now, the fennel."])
def test_a_dislike_that_still_stands_is_not_closed(store, now):
    tell(store, "2026-11-02", "I hate fennel, it tastes like soap.")
    tell(store, "2026-11-05", now)
    assert any("tastes like soap" in t for t in texts(store))


def test_a_thing_finished_is_over_in_every_note_of_it(store):
    tell(store, "2026-11-02", "The regatta leaflet is due on Friday.")
    tell(store, "2026-11-03", "They need the leaflet by Wednesday now.")
    tell(store, "2026-11-03", "I owe Wren the birthday leaflet by Wednesday.", "19:40")
    tell(store, "2026-11-04", "The regatta leaflet is done.")
    left = [t.text for t in store.threads() if t.state != "settled"]
    assert not any("They need the leaflet" in t for t in left) and not any("They need" in t for t in texts(store))
    assert any("birthday leaflet" in t for t in texts(store))  # another leaflet: still due


@pytest.mark.parametrize("said, told", [
    ("I have eggs and rice, what can I make?", []),
    ("I have a daughter called Zia, what can I make her?", ["I have a daughter called Zia"]),
    ("I've got a date on Friday, what should I cook?", ["I've got a date on Friday"]),
    ("I have a nut allergy, can you make a note?", ["I have a nut allergy"]),
])
def test_what_is_in_for_dinner_is_of_that_meal(said, told):
    assert told_in(said) == told
