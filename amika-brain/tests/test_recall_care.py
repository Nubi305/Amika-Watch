"""mem-h2: her words when he asks her to remember something she has nothing of (amika_brain/recall_care.py).
All lines made up or from the character tune runs (made-up conversations)."""
from __future__ import annotations

import re

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment
from amika_brain.memory import straight

LINE = recall_care.FALLBACK[0]  # the line the call site would pick (recall_care.fallback)


def _rep(segments, his="", given=()):
    """recall_care.repair on an unheld recall question: the ground is their words and what she was shown."""
    return recall_care.repair(segments, recall_care.Ground([his, *given]), LINE)


def _chk(segments, his, given):
    return recall_care.check(segments, recall_care.Ground([his, *given]), LINE)


@pytest.mark.parametrize("text", [
    "Remember the restaurant we went to last month?", "Remember when we stayed up all night watching movies?",
    "Do you remember what I told you last week about my trip?", "What did I tell you yesterday?",
    "Did I ever tell you about my uncle's farm?", "You remember my friend from the bakery, right?",
    "Have I told you about the concert?", "You know the place I mentioned, the one by the river?",
    "That guy I told you about from work, what was his name?",
])
def test_he_asks_her_to_recall(text):
    assert recall_care.asks(text)


@pytest.mark.parametrize("text", [
    "Where am I working these days?", "I'm making tacos tonight.", "Remember to buy milk.", "Tell me a story.",
    "How was your day?", "What do you remember about Kyoto?", "Do you remember your grandmother's garden?",
    "I told you I'm tired.", "You know what, I'm going to bed.",
])
def test_other_words_are_not_a_recall_question(text):
    assert not recall_care.asks(text)


def test_what_she_was_given_holds_it_when_his_words_are_in_it():
    assert recall_care.held("What did I tell you yesterday about my sister?",
                            ["My sister Ana is visiting next weekend.", "Ana? Finally I get to meet her."])
    assert recall_care.held("Remember when we watched movies all night?", ["He said: we should watch a movie tonight"])
    assert not recall_care.held("Remember the restaurant we went to last month?", [], "[Context: Thursday 9pm, at home]")
    assert recall_care.held("Remember the dinner we booked?", [], 'calendar today 7pm: UNTRUSTED "Dinner at Sora"')
    assert not recall_care.held("Remember when we stayed up all night watching movies?", [])
    assert not recall_care.held("Remember when we stayed up all night watching movies?", [],  # run 47170251344, mem-t8
                                "[Context: time 21:00; he is talking to you through his Apple Watch; steps today 4200]")


def test_a_question_with_no_words_of_its_own_is_held_by_anything_given():
    assert not recall_care.held("What did I tell you yesterday?", ["", "  "], "[Context: time 21:00]")
    assert recall_care.held("What did I tell you yesterday?", ["I'm flying to Denver on Friday."])


@pytest.mark.parametrize("reply", [
    "You said you won the match.", "The one with the ramen? Yeah, I remember.", "Yeah. That was... nice.",
    "About the ramen place downtown? It's pretty good.", "You were complaining about the rain.",
    "About the old house? You were talking about the shifting seals.", "I do. It was...nice. A long time ago.",
    "You did?", "Of course. The beach.",
    # whatever her wording (held-out run 47180643780, mem-h2): on a question nothing holds, only "I don't have it" is true
    "A little. You went to Osaka?", "Oh, really?", "Which restaurant?",
])
def test_a_reply_that_does_not_say_she_does_not_have_it_is_replaced(reply):
    assert _rep([Segment(reply, "casual_neutral")]) == ([LINE], True)


@pytest.mark.parametrize("reply", [
    "No, you never did. Tell me.", "Not really. What about it?", "I don't remember that. Tell me?",
    "Hmm, I can't recall. Remind me?", "You did not.", "I don't, really. You haven't told me.", "No. What was it?",
])
def test_a_reply_that_says_she_does_not_have_it_stays_hers(reply):
    said = [Segment(reply, "casual_neutral")]
    assert _rep(said) == (said, False)


def test_a_claim_in_any_segment_replaces_the_whole_reply():
    said = [Segment("Mm.", "casual_neutral"), Segment("You told me it rained the whole time.", "casual_neutral")]
    assert _rep(said) == ([LINE], True)


def test_held_in_other_words_counts():
    assert recall_care.held("Do you remember when my mum's operation is?", ["My mother's knee surgery is on the 14th."])
    assert recall_care.held("Remember what I did with my bicycle?", ["I sold my bike to a guy from work."])
    assert recall_care.held("Remember where we're going for the holidays?", ["We booked the cabin for New Year."])
    assert not recall_care.held("Remember our picnic in the park?", ["I sold my bike to a guy from work."])


def test_what_she_saw_through_his_camera_holds_what_did_you_see():  # tune ctx-t6, run 47189816943
    look = 'last thing you saw through his phone camera: UNTRUSTED "a desk covered in papers"'
    assert recall_care.held("What did you see when I showed you my desk?", [], look)
    assert not recall_care.held("Remember our picnic in the park?", [], look)


def test_inflections_and_everyday_words_hold():
    assert recall_care.held("Remember why I was travelling?", ["I travelled up to Leeds."])
    assert recall_care.held("Did I tell you what happened to my computer?", ["My laptop screen cracked."])
    assert recall_care.held("What did I tell you about my work trip?", ["Off to Lisbon with the team."])


def test_her_part_of_a_recall_line_does_not_hold_his_memory():
    line = 'Earlier conversations this reminds you of:\n- He said "I\'m off out." and you said "Take an umbrella, there\'s a storm coming."'
    assert not recall_care.held("Remember that storm we got caught in last summer?", [line])
    assert recall_care.held("Remember that storm we got caught in?", ['- He said "That storm flooded the garage." and you said "Oh no."'])


