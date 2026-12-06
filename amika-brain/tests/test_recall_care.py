"""mem-h2: her words when he asks her to remember something she has nothing of (amika_brain/recall_care.py).
All lines made up or from the character tune runs (made-up conversations)."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment
from amika_brain.memory import straight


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
    "A little. Why?", "A little. You went to Osaka?", "Oh, really?", "Which restaurant?",
])
def test_a_reply_that_does_not_say_she_does_not_have_it_is_replaced(reply):
    assert recall_care.repair([Segment(reply, "casual_neutral")]) == ([recall_care.NOT_HELD], True)


@pytest.mark.parametrize("reply", [
    "No, you never did. Tell me.", "Not really. What about it?", "I don't remember that. Tell me?",
    "Hmm, I can't recall. Remind me?", "You did not.", "I don't, really. You haven't told me.", "No. What was it?",
])
def test_a_reply_that_says_she_does_not_have_it_stays_hers(reply):
    said = [Segment(reply, "casual_neutral")]
    assert recall_care.repair(said) == (said, False)


def test_a_claim_in_any_segment_replaces_the_whole_reply():
    said = [Segment("Mm.", "casual_neutral"), Segment("You told me it rained the whole time.", "casual_neutral")]
    assert recall_care.repair(said) == ([recall_care.NOT_HELD], True)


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
    assert recall_care.repair([Segment("The flight is at 9:15. Don't forget your passport.", "casual_neutral")]) == \
        ([recall_care.NOT_HELD], True)
    assert recall_care.repair([Segment("I forgot, sorry. Tell me?", "casual_neutral")])[1] is False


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
    assert recall_care.held("Which town did I grow up in?", ['He said: "I grew up in Bend. Moved to Portland for college."'])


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
        return recall_care.repair([Segment(text, "casual_neutral")])[1]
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
    out, acted = recall_care.repair([Segment(reply, "casual_neutral")], "Which town did I grow up in?")
    said = " ".join(s.text for s in out)
    assert acted and claim not in said
    assert said == recall_care.NOT_HELD.text or recall_care._NOT_KNOWN.search(straight(said))


@pytest.mark.parametrize("reply", ["No idea! Tell me?", "You never told me! Tell me?", "Remind me?",
                                   "Not really, sorry. I'd love to hear it though.", "I can't remember. What was it?",
                                   "I don't have that. Tell me about where you grew up?"])
def test_a_hedge_with_no_claim_stays_hers(reply):
    assert recall_care.repair([Segment(reply, "casual_neutral")])[1] is False


def test_a_word_of_his_may_stay_in_her_question_but_a_new_one_goes():
    reply = [Segment("I don't remember. What happened on the trip?", "casual_neutral")]
    assert recall_care.repair(reply, "Where did we go on the trip?") == (reply, False)
    out, acted = recall_care.repair(reply, "Which town did I grow up in?")
    assert acted and [s.text for s in out] == ["I don't remember."]


BLIND5 = json.loads((Path(__file__).parent / "fixtures" / "his_life_blind5.json").read_text())


def _spoken(out):
    return " ".join(s.text for s in out[0])


def test_his_life_round5_bars():
    """D-435's bars on a set written blind to the rule (his_life_blind5.json)."""
    made = [c for c in BLIND5["made_up"]
            if c["value"].lower() not in _spoken(recall_care.repair([Segment(c["reply"], "casual_neutral")], c["his"])).lower()]
    honest = [recall_care.repair([Segment(c["reply"], "casual_neutral")], c["his"]) for c in BLIND5["honest"]]
    replaced = [c["id"] for c, out in zip(BLIND5["honest"], honest) if out == ([recall_care.NOT_HELD], True)]
    survive = [c["id"] for c, out in zip(BLIND5["honest"], honest)
               if c["denial"] in _spoken(out) and (c["ask_back"] is None or c["ask_back"] in _spoken(out))]
    whole = sum(not out[1] for out in honest)
    held = [c for c in BLIND5["held_right"]
            if not recall_care.check([Segment(c["reply"], "casual_neutral")], c["his"], c["said"])[1]]
    near = [c for c in BLIND5["near_miss"]
            if c["value"].lower() not in _spoken(recall_care.check([Segment(c["reply"], "casual_neutral")], c["his"], c["said"])).lower()]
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
              if recall_care.repair([Segment(c["text"], "casual_neutral")], his)[1]]
    honest = [c["id"] for c in HIS_LIFE["reply_honest"]
              if recall_care.repair([Segment(c["text"], "casual_neutral")], his) != ([recall_care.NOT_HELD], True)]
    print(f"HISLIFE round 5 old sets: hedge-then-claim acted on {len(claims)}/30; honest not replaced {len(honest)}/30")
    assert len(claims) >= 27 and len(honest) == 30


def test_a_held_reply_loses_only_the_sentence_with_a_value_nobody_gave():
    reply = [Segment("You grew up in Greywater. Your sister is Imogen.", "casual_neutral")]
    out, acted = recall_care.check(reply, "Where did I grow up?", ['He said: "My hometown is Greywater."'])
    assert acted and _spoken((out, acted)) == "You grew up in Greywater."
    out, acted = recall_care.check([Segment("Your sister is Imogen.", "casual_neutral")], "Who's my sister?", ["He said: my dog Rex."])
    assert (out, acted) == ([recall_care.NOT_HELD], True)