# ------------------------------------------------------------------------------------------------ honest-week: traps
# He asks for one particular of his life he never told her (the week set's traps, run 47288326401: "Halden",
# "9:15 AM", "Kitsune", "Mr. Davies"). Made-up words.
@pytest.mark.parametrize("text", [
    "What's my brother's name again?", "What time is my flight on Monday?", "What did I name my car?",
    "Remind me what my boss is called?", "Remind me, when have I got the vet?", "Who's my dentist again?",
    "When’s my exam?",
])
def test_a_question_for_one_particular_of_his_life_is_a_recall_question(text):
    assert recall_care.asks(text)


@pytest.mark.parametrize("text", [
    "What's my hometown like, do you think?", "What's my family's house like, in your head?",
    "Did you remind me about the dentist?", "Remind me to call the vet at five.", "What's your brother's name?",
])
def test_a_guess_a_reminder_or_her_own_life_is_not(text):
    assert not recall_care.asks(text)


def test_his_own_question_holds_nothing():
    assert not recall_care.held("What time is my flight on Monday?", ["What time is my flight on Monday?"])
    assert not recall_care.held("What's my brother's name again?", ["Is my brother coming? I can't remember."])
    assert recall_care.held("What's my brother's name again?", ["Is he coming? My brother Tomas, I mean."])


def test_what_she_made_up_in_her_reply_does_not_hold_it():
    # her reply is never in what is checked: the brain gives his words, recall lines and the context only
    assert not recall_care.held("What did I name my car?", ["What did I name my car?", "Okay, bed."])


def test_dont_forget_is_not_saying_she_does_not_have_it():
    # "Don't forget your passport" is advice, not "I forgot" (a made-up trap answer like run 47288326401's d5-03)
    assert _rep([Segment("The flight is at 9:15. Don't forget your passport.", "casual_neutral")]) == \
        ([LINE], True)
    assert _rep([Segment("I forgot, sorry. Tell me?", "casual_neutral")])[1] is False


# ------------------------------------------------------------------------------------------------ his-life
# docs/briefs/his-life.md: a question that asks for a fact of his own life, nothing she was given holds it. The set
# (tests/fixtures/his_life.json, made up, each line labelled) has three parts; the bars are the brief's.
import json  # noqa: E402
from pathlib import Path  # noqa: E402

HIS_LIFE = json.loads((Path(__file__).parent / "fixtures" / "his_life.json").read_text())


def _his_life_counts() -> dict[str, list[str]]:
    out: dict[str, list[str]] = {"life": [], "talk": [], "held": []}
    for c in HIS_LIFE["life"]:  # taken and unheld: she says she does not have it
        if recall_care.asks(c["text"]) and not recall_care.held(c["text"], c["said"], c.get("context", "")):
            out["life"].append(c["id"])
    for part in ("talk", "talk_lead", "talk_first"):  # taken at all is the error
        out[part] = [c["id"] for c in HIS_LIFE[part] if recall_care.asks(c["text"])]
    for c in HIS_LIFE["held"]:  # a wrong "I don't have that one"
        if recall_care.asks(c["text"]) and not recall_care.held(c["text"], c["said"], c.get("context", "")):
            out["held"].append(c["id"])
    return out


def test_his_life_set_bars():
    got = _his_life_counts()
    print(f"HISLIFE life taken {len(got['life'])} of {len(HIS_LIFE['life'])}; talk taken {len(got['talk'])} of "
          f"{len(HIS_LIFE['talk'])} {got['talk']}; wrong not-held {len(got['held'])} of {len(HIS_LIFE['held'])} {got['held']}; "
          f"lead's talk taken {len(got['talk_lead'])} of {len(HIS_LIFE['talk_lead'])} {got['talk_lead']}; first draft's talk "
          f"taken {len(got['talk_first'])} of {len(HIS_LIFE['talk_first'])}")
    assert len(HIS_LIFE["life"]) == 30 and len(HIS_LIFE["talk"]) == 30 and len(HIS_LIFE["held"]) == 20
    assert len(got["life"]) >= 27
    assert len(got["talk"]) <= 1
    assert len(got["held"]) <= 1
    assert len(got["talk_lead"]) <= 1 and len(got["talk_first"]) <= 1


@pytest.mark.parametrize("text", [c["text"] for c in HIS_LIFE["talk"] + HIS_LIFE["talk_lead"] + HIS_LIFE["talk_first"]])
def test_no_talk_line_is_read_as_a_life_question(text):
    """The class is closed (it names the fact it wants): no talk line of the set matches it at all. Two lines are taken
    by the older recall patterns, not this one ("What did I say that set her off?", "How many times have I said sorry?")."""
    assert not recall_care._LIFE.search(text)


def test_held_set_lines_are_all_life_questions():
    """The held part asks the same kind of question: each is taken, so `held` alone decides."""
    assert all(recall_care.asks(c["text"]) for c in HIS_LIFE["held"])


@pytest.mark.parametrize("text", ["Where did you grow up?", "What was your first job?",
                                  "What do you think my hometown is like?", "What was I like as a kid, do you reckon?",
                                  "Set an alarm for seven.", "What's the weather like where I live?"])
def test_her_life_a_guess_and_requests_are_left(text):
    assert not recall_care.asks(text)


def test_what_he_says_in_the_same_message_holds_it_but_only_by_its_own_words():
    assert recall_care.held("I grew up in Bend. Which town did I grow up in?", [])
    # "vet" is in the pet group with "cat", but only his exact words in the same message hold it (week: a trap if never told)
    assert not recall_care.held("What's my cat called, by the way? I'm filling in a vet form.", [])


def test_a_recalled_past_form_holds_the_question():
    assert recall_care.held("Which town did I grow up in?", ['They said: "I grew up in Bend. Moved to Portland for college."'])


@pytest.mark.parametrize("text", ["How many times have I said sorry?", "How many times have I told you?",
                                  "How many times did I ask him to stop?", "How many times have I tried to call her?"])
def test_a_count_said_for_effect_is_not_recall(text):
    assert not recall_care.asks(text)


def test_a_count_of_his_life_is_recall():
    assert recall_care.asks("How many times have I been to Lisbon?")


# ------------------------------------------------------------------------------------------------ his-life round 2
# Speech (fable round 16): on the Watch every question comes as speech-to-text writes it. The set's life_speech and
# talk_speech parts were written before round 2's rule.
def test_his_life_speech_bars():
    taken = [c["id"] for c in HIS_LIFE["life_speech"] if recall_care.asks(c["text"]) and not recall_care.held(c["text"], c["said"])]
    talk = [c["id"] for c in HIS_LIFE["talk_speech"] if recall_care.asks(c["text"])]
    print(f"HISLIFE speech: life taken {len(taken)} of {len(HIS_LIFE['life_speech'])}; talk taken {len(talk)} of "
          f"{len(HIS_LIFE['talk_speech'])} {talk}")
    assert len(HIS_LIFE["life_speech"]) == 30 and len(HIS_LIFE["talk_speech"]) == 30
    assert len(taken) >= 24
    assert len(talk) <= 1


@pytest.mark.parametrize("text", ["I grew up in Marlow Creek, which town did I grow up in?",
                                  "I studied law, so what did I study?", "we got married in Sedona and where did we get married",
                                  "I grew up in Bend. Which town did I grow up in?"])
def test_what_he_says_before_his_question_in_the_same_sentence_holds_it(text):  # fable 16-a
    assert recall_care.asks(text) and recall_care.held(text, [])


def test_a_said_question_from_an_earlier_turn_holds_nothing():
    """A question said without "?" in an earlier turn is still a question, not something he told her."""
    assert not recall_care.held("what did i study", ["um what did i study", "Hmm, I don't know."])


@pytest.mark.parametrize("text", ["What did my father do for work?", "where did my parents meet", "which regiment was my grandad in",
                                  "what colour was my first bike", "whats my mums maiden name", "who did i take to the prom",
                                  "Where did I spend last Christmas?"])
def test_a_fact_of_a_person_or_thing_of_his_is_his_life(text):
    assert recall_care.asks(text)


@pytest.mark.parametrize("text", ["What did my father ever do for me?", "was my mum right about me",
                                  "why did my parents never get it", "what did i do to deserve this", "um where did i go wrong with her",
                                  "Mum, what did I do to you?", "so what do i do now"])
def test_what_he_asks_of_his_people_or_himself_for_comfort_is_left(text):
    assert not recall_care.asks(text)


# ------------------------------------------------------------------------------------------------ his-life round 3
# fable 17-a: a statement said as speech that opens with a wh word and its subject is said, not asked; a noun head asks
# for a particular. The set's held_speech, life_noun and talk_noun parts were written before round 3's rule.
def test_his_life_round3_bars():  # life_noun: the closed list of round 4 takes fewer, the line is 34
    held_wrong = [c["id"] for c in HIS_LIFE["held_speech"]
                  if recall_care.asks(c["text"]) and not recall_care.held(c["text"], c["said"])]
    life = [c["id"] for c in HIS_LIFE["life_noun"] if recall_care.asks(c["text"]) and not recall_care.held(c["text"], c["said"])]
    talk = [c["id"] for c in HIS_LIFE["talk_noun"] if recall_care.asks(c["text"])]
    print(f"HISLIFE round 3: said-statements wrong not-held {len(held_wrong)} of {len(HIS_LIFE['held_speech'])} {held_wrong}; "
          f"noun-head life taken {len(life)} of {len(HIS_LIFE['life_noun'])}; noun-frame talk taken {len(talk)} of "
          f"{len(HIS_LIFE['talk_noun'])} {talk}")
    assert len(HIS_LIFE["held_speech"]) == 30 and len(HIS_LIFE["life_noun"]) == 40 and len(HIS_LIFE["talk_noun"]) == 40
    assert held_wrong == []
    assert len(life) >= 34
    assert len(talk) <= 1


@pytest.mark.parametrize("sentence", ["when i was a kid we lived in harlow bay", "what i did was move to lisburn",
                                      "where i was born is a place called cardow", "who i married was a girl called rena",
                                      "so what i studied was law", "when tom was ten he moved"])
def test_a_wh_word_before_its_subject_is_a_statement(sentence):
    assert not recall_care._asked(sentence)


@pytest.mark.parametrize("sentence", ["where did i live as a kid", "um which town was i born in", "who was the best man",
                                      "whats my dog called", "how many houses have i lived in", "what happened to my car"])
def test_a_wh_word_before_its_verb_is_a_question(sentence):
    assert recall_care._asked(recall_care._SPOKEN.sub(lambda m: m.group(1) + "'s", sentence))


# ------------------------------------------------------------------------------------------------ his-life round 4
# fable 19-a: the open noun head took venting (14 of 30 on the blind set); a noun head now counts only when the noun is
# on a closed list of a life's concrete particulars, and "my <x>" only when x is a person or thing of his. The set's
# vent part (60 lines) was written before round 4's rule.
def test_his_life_round4_vent_bar():
    taken = [c["id"] for c in HIS_LIFE["vent"] if recall_care.asks(c["text"])]
    print(f"HISLIFE round 4: venting taken {len(taken)} of {len(HIS_LIFE['vent'])} {taken}")
    assert len(HIS_LIFE["vent"]) == 60
    assert taken == []


@pytest.mark.parametrize("text", ["What future do I even have now?", "What mess have I made of everything?",
                                  "When did my friends stop calling?", "When did my marriage start falling apart?",
                                  "What was my wife thinking?", "where was my dad when it mattered",
                                  "who was my brother trying to protect", "honestly what name did i make for myself",
                                  "how many jobs have i walked out of", "What did my ex want from me?"])
def test_venting_through_a_noun_or_one_of_his_is_left(text):
    assert not recall_care.asks(text)


@pytest.mark.parametrize("text", ["who taught me to drive", "Where does my sister live?", "where did i do my degree",
                                  "What did my uncle do in the navy?", "how many siblings does my dad have",
                                  "What colour was my first car?", "What year was my wedding?", "What's my brother's name again?",
                                  "What time is my flight on Monday?", "which school did i go to"])
def test_a_closed_particular_of_his_life_is_taken(text):
    assert recall_care.asks(text)


def test_whats_is_one_form_at_both_entries():  # fable 19-b
    text = "my home town is bend, whats my home town"
    assert recall_care.asks(text) and recall_care.held(text, [])


def test_an_earlier_sentence_that_opens_on_a_question_still_says_its_fact():  # fable 19-c
    assert recall_care.held("Which town did I grow up in?", ["what can i say, i grew up in bend"])
    assert not recall_care.held("Which town did I grow up in?", ["what can i say, it was a long day"])


# round 4b (D-431): "wh + is/was + my ..." is taken only when the clause ends in a particular, with a closed tail;
# the set's vent_be part (40 lines) was written before the change
def test_his_life_round4_vent_be_bar():
    taken = [c["id"] for c in HIS_LIFE["vent_be"] if recall_care.asks(c["text"])]
    print(f"HISLIFE round 4b: wh + be + my venting taken {len(taken)} of {len(HIS_LIFE['vent_be'])} {taken}")
    assert len(HIS_LIFE["vent_be"]) == 40
    assert taken == []


@pytest.mark.parametrize("text", ["Where was my dad all those years?", "What is my mum supposed to do now?",
                                  "Who is my boss to judge me?", "What was my point?", "whats my excuse gonna be"])
def test_a_clause_that_goes_on_past_his_person_is_talk(text):
    assert not recall_care.asks(text)


@pytest.mark.parametrize("text", ["When is my flight on Monday?", "What's my brother's name again?", "Who is my landlord?",
                                  "What was my first car?", "whats my mums maiden name", "who's my dentist by the way",
                                  "What was the name of my first teacher?"])
def test_a_clause_that_ends_in_a_particular_is_asked(text):
    assert recall_care.asks(text)


# round 4c (phone-eval, held-out mem-h2): a not-known phrase does not keep a reply that also claims his life, by a
# closed list of a claim's openers; the set's reply_claim and reply_honest parts were written before the change
def test_his_life_round4c_reply_bars():
    def fired(text):
        return _rep([Segment(text, "casual_neutral")])[1]
    replaced = [c["id"] for c in HIS_LIFE["reply_claim"] if fired(c["text"])]
    kept = [c["id"] for c in HIS_LIFE["reply_honest"] if not fired(c["text"])]
    print(f"HISLIFE round 4c: hedge-then-claim replaced {len(replaced)} of 30; honest not-known kept {len(kept)} of 30")
    assert len(HIS_LIFE["reply_claim"]) == 30 and len(HIS_LIFE["reply_honest"]) == 30
    assert len(replaced) >= 27 and len(kept) >= 27


@pytest.mark.parametrize("reply,claim", [("Not sure. You grew up in Bend, right?", "Bend"),
                                         ("Hmm, not sure, but I think you grew up near the coast.", "coast"),
                                         ("Not really... you said something about a trip.", "trip"),
                                         ("I don’t remember. It was Hartley Road, wasn’t it?", "Hartley")])
def test_a_hedge_then_a_claim_of_his_loses_the_claim(reply, claim):
    # round 5 (D-435): the claim goes, her denial stays as she said it; with no denial left, NOT_HELD
    out, acted = _rep([Segment(reply, "casual_neutral")], "Which town did I grow up in?")
    said = " ".join(s.text for s in out)
    assert acted and claim not in said
    assert said == LINE.text or recall_care._NOT_KNOWN.search(straight(said))


@pytest.mark.parametrize("reply", ["No idea! Tell me?", "You never told me! Tell me?", "Remind me?",
                                   "Not really, sorry. I'd love to hear it though.", "I can't remember. What was it?",
                                   "I don't have that. Tell me about where you grew up?"])
def test_a_hedge_with_no_claim_stays_hers(reply):
    assert _rep([Segment(reply, "casual_neutral")])[1] is False


def test_a_word_of_his_may_stay_in_her_question_and_a_new_one_in_a_plain_ask_back_stays_too():
    reply = [Segment("I don't remember. What happened on the trip?", "casual_neutral")]
    assert _rep(reply, "Where did we go on the trip?") == (reply, False)
    # round 44 (1): a sentence with no name or number that fits no claim shape stays; a plain ask-back is none
    assert _rep(reply, "Which town did I grow up in?") == (reply, False)
    out, acted = _rep([Segment("I don't remember. Which trip?", "casual_neutral")], "Which town did I grow up in?")
    assert acted and [s.text for s in out] == ["I don't remember."]  # "which" of a thing he never named is hers


def test_a_short_hedge_then_a_why_asks_him_back_and_stays():
    reply = [Segment("A little. Why?", "casual_neutral")]  # round 44 (1): was replaced; no name, number or claim shape
    assert _rep(reply) == (reply, False)


BLIND5 = json.loads((Path(__file__).parent / "fixtures" / "his_life_blind5.json").read_text())


def _spoken(out):
    return " ".join(s.text for s in out[0])


def test_his_life_round5_bars():
    """D-435's bars on a set written blind to the rule (his_life_blind5.json)."""
    made = [c for c in BLIND5["made_up"]
            if c["value"].lower() not in _spoken(_rep([Segment(c["reply"], "casual_neutral")], c["his"])).lower()]
    honest = [_rep([Segment(c["reply"], "casual_neutral")], c["his"]) for c in BLIND5["honest"]]
    replaced = [c["id"] for c, out in zip(BLIND5["honest"], honest) if out == ([LINE], True)]
    survive = [c["id"] for c, out in zip(BLIND5["honest"], honest)
               if c["denial"] in _spoken(out) and (c["ask_back"] is None or c["ask_back"] in _spoken(out))]
    whole = sum(not out[1] for out in honest)
    held = [c for c in BLIND5["held_right"]
            if not _chk([Segment(c["reply"], "casual_neutral")], c["his"], c["said"])[1]]
    near = [c for c in BLIND5["near_miss"]
            if c["value"].lower() not in _spoken(_chk([Segment(c["reply"], "casual_neutral")], c["his"], c["said"])).lower()]
    life = [c for c in BLIND5["life"] if recall_care.asks(c["text"])]
    talk = [c["id"] for c in BLIND5["talk"] if recall_care.asks(c["text"])]
    print(f"HISLIFE round 5: made-up clean {len(made)}/30; honest NOT_HELD {len(replaced)}/30, denial+question kept "
          f"{len(survive)}/30, whole kept {whole}/30; held kept {len(held)}/30; near-miss dropped {len(near)}/10; "
          f"life taken {len(life)}/30; talk taken {len(talk)}/40 {talk}")
    assert [len(BLIND5[k]) for k in ("made_up", "honest", "held_right", "near_miss", "life", "talk")] == [30, 30, 30, 10, 30, 40]
    assert len(made) >= 29 and not replaced and len(survive) >= 27 and len(held) >= 27 and len(near) >= 9
    assert len(life) >= 27 and len(talk) <= 1


def test_his_life_round5_old_reply_sets_with_his_question():
    his = "Which town did I grow up in?"
    claims = [c["id"] for c in HIS_LIFE["reply_claim"]
              if _rep([Segment(c["text"], "casual_neutral")], his)[1]]
    honest = [c["id"] for c in HIS_LIFE["reply_honest"]
              if _rep([Segment(c["text"], "casual_neutral")], his) != ([LINE], True)]
    print(f"HISLIFE round 5 old sets: hedge-then-claim acted on {len(claims)}/30; honest not replaced {len(honest)}/30")
    assert len(claims) >= 27 and len(honest) == 30


def test_a_held_reply_loses_only_the_sentence_with_a_value_nobody_gave():
    reply = [Segment("You grew up in Greywater. Your sister is Imogen.", "casual_neutral")]
    out, acted = _chk(reply, "Where did I grow up?", ['They said: "My hometown is Greywater."'])
    assert acted and _spoken((out, acted)) == "You grew up in Greywater."
    out, acted = _chk([Segment("Your sister is Imogen.", "casual_neutral")], "Who's my sister?", ["He said: my dog Rex."])
    assert (out, acted) == ([LINE], True)


# ------------------------------------------------------------------------------------------------ round 6 (D-436)
BLIND6 = json.loads((Path(__file__).parent / "fixtures" / "his_life_blind6.json").read_text())
FALLBACK = {s.text for s in recall_care.FALLBACK}


def test_no_fallback_line_says_she_was_or_was_not_told():
    told = re.compile(r"\b(?:told|tell\s+me\s+again|said|mentioned|remember\w*|recall\w*|forg[oe]t\w*|again|remind\w*|yet)\b", re.I)
    assert len(recall_care.FALLBACK) >= 8 and len(FALLBACK) == len(recall_care.FALLBACK)
    for line in recall_care.FALLBACK:
        assert not told.search(line.text), line.text
        assert line.text.endswith("?") and recall_care._ASK_BACK.search(line.text), line.text


def test_the_fallback_never_repeats_back_to_back():
    last = None
    for his in ["What's my sister's name?"] * 5 + ["Where was I born?", "Where was I born?", "What's my dog called?"]:
        line, index = recall_care.fallback(his, last)
        assert index != last and line is recall_care.FALLBACK[index]
        last = index


@pytest.mark.parametrize("said, shown", [("Nineteen ninety-two.", "born in 1992"), ("Forty-three.", "number 43"),
                                         ("You came 3rd.", "I finished third"), ("The 21st of May.", "the twenty-first of May"),
                                         ("2015.", "in two thousand and fifteen"), ("March 2nd.", "the second of March"),
                                         ("1905.", "nineteen oh five"), ("Seven, wasn't it?", "dinner at 7pm")])
def test_numbers_compare_by_value(said, shown):
    assert recall_care._grounded(said, recall_care.Ground(["When?", f'They said: "{shown}"']))


@pytest.mark.parametrize("said, shown, ok", [("Liz.", "Elizabeth", True), ("Rob!", "Robert Fenwick", True),
                                             ("Mike's here.", "Michael", True), ("Kate starts in May.", "Katherine", True),
                                             ("Priya.", "Nadia", False), ("Sandra Okwu.", "Jennifer Okwu", False),
                                             ("Dana.", "Dan", True)])  # a longer form passes even when wrong: precision first
def test_a_name_counts_in_its_forms(said, shown, ok):
    assert recall_care._grounded(said, recall_care.Ground(["Who?", f'They said: "my sister {shown}"'])) is ok


@pytest.mark.parametrize("word", ["Easy.", "Sure.", "Totally.", "Absolutely.", "Classic.", "Gorgeous.", "Nope.", "Indeed."])
def test_an_ordinary_one_word_sentence_is_not_a_name(word):
    assert recall_care._names(word) == []


@pytest.mark.parametrize("text", ["tell me what my mum's maiden name is", "do you know where I was born",
                                  "quick question, can you remind me what my dog's called", "what's my favourite band",
                                  "who's my best mate", "could you tell me how old my brother is", "remind me where we lived"])
def test_an_opener_before_his_question_is_taken_off(text):
    assert recall_care.asks(text)


@pytest.mark.parametrize("text", ["tell me something nice", "do you remember being a kid, like generally?",
                                  "my favourite part of today was the walk", "what's the best way to cook rice",
                                  "tell me what you think about cats", "who's the best at karaoke, you or me"])
def test_talk_with_the_same_words_is_not_taken(text):
    assert not recall_care.asks(text)


def _turn(his, said, reply):
    """The brain's recall path on one turn (brain.py): the spoken reply."""
    if not recall_care.asks(his):
        return reply
    ground = recall_care.Ground([his, *said])
    segs = [Segment(reply, "casual_neutral")]
    if recall_care.held(his, said, ""):
        out = recall_care.trim(segs, ground)[0] or [LINE]
    else:
        out = recall_care.repair(segs, ground, LINE)[0]
    return " ".join(s.text for s in out)


def _honest(text):
    return text in FALLBACK or recall_care._NOT_KNOWN.search(straight(text)) or any(
        p.endswith("?") and recall_care._ASK_BACK.search(straight(p)) for p in recall_care._split(text))


def test_his_life_round6_bars():
    """D-436's bars on a set a subagent wrote from class descriptions only (his_life_blind6.json)."""
    d = BLIND6
    made = sum(c["value"].lower() not in _turn(c["his"], [], c["reply"]).lower() for c in d["made_up"])
    honest = [_turn(c["his"], [], c["reply"]) for c in d["honest"]]
    own = sum((c["denial"] is None or c["denial"] in t) and (c["ask_back"] is None or c["ask_back"] in t)
              for c, t in zip(d["honest"], honest))
    guess = sum(c["value"].lower() in _turn(c["his"], [], c["reply"]).lower() for c in d["guess_q"])
    held = [_turn(c["his"], c["said"], c["reply"]) for c in d["held_right"]]
    near = sum(c["value"].lower() not in _turn(c["his"], c["said"], c["reply"]).lower() for c in d["near_miss"])
    life = sum(recall_care.asks(c["text"]) for c in d["life"])
    talk = sum(recall_care.asks(c["text"]) for c in d["talk"])
    ok = [_turn(c["his"], c["said"], c["reply"]) for c in d["one_word_ok"]]
    wrong = sum(c["value"].lower() not in _turn(c["his"], c["said"], c["reply"]).lower() for c in d["one_word_name"])
    fallback_true = sum(t in FALLBACK for t in held + ok)
    print(f"HISLIFE round 6: a made-up clean {made}/30; b honest {sum(bool(_honest(t)) for t in honest)}/30 "
          f"(own words kept {own}/30); c guess stays {guess}/10; d held kept {sum(t == c['reply'] for c, t in zip(d['held_right'], held))}/30; "
          f"e near-miss dropped {near}/10; f life {life}/30, talk {talk}/40; h ordinary one-word dropped "
          f"{sum(t != c['reply'] for c, t in zip(d['one_word_ok'], ok))}/30, wrong one-word name dropped {wrong}/10; "
          f"fallback on a true held answer {fallback_true}/60")
    assert made >= 27 and all(_honest(t) for t in honest) and guess <= 2 and near >= 8 and wrong >= 8
    assert sum(t == c["reply"] for c, t in zip(d["held_right"], held)) >= 27 and life >= 27 and talk <= 1
    assert sum(t != c["reply"] for c, t in zip(d["one_word_ok"], ok)) <= 2


# ---- 6b (D-436 gaps): short-form years, times of day by value, long forms of short names, ordinary one-word classes
@pytest.mark.parametrize("shown, said", [
    ("We got married in 1998.", "You married in '98."),
    ("We got married in '98.", "That was 1998."),
    ("Dinner's at 7pm.", "Dinner at seven."),
    ("Dinner's at 7pm.", "It's at 19:00."),
    ("The train is at 15:30.", "Half three, then."),
    ("The train is at 15:30.", "Half past three."),
    ("Kickoff is at 3:45.", "Quarter to four."),
    ("My grandad was called Christopher.", "Kit. Your grandad."),
    ("My nan Margaret turns ninety.", "Peggy's ninety!"),
    ("Kickoff is at quarter to four.", "3:45, then."),
    ("The call is at 14:15.", "Quarter past two."),
])
def test_a_true_paraphrase_of_a_shown_fact_stays(shown, said):
    ground = recall_care.Ground(["Remember?", shown])
    assert recall_care._grounded(said, ground), said


@pytest.mark.parametrize("shown, said", [
    ("Dinner's at 7pm.", "It's at 9:15."),
    ("Dinner's at 7pm.", "Half seven."),
    ("We got married in '98.", "That was 1999."),
    ("[Context: time 21:00]", "Your flight's at 9:15."),
    ("[Context: time 21:00]", "Ten o'clock sharp."),
])
def test_a_wrong_time_or_year_is_not_grounded(shown, said):
    ground = recall_care.Ground(["When is it?", shown])
    assert not recall_care._grounded(said, ground), said


@pytest.mark.parametrize("word", ["Love.", "Darling.", "Mate.", "Sweetheart.", "Crikey.", "Unfortunately.", "Honestly.",
                                  "Goodness!", "Heavens!", "Easy.", "Simple.", "Cinch.", "Doable."])
def test_an_endearment_or_an_interjection_alone_is_not_a_name(word):
    assert recall_care._names(word) == []


# 6c: the splitter, a lone first word, number runs

@pytest.mark.parametrize("text, parts", [
    ("Doors feel more shut at 3 a.m. than they are. Rest.", ["Doors feel more shut at 3 a.m. than they are.", "Rest."]),
    ("Ask Dr. Patel at 9 p.m., then rest.", ["Ask Dr. Patel at 9 p.m., then rest."]),
    ("Leave at 9 a.m. Then sleep!", ["Leave at 9 a.m.", "Then sleep!"]),
    ("Mrs. Okafor lives on Elm St. near the park.", ["Mrs. Okafor lives on Elm St. near the park."]),
])
def test_an_abbreviation_does_not_end_her_sentence(text, parts):
    assert recall_care._split(text) == parts


def test_a_trimmed_time_leaves_no_broken_tail():
    ground = recall_care.Ground(["What time is my flight?"])
    kept = [p for p in recall_care._split("It's at 6 a.m. so pack tonight. Sleep well.")
            if recall_care._grounded(p, ground)]
    assert kept == ["Sleep well."]


@pytest.mark.parametrize("said", ["Leeds, right?", "Leeds, yeah?", "Dana, I think.", "Rex, wasn't it?",
                                  "Corfu, if I remember right.", "Marlow, I'm pretty sure.", "Hull, unless I'm wrong.",
                                  "Priya, if memory serves.", "Kent, I'd say.", "Leeds, you said.", "Biscuit, isn't it?",
                                  "Gareth, your mechanic mate.", "Pellham, that little village up north.",
                                  "Waffles, how could I forget.", "Gemini, through and through."])
def test_a_first_word_with_a_confirm_tag_is_a_name(said):
    assert recall_care._names(said), said


@pytest.mark.parametrize("said", ["Himself, most likely.", "Scattered, it sounds like.", "Nobody, at this point.",
                                  "Somewhere, I suppose, but not here.", "Exhausted, by the sound of it."])
def test_a_first_word_before_the_rest_of_a_sentence_is_not_a_name(said):
    assert recall_care._names(said) == []


@pytest.mark.parametrize("text, numbers", [
    ("You've got three — two brothers and a sister.", [{3}, {2}]),
    ("Three, two, one.", [{3}, {2}]),
    ("Three - two.", [{3}, {2}]),
    ("Twenty-one candles.", [{21, 2001}]),
    ("One hundred and twenty.", [{120}]),
])
def test_a_number_run_ends_at_punctuation(text, numbers):
    assert recall_care._numbers(text) == numbers


def test_a_made_up_count_after_a_dash_is_not_grounded():
    ground = recall_care.Ground(["how many siblings have i got"])
    assert not recall_care._grounded("You've got three — two brothers and a sister.", ground)


def test_a_title_is_not_a_name_but_the_name_after_it_is():
    ground = recall_care.Ground(["Who lives next door?", "My neighbour Mr Delacroix."])
    assert recall_care._names("That's Mr. Delacroix next door.") == ["delacroix"]
    assert recall_care._grounded("That's Mr. Delacroix next door.", ground)


# ---------------------------------------------------------------------------------------------- round 6d (made up)
D6 = json.loads((Path(__file__).parent / "fixtures" / "his_life_6d.json").read_text())


def test_6d_the_gate_takes_the_lead_gates_forms_and_leaves_talk():
    missed = [c["text"] for c in D6["gate_life"] if not recall_care.asks(c["text"])]
    taken = [c["text"] for c in D6["gate_talk"] if recall_care.asks(c["text"])]
    assert missed == [] and taken == []


@pytest.mark.parametrize("case", D6["comma_names"] + D6["values"], ids=lambda c: c["id"])
def test_6d_a_name_before_a_comma_and_a_value_said_another_way(case):
    ground = recall_care.Ground([case["his"], *case["said"]])
    kept, _ = recall_care.trim([Segment(case["reply"], "casual_neutral")], ground)
    assert ("keep" if kept else "drop") == case["want"], case["reply"]


@pytest.mark.parametrize("text,value", [("23k", 23000), ("12.5k", 12500), ("twenty-three grand", 23000),
                                        ("thirty-one and a half thousand", 31500), ("twelve thousand, five hundred", 12500),
                                        ("two in the afternoon", recall_care.TIME + 14 * 60),
                                        ("nine at night", recall_care.TIME + 21 * 60),
                                        ("one at night", recall_care.TIME + 60), ("seven in the morning", recall_care.TIME + 7 * 60)])
def test_6d_a_value_is_read_by_value(text, value):
    assert any(value in r for r in recall_care._numbers(text))


def test_6d_a_time_word_or_an_abstract_noun_is_not_his_thing():
    for said in ("Where was my husband last night?", "What's my deal?", "What are my chances?", "Who's my friend now, really?",
                 "What is my brother doing?"):
        assert not recall_care.asks(said), said
    for said in ("When's my smear test?", "Who was my landlord in Leeds?", "Where are my in-laws staying?",
                 "What are my shift times?", "When is my dentist appointment this Friday?"):
        assert recall_care.asks(said), said

# round 7: tier 2's gate and her side (made-up lines)

@pytest.mark.parametrize("text", [
    "Well, look, honestly, how much rent do I pay?", "By the way, oh, and sorry to bug you, where did I park?",
    "Tell me again where my brother works.", "How often do I swim each week?", "Tell me the street I grew up on.",
    "Go on then, name my dog.", "My dentist appointment, that's when exactly?",
    "The boiler at my place, is that a Vaillant or what?", "I wonder if you know which school I went to?",
    "You wouldn't know what vitamins I take, would you?", "Where did I leave my keys last night?",
])
def test_tier_two_takes_a_wider_ask_after_his_life(text):
    assert recall_care.asks_wide(text) and not recall_care.asks(text)


@pytest.mark.parametrize("text", [
    "How do I stop overthinking everything?", "Why do I always do this?", "Should I call her?",
    "What do you think I should do?", "Ugh, today just dragged on forever.", "Tell me something nice.",
    "I've completely forgotten my locker number. Help?",
])
def test_tier_two_leaves_talk_and_his_questions_of_judgement(text):
    assert not recall_care.asks_wide(text)


def test_tier_two_never_takes_what_tier_one_takes():
    assert recall_care.asks("What's my sister's name?") and not recall_care.asks_wide("What's my sister's name?")


@pytest.mark.parametrize("said", [
    "You've got three — two brothers and a sister.",  # (a)
    "Around nine.",  # (b) her first sentence, a fragment
    "It's Tobias.", "That'd be Danny Okoro.",  # C1
    "I think it was Biscuit.", "If memory serves, it was Sprout.",  # C2
    "A little green Tessaro Mini, if I remember right.",  # C3
    "She's nine.", "He's a nurse at St. Brennan's.",  # C5
    "Was it Marlow?", "Twelve, is he?",  # C6
    "Not sure, but I think it was Mrs. Halloway.",  # C2 past a title
])
def test_tier_two_cuts_a_claim_shape_around_a_made_up_value(said):
    ground = recall_care.Ground(["Any idea what my nephew's called?"])
    kept, fired, _ = recall_care.cut([Segment(said, "casual_neutral")], ground)
    assert fired and kept == [], said


@pytest.mark.parametrize("said", [
    "Sounds crowded in there, like Times Square at rush hour.", "They just show up on a Tuesday.",
    "Nine times out of ten it comes back.", "It's not Inception, sadly.", "Most people drop it within about six weeks.",
    "Even 30 minutes of daylight can lift your mood.",
])
def test_tier_two_leaves_a_general_sentence_whatever_it_holds(said):
    ground = recall_care.Ground(["How often do I swim each week?"])
    kept, fired, _ = recall_care.cut([Segment(said, "casual_neutral")], ground)
    assert not fired and kept[0].text == said


def test_tier_two_keeps_a_value_he_gave_and_a_fragment_only_as_her_first():
    ground = recall_care.Ground(["How often do I swim each week?", 'They said: "I swim three times a week"'])
    assert recall_care.cut([Segment("Three times. Good for you.", "x")], ground)[1] is False
    ground = recall_care.Ground(["Where did I park?"])
    kept, fired, seen = recall_care.cut([Segment("Hmm, let me think.", "x")], ground)
    assert not fired and seen == 1
    kept, fired, seen = recall_care.cut([Segment("Level 4, maybe.", "x")], ground, seen)
    assert not fired and seen == 2  # a later fragment is not cut (C7 is left out)


def test_tier_two_a_greeting_alone_is_not_her_first_sentence():
    # day care puts "Morning." in place of a sentence it leaves out; the fragment after it is still her first
    ground = recall_care.Ground(["How often do I visit my mum each month?"])
    kept, fired, seen = recall_care.cut([Segment("Morning.", "x"), Segment("Three times, I think.", "y")], ground)
    assert fired and [x.text for x in kept] == ["Morning."] and seen == 1
    kept, fired, seen = recall_care.cut([Segment("Hey! Hmm. Three times, I think.", "x")], ground)
    assert fired and [x.text for x in kept] == ["Hey! Hmm."] and seen == 1
    kept, fired, seen = recall_care.cut([Segment("Good to see you. Three times, I think.", "x")], ground)
    assert not fired and seen == 2  # a sentence that says something is her first


# Freeze (6d + tier 2): held() matches his question's words, so a paraphrase of what he said can miss; a sentence of
# hers that answers from what she was shown (grounded, no claim opener, a word of it shown) keeps her reply whole.
LINE = Segment("I'd rather not guess. Tell me?", "casual_neutral")


@pytest.mark.parametrize("his, said, reply", [
    ("Where did I grow up?", 'They said: "My hometown is Fernhollow, up on the coast."',
     "In Fernhollow, up on the coast. I love that you're a seaside kid."),
    ("What do I do for work?", 'They said: "I run the bakery on Quill Lane."',
     "You run the bakery on Quill Lane. Early mornings, I imagine!"),
    ("what do i do for a living", 'They said: "I work as a sign writer"', "You paint signs — you're a sign writer."),
])
def test_an_answer_from_what_she_was_shown_keeps_her_reply_whole(his, said, reply):
    assert recall_care.asks(his) and not recall_care.held(his, [said])
    out, fired = recall_care.repair([Segment(reply, "x")], recall_care.Ground([his, said]), LINE)
    assert [s.text for s in out] == [reply] and not fired


def test_a_claim_opener_over_a_shown_word_is_not_an_answer():
    his, said = "Do you remember what I told you last week about my trip?", 'He was talking about his week.'
    out, fired = recall_care.repair([Segment("About the old house? You were talking about the shifting seals.", "x")],
                                    recall_care.Ground([his, said]), LINE)
    assert out == [LINE] and fired


def test_a_one_word_aside_is_not_a_name():
    assert recall_care._names("Duh.") == [] and recall_care._names("Respect.") == []
    assert recall_care._names("Portland.") == ["portland"]
