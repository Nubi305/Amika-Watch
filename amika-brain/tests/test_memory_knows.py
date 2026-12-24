"""memory-max, "knowledge, not sentences": what is kept of what they say, what she knows of them by kind (knows.py), and
"What do you know about me?". Made-up names and lines only; every day is given (R-024)."""
from __future__ import annotations

import sqlite3
from datetime import date

import pytest

from amika_brain import knows, memory
from amika_brain.memory import Fact, MemoryStore, chunks_from, they_line, told_in, untold

START = 1800000000.0  # Friday 15 January 2027
DAY = 86400.0
TODAY = date(2027, 1, 15)


@pytest.fixture
def store(tmp_path):
    out = MemoryStore(tmp_path / "m.sqlite3", clock=lambda: START)
    yield out
    out.close()


def say(store, *lines, at=START - DAY):
    for i, line in enumerate(lines):
        store.learn_from(line, at=at + i, turn_id=f"t{at}-{i}")


def known(store):
    return [(k.kind, k.text) for k in store.knowledge()]


def of(text):
    """The kinds and lines read from one message."""
    return [(k.kind, k.text) for k in knows.knowledge([Fact("life:x", "said", c, START) for c in chunks_from(text)])]


# --------------------------------------------------------------------------------------------- what is not kept at all
@pytest.mark.parametrize("text", [
    "What should I feed a puppy?", "whats the capital of peru", "how do i get wax out of a rug", "is a tomato a fruit", "do cats dream",
    "can you hear me", "who invented the zip", "any tips for a job interview",
    "Tell me a joke.", "Remind me to call Osk at nine", "set a timer for ten minutes", "play summat quiet", "add oat milk to the list",
    "Can you sing something?", "I want you to read me a poem.", "stop talking", "Let's play a game",
    "You're funny.", "I love you", "I like talking to you", "you sound different today", "ur the best", "I missed you",
    "That's hilarious.", "good night", "thanks for that", "never mind", "lol ok", "she just dropped her toast lmao",
    "ur the first one i told", "thx ur a star", "bet you didn't know that", "that last joke was awful", "dont laugh at me", "text Osk that im on my way",
    "tell Osk happy birthday", "pick one, tea or coffee", "is ice always cold", "is a crow smarter than a magpie", "what goes with green",
    "ugh this bus is late", "omg what a day", "if i won the lottery id buy a lake", "traffic is awful", "it's chucking it down", "so hungry i could eat a table",
    "The kettle's boiling.", "everyone on this train is asleep", "the woman next to me is snoring", "morning love"])
def test_a_question_an_order_a_remark_and_small_talk_are_not_kept(store, text):
    say(store, text)
    assert store.facts() == []


@pytest.mark.parametrize("text", [
    "I love jazz", "Stop smoking day 3 and I'm grumpy", "My sister Nell is a vet", "You know my brother Osk moved to Marrow Bay", "I like to swim on Sundays", "I want to learn the cello", "Give me rain over sun any day",
    "ugh my boss Osk fired someone", "The house is in Marrow Bay", "The train is at 14:05", "Traffic was bad on the 9th so we moved the picnic to the 12th",
    "The gate code is 4417", "The spare key is under the blue pot", "Tell me about it, my sister Nell is moving out", "If I get the job we move in May"])
def test_what_they_tell_is_kept(store, text):
    say(store, text)
    assert store.facts(), text


def test_an_order_that_tells_something_keeps_what_it_tells(store):
    assert told_in("Remind me to fetch Osk, he lands at six") == ["He lands at six"]
    say(store, "Call me a nerd but I love spreadsheets")
    assert [f.text for f in store.facts()][0] == 'They said: "I love spreadsheets"'


@pytest.mark.parametrize("said, told", [
    ("my friend Osk is getting married whats a good present", "my friend Osk is getting married"),
    ("my knee is sore again does it need ice", "my knee is sore again"),
    ("the baby is seven weeks old how many hours do newborns sleep", "the baby is seven weeks old"),
    ("I'm left handed do lefties write slower", "I'm left handed"),
    ("I know what is wrong with it", "I know what is wrong with it"), ("I forgot how much is it a month", "I forgot how much is it a month"),
    ("I do dishes on Mondays", "I do dishes on Mondays"), ("My sister said what is the point", "My sister said what is the point")])
def test_what_is_told_ends_where_the_question_it_runs_into_begins(said, told):
    assert told_in(said) == [told]


def test_what_is_in_for_dinner_is_not_a_fact_of_their_life_and_what_they_own_is(store):
    say(store, "I have eggs and rice. What can I cook?")
    say(store, "There's half a leek in the fridge.")
    assert store.facts() == []
    say(store, "I have a guitar and two amps.")
    assert "guitar" in store.facts()[0].text


def test_one_word_that_counts_is_enough_for_a_liking_and_for_news_of_someone():
    assert chunks_from("I'm really into birdwatching these days.") and chunks_from("She's doing her exams.")
    assert untold("Any tips on birdwatching") and not chunks_from("it is windy")


# --------------------------------------------------------------------------------------------- which kind, in their words
@pytest.mark.parametrize("text, kind, line", [
    ("I love pistachio ice cream", "like", "You love pistachio ice cream."),
    ("cant abide karaoke me", "dislike", "You can't abide karaoke."),
    ("Hate mushrooms.", "dislike", "You hate mushrooms."),
    ("I wanna be a vet one day", "goal", "You want to be a vet one day."),
    ("I'm saving up for a boat", "goal", "You're saving up for a boat."),
    ("im a night porter at the infirmary", "work", "You're a night porter at the infirmary."),
    ("Retired from the post office in April", "work", "You retired from the post office in April."),
    ("I live in a tiny flat in Marrow Bay", "home", "You live in a tiny flat in Marrow Bay."),
    ("i share a house with three others in Dunmore", "home", "You share a house with three others in Dunmore."),
    ("got a tortoise called Admiral hes like 40", "pet", "You've got a tortoise called Admiral he's like 40."),
    ("I'm allergic to penicillin", "about", "You're allergic to penicillin."),
    ("i dont drink", "about", "You don't drink."),
    ("I'm flying to Lisbon on Friday", "plan", "You're flying to Lisbon on Friday."),
    ("My dad's got a bad knee", "person", "Your dad's got a bad knee."),
])
def test_each_thing_told_has_its_kind_and_is_said_to_them(text, kind, line):
    assert (kind, line) in of(text)


def test_who_someone_is_to_them_is_a_line_of_its_own():
    assert of("My mate Callum is moving out") == [("person", "Callum is your mate."), ("person", "Your mate Callum is moving out.")]
    assert ("person", "Pike is your landlord.") in of("my landlord Pike fixed the boiler")
    assert not any(k == "person" for k, _ in of("My car Betsy broke down"))


def test_two_things_in_one_line_are_two():
    assert of("i work at a garden centre but i wanna be a vet") == [("work", "You work at a garden centre."), ("goal", "You want to be a vet.")]
    assert of("I love jazz and I love blues") == [("like", "You love jazz and you love blues.")]


def test_someone_elses_liking_is_theirs_and_no_liking_comes_from_a_question_or_a_wish():
    assert of("My wife loves gardening") == [("person", "Your wife loves gardening.")]
    assert not any(k in ("like", "dislike") for t in ("What do puppies eat?", "I'd love a coffee", "I like it", "I used to love chess",
                                                       "I went bowling last night") for k, _ in of(t))


def test_the_dog_and_i_are_two_only_when_they_do_it_together():
    assert of("My dog Pickle died and I miss him")[0][1] == "Your dog Pickle died and you miss him."
    assert of("My sister Nell and I are going to Rome in May")[-1][1] == "You and your sister Nell are going to Rome in May."


def test_she_in_the_next_line_is_who_was_just_named(store):
    say(store, "My sister Nell is a nurse.", "She's moving to Dunmore in May.")
    assert ("plan", "Nell's moving to Dunmore in May.") in known(store)


def test_forgetting_the_fact_takes_what_is_known_from_it(store):
    say(store, "I love jazz")
    assert known(store) == [("like", "You love jazz.")]
    store.db.execute("DELETE FROM facts WHERE key = ?", (store.knowledge()[0].key,))
    assert known(store) == []


def test_no_line_kept_or_known_guesses_a_he(store):
    say(store, "My name is Sam", "I live in Marrow Bay", "My sister Nell is a nurse", "I work at a bakery", "My birthday is 3 May",
        "My dog is called Pickle", "My favourite colour is teal", "I've moved to Dunmore")
    for text in [f.text for f in store.facts()] + [k.text for k in store.knowledge()] + [k.told for k in store.knowledge()]:
        assert not memory.re.search(r"\b(?:he|his|him)\b", text, memory.re.I), text


# --------------------------------------------------------------------------------------------- "What do you know about me?"
@pytest.mark.parametrize("text, kinds", [
    ("What do you know about me?", knows.KINDS), ("tell me about myself", knows.KINDS), ("how well do you know me", knows.KINDS), ("what have you learned about me", knows.KINDS),
    ("What do I like?", ("like", "about")), ("what am i into", ("like", "about")), ("What don't I like?", ("dislike",)), ("what do i hate", ("dislike",)),
    ("Who's in my life?", ("person", "pet")), ("What are my goals?", ("goal",)), ("what do i want to learn", ("goal",)),
    ("What do I like on my pizza?", None), ("What do I like to drink in the morning?", None), ("What do they know about me?", None),
    ("What does my boss like?", None), ("What do you like?", None), ("I like it", None)])
def test_a_question_about_themself_asks_for_kinds(text, kinds):
    assert knows.asked_of_me(text) == kinds


def test_asked_what_she_knows_she_gets_it_by_kind_and_nothing_else(store):
    say(store, "I love jazz", "I hate mushrooms", "I'm learning the cello", "My sister Nell is a nurse", "I work at a bakery", "the bus was late")
    block = store.recall("What do you know about me?").block()
    for line in ("What they like: They love jazz.", "What they don't like: They hate mushrooms.", "Nell is their sister.", knows.TELL_ALL):
        assert line in block
    assert "bus" not in block and "You love" not in block  # in her notes "you" is she
    likes = store.recall("What do I like?").block()
    assert "jazz" in likes and "mushrooms" not in likes and "Nell" not in likes


def test_when_she_knows_little_she_is_told_to_say_so(store):
    assert store.recall("What do I like?").check == knows.TELL_NONE.format(what="what they like")
    say(store, "I love jazz")
    assert store.recall("What do you know about me?").check == knows.TELL_FEW


def test_a_plan_whose_day_has_gone_is_left_out(store):
    say(store, "I'm flying to Lisbon on Friday", at=START - 20 * DAY)
    say(store, "I'm seeing the dentist on Monday", at=START - DAY)
    block = store.recall("What do you know about me?").block()
    assert "Lisbon" not in block and "dentist" in block


def test_her_answer_has_one_of_each_kind_before_a_second_of_any_and_keeps_to_its_room():
    rows = [knows.Known("like", f"You love thing number {i}.", None, f"k{i}", START - i, told=f"They love thing number {i}.") for i in range(60)]
    rows.append(knows.Known("home", "You live in Dunmore.", None, "h", START - 900, told="They live in Dunmore."))
    lines, _tell, keys = knows.profile(rows, knows.KINDS, TODAY, 100)
    assert "h" in keys and "k0" in keys and "k59" not in keys and sum(memory.tokens(x) for x in lines) <= 110


def test_their_partner_comes_first_of_the_people():
    rows = [knows.Known("person", "Noor is your partner.", "Noor", "a", 1.0, told="Noor is their partner."),
            knows.Known("person", "Sal is your friend.", "Sal", "b", 9.0, told="Sal is their friend.")]
    assert knows.profile(rows, ("person",), TODAY)[0] == ["Their people: Noor is their partner. Sal is their friend."]


# --------------------------------------------------------------------------------------------- a memory from before
@pytest.mark.parametrize("old, new", [
    ("He lives in Leeds (he moved there).", "They live in Leeds (they moved there)."),
    ("He said he lives in or comes from the UK.", "They said they live in or come from the UK."),
    ("Maya is his sister.", "Maya is their sister."), ("He doesn't like rain.", "They don't like rain."), ("He watches birds.", "They watch birds."),
    ("He always worries.", "They always worry."), ("He's into jazz.", "They're into jazz."), ('He said: "He is his own man."', 'They said: "He is his own man."'),
    ("Nora has a baby.", "Nora has a baby."), ("He has a dog.", "They have a dog.")])
def test_a_line_from_before_loses_the_he_she_guessed(old, new):
    assert they_line(old) == new


def test_a_memory_from_before_keeps_what_was_told_and_drops_the_rest_once(tmp_path):
    path = tmp_path / "m.sqlite3"
    MemoryStore(path, clock=lambda: START).close()
    db = sqlite3.connect(path)
    db.execute("DELETE FROM meta WHERE name = 'told'")
    turns = [("q", "What do puppies eat?"), ("o", "I went to the lake with Osk")]
    for turn, said in turns:
        db.execute("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (?, ?, 'talk', ?, '', '')", (turn, START, said))
    for key, kind, text, turn, sure in [
            ("life:1", "said", "What do puppies eat", "q", "confirmed"), ("life:2", "said", "He lives in Leeds, my brother. Tell me a joke.", "o", "confirmed"),
            ("learned:1", "learned", "He likes puppies.", "q", "suspected"), ("learned:2", "learned", "He likes puppies a lot.", "q", "confirmed"),
            ("learned:3", "learned", "He went to the lake.", "o", "suspected"), ("person:maya", "person", "Maya is his sister.", None, "confirmed")]:
        db.execute("INSERT INTO facts (key, kind, text, at, turn_id, sure) VALUES (?, ?, ?, ?, ?, ?)", (key, kind, text, START, turn, sure))
    db.commit()
    db.close()
    for _ in range(2):
        store = MemoryStore(path, clock=lambda: START)
        assert {f.key: f.text for f in store.facts()} == {
            "life:2": "He lives in Leeds, my brother.", "learned:3": "They went to the lake.",
            "person:maya": "Maya is their sister."}
        store.close()


def test_a_thing_told_is_kept_though_its_last_words_or_first_word_look_like_small_talk():
    """"I'm meant to sing" is no "I said jazz", wherever it stands; and what they can't abide outlasts the moment."""
    for told in ("Our Tamsin gets wed on the 9th of October, I'm meant to sing",
                 "somebody left kippers in the staff fridge and I can't stand them"):
        assert memory.told_in(told) == [told]
        assert memory.chunks_from(told) == [told]
    assert memory.told_in("I said jazz") == []
    assert memory.chunks_from("somebody left kippers in the staff fridge") == []


@pytest.mark.parametrize("first, then, kind, gone", [
    ("I love jazz.", "I've gone off jazz.", "dislike", "You love jazz."),
    ("I love jazz.", "I don't like jazz any more.", "dislike", "You love jazz."),
    ("I love jazz.", "Actually I hate jazz now.", "dislike", "You love jazz."),
    ("I love tea.", "I used to like tea, now I can't stand it.", "dislike", "You love tea."),
    ("I'm really into pottery.", "Gone off pottery lately.", "dislike", "You're really into pottery."),
    ("I hate kale.", "I used to hate kale but I like it these days.", "like", "You hate kale."),
    ("I hate olives.", "I tried olives again and I actually like them now.", "like", "You hate olives."),
])
def test_a_taste_that_turned_is_known_the_new_way_only(tmp_path, first, then, kind, gone):
    s = MemoryStore(tmp_path / "a.sqlite3", clock=lambda: 1.8e9 + 2e6)
    s.learn_from(first, at=1.8e9)
    assert [k.text for k in s.knowledge()] == [gone]
    s.learn_from(then, at=1.8e9 + 9e5)
    known = [(k.kind, k.text) for k in s.knowledge()]
    assert [k for k, _text in known] == [kind] and gone not in [text for _k, text in known]
    s.close()


@pytest.mark.parametrize("said", ["I went off to the jazz club last night.", "Wren's gone off jazz.", "If I'd gone off jazz I'd say.",
                                  "I don't like the new jazz bar any more.", "The jazz club's gone off a bit.", "I still love jazz now."])
def test_a_taste_that_did_not_turn_stands(tmp_path, said):
    s = MemoryStore(tmp_path / "a.sqlite3", clock=lambda: 1.8e9 + 2e6)
    s.learn_from("I love jazz.", at=1.8e9)
    s.learn_from(said, at=1.8e9 + 9e5)
    assert ("like", "You love jazz.") in [(k.kind, k.text) for k in s.knowledge()]
    s.close()


# --------------------------------------------------------------------------------------- as people really type and say it
@pytest.mark.parametrize("text, kind, line", [
    ("im 58, live on my own in Tolbrook", "home", "You live on your own in Tolbrook."),
    ("I work at a garden centre but I want to be a vet", "goal", "You want to be a vet."),
    ("they put me on nights again", "work", "They put you on nights again."),
    ("cant see the appeal of golf", "dislike", "You can't see the appeal of golf."),
    ("ramen all the way for me", "like", "Ramen all the way for you."),
    ("Crowds are exhausting", "dislike", "Crowds are exhausting."),
    ("what i cant stick is jazz", "dislike", "What you can't stick is jazz."),
    ("Do you know, I have never cared for pickles but I love soup", "like", None),
    ("I've been off the drink six months", "about", "You've been off the drink six months."),
    ("the cats called Duchess", "pet", "The cat's called Duchess."),
    ("I'm an only child", "about", "You're an only child."),
])
def test_what_people_leave_out_and_run_together_is_read(text, kind, line):
    assert any(k == kind and (line is None or t == line) for k, t in of(text)), of(text)


def test_names_said_after_a_relation_are_theirs(store):
    say(store, "My son isn't speaking to me. Hamish.")
    assert ("person", "Hamish is your son.") in known(store)


def test_where_a_husband_is_from_is_not_his_name(store):
    say(store, "My husband is Portuguese")
    assert not any("Portuguese is" in f.text for f in store.facts()) and ("person", "Your husband is Portuguese.") in known(store)


def test_a_word_beside_a_name_is_not_what_they_are_to_them():
    lines = [t for _, t in of("got my own chair at Curl Up") + of("I'm on my fourth Mallow this month")]
    assert not any(" is your at" in t or " is your fourth" in t for t in lines)


def test_one_long_breath_is_kept_whole():
    said = "I started at the bakery when I was sixteen and I never left and my sister Nell runs the shop now and " \
           "I do the early bake and we fight about the radio every single morning because she wants the news and I want music on"
    parts = chunks_from(said)
    assert len(parts) > 1 and all(len(p) <= 200 for p in parts) and " ".join(parts).split() == said.split()


# ------------------------------------------------------------------------------------------------ what no rule reads
SORTED = [("home", "Second floor flat, no lift."), ("about", "You've been married to your Alan 40 years.")]


@pytest.mark.parametrize("kind, line", SORTED)
def test_a_line_no_rule_reads_is_sorted_by_its_words(kind, line):
    assert knows._shape(line) == "" and knows._by_words(line) == kind


def test_with_no_word_list_nothing_is_sorted(monkeypatch, tmp_path):
    monkeypatch.setattr(knows, "_SORTER_FILE", tmp_path / "none.txt")
    knows._sorter.cache_clear(), knows.sorted_kind.cache_clear()
    try:
        assert [knows._by_words(line) for _, line in SORTED] == ["", ""]
    finally:
        monkeypatch.undo()
        knows._sorter.cache_clear(), knows.sorted_kind.cache_clear()


@pytest.mark.parametrize("line, sorted_as", [
    ("Jory drives a lorry for a dairy.", "work"), ("Works nights at the hospital.", "work"), ("He works nights at the hospital.", "person")])
def test_another_persons_thing_is_never_sorted_as_theirs(line, sorted_as):
    assert knows.sorted_kind(line)[0] == sorted_as and knows._by_words(line) in ("", "person")


@pytest.mark.parametrize("line", ["You'd love a coffee.", "You would adore a week of sunshine.", "You like it.", "No regrets.", "No offence.", "You went bowling last night.", "You bloody love it."])
def test_the_words_alone_give_them_no_liking_they_did_not_say(line):
    assert knows._by_words(line) not in ("like", "dislike")
    assert not any(k in ("like", "dislike") for k, _ in of(line.replace("You'd", "I'd").replace("You", "I")))


@pytest.mark.parametrize("line, sorted_as", [
    ("You're expecting!", "about"),                                    # three words or fewer
    ("Bramble hates heights too.", "dislike"),                         # a taste, half sure: the pet's
    ("You get awful nerves talking to groups.", "dislike"),            # half sure: not one they said
    ("You coach the under 9s football on sundays, only cos no one else would.", "like"),
    ("Back on normal milk now, oat gives you a belly ache.", "dislike")])  # hardly sure
def test_a_line_its_words_are_not_sure_of_is_not_sorted(line, sorted_as):
    kind, sure = knows.sorted_kind(line)
    assert kind == sorted_as and sure > 0.25 and knows._by_words(line) == ""


def test_a_line_of_another_kind_its_words_are_not_sure_of_is_not_sorted():
    kind, sure = knows.sorted_kind("You are studying for your C1 german exam it is on 6 february.")
    assert kind == "plan" and 0.2 < sure < knows._SURE and knows._by_words("You are studying for your C1 german exam it is on 6 february.") == ""


def test_the_word_list_is_the_one_its_lines_make():
    """tools/kind_words.tsv and Resources/kind_words.txt go together, and every kind in it is one she has."""
    kinds, start, weights = knows._sorter()
    assert kinds == ("none", *knows.KINDS) and len(start) == len(kinds)
    assert len(weights) > 5000 and all(len(w) == len(kinds) for w in weights.values())


# --------------------------------------------------------------------------------------------- her answer, word for word
ALL = "What do you know about me?"


def test_what_she_says_of_them_is_only_what_they_told_her(store):
    say(store, "I love rowing", "My mate Callum is moving out", "I drive a bus for work", "I love jazz", "I'm learning Portuguese")
    answer = store.recall(ALL).say
    assert answer[0] in knows._OPENERS and len(answer) == 2
    assert answer[1] == "Your mate Callum is moving out. You drive a bus for work. You love jazz and rowing. You're learning Portuguese."
    assert store.recall("What do I like?").say == ("You love jazz and rowing.",)


def test_when_she_knows_little_she_says_so_and_asks_one_thing(store):
    assert store.recall(ALL).say == (knows._SAY_NONE[""],)
    say(store, "I love rowing")
    assert store.recall(ALL).say == ("You love rowing.", "That's what I've got so far. Who's important to you?")
    assert store.recall("What don't I like?").say == (knows._SAY_NONE["dislike"],)


def test_what_comes_up_beside_the_question_is_never_made_into_a_liking(store):
    """The real mind said "You like manga" here: only a dentist appointment had come up."""
    say(store, "I've got a dentist appointment on Monday at 3", "My sister Maya is visiting on Friday")
    found = store.recall("What do I like?")
    assert found.say == (knows._SAY_NONE["like"],)


def test_someone_they_never_told_her_of_is_not_guessed(store):
    say(store, "My sister Wren is a baker")
    assert store.recall("What do you know about my brother?").say == knows.say_no_one("brother")
    assert store.recall("What do you know about my sister?").say == ()
    store.add_turn("t9", "my bro is a pain sometimes", "Ha.", "Ha.")  # said, never made a fact: she doesn't say they never did
    assert store.recall("What do you know about my brother?").say == ()


def test_the_question_asked_before_is_no_word_on_him(store):
    store.add_turn("t9", "What do you know about my brother?", "Nothing yet.", "Nothing yet.")
    assert store.recall("What do you know about my brother?").say == knows.say_no_one("brother")


@pytest.mark.parametrize("text", ["I had a horrible day. What do you know about me?", "What do you know about me? And what's the time?",
                                  "What do you know about jazz?", "Hi there"])
def test_with_anything_beside_it_her_mind_answers(store, text):
    say(store, "I love rowing")
    assert store.recall(text).say == ()


def test_never_on_a_turn_in_care(store):
    say(store, "I love rowing")
    assert store.recall(ALL, calm=False).say == ()


def test_a_long_line_is_left_for_them_to_ask_about(store):
    long = "My sister Nell is a nurse at the big hospital over the river where they do all the hearts and the lungs and the knees"
    say(store, "I love rowing", long)
    answer = " ".join(store.recall(ALL).say)
    assert "lungs" not in answer and knows._MORE in answer and "so far" not in answer


def test_their_name_comes_first(store):
    say(store, "My name is Sam", "I'm allergic to nuts")
    assert store.recall("Who am I?").say[0] == "Your name is Sam. You're allergic to nuts."


def test_what_they_said_a_moment_ago_is_known_before_it_is_learned(store):
    """Their words wait for the crisis screen's verdict before they are learned: she is not to say they never told her."""
    store.add_turn("t1", "I love rowing", "Oh!", "Oh!")
    assert store.recall("What do I like?").say == ("You love rowing.",) and store.facts() == []
    store.add_turn("t2", "I've gone off rowing", "Oh.", "Oh.")
    assert store.recall("What do I like?").say == ()  # it changes what a fact would say: her mind answers


def test_what_was_just_said_on_a_flagged_turn_is_not_read_back(store):
    store.add_turn("t1", "I love rowing", "Oh!", "Oh!")
    store.flag_turn("t1", turn_only=True)
    assert store.recall(ALL).say == ()


# ---------------------------------------------------------------- a talk about one alarm (the person's, build 51; by shape, made up)
ALARM_TALKS = [
    ["can you set an alarm for 7", "why did you set it for 7 pm", "I said seven in the morning", "did you change it?",
     "why do you always get it wrong", "just wake me up at 7 tomorrow", "that's not what I asked for"],
    ["Set me an alarm for half six.", "Do you hate alarms or something?", "You never listen to me.", "Is there a way to have two alarms?",
     "No, cancel that one and make a new one", "you didn't do what I asked", "I need you to be smarter"],
    ["you got my alarm wrong again", "I don't like how you answer", "I hate when you do that", "I'm sick of repeating myself",
     "I hate this one", "I'm tired of your excuses", "I'd be lost without you", "because yesterday you told me the opposite"],
    ["play the playlist I made", "how many have I got", "the one called Sunday", "from now on ask me first", "nothing after ten, ever",
     "move it to the 12th", "add milk to my list", "and bin bags", "the alarm didn't go off", "I can't see it anywhere"],
]


@pytest.mark.parametrize("talk", ALARM_TALKS)
def test_a_talk_about_what_she_does_leaves_nothing_learned(tmp_path, talk):
    """Questions, orders and complaints about her, and what she answered: none of it is a fact of theirs."""
    s = MemoryStore(tmp_path / "a.sqlite3", clock=lambda: START)
    for i, said in enumerate(talk):
        reply = "You always set your alarms at night, and you hate mornings."
        s.add_turn(f"t{i}", said, reply, reply, at=START + 60 * i)
        s.learn_from(said, at=START + 60 * i, turn_id=f"t{i}")
    assert s.facts() == [] and s.knowledge() == []


@pytest.mark.parametrize("said, known", [
    ("set an alarm for 6, I start work early on Mondays", "You start work early on Mondays."),
    ("I always set two alarms", "You always set two alarms."),
    ("I'm coeliac so check the cereal", "You're coeliac."),
    ("You know my cat Pretzel? He ate a sock", "Your cat Pretzel."),
    ("I hate it when my neighbour drills at night", "You hate it when your neighbour drills at night."),
    ("I play the cello every Sunday", "You play the cello every Sunday."),
])
def test_what_is_told_beside_an_order_is_still_kept(tmp_path, said, known):
    s = MemoryStore(tmp_path / "a.sqlite3", clock=lambda: START)
    s.learn_from("set an alarm for 6", at=START - 60)
    s.learn_from(said, at=START)
    assert known in [k.text for k in s.knowledge()]


@pytest.mark.parametrize("said", [
    "went in to clear my stuff out for the refit and they've given me a new locker, so before I forget the code on mine is 4471, and typical me I wrote it on my hand",
    "my birthday's the 17th of november, I say this early so there's no excuse about cake", "there's a drip somewhere and I can't find it",
    "Book club meets on the 12th.", "half marathon", "couch to 5k", "off to pottery", "My weekends are so boring.", "Read 40 pages", "Read the paper every morning",
    "note that the dentist moved my appointment to the 22nd", "My sister's friend was so rude to me today.", "Night. Too much cake at the pool."])
def test_what_only_looks_like_an_order_is_kept_whole(said):
    assert " ".join(memory.told_in(said)).endswith(said.removeprefix("Night. "))


@pytest.mark.parametrize("said", ["alarm for 7", "undo", "it still says pm", "the timer never went off", "Cancel that one and make a new one",
                                  "I hate this one", "I prefer that voice"])
def test_what_she_does_is_not_told(said):
    assert memory.untold(said) and memory.told_in(said) == []


@pytest.mark.parametrize("line, kind", [
    ("Mr Okafor gives us like 3 worksheets a night", ""), ("I don't have any brothers or sisters", "about"), ("Its Thursday not Friday", ""), ("7am tomorrow", "")])
def test_the_kind_of_a_line_that_says_little(line, kind):
    f = memory.Fact("life:1", "said", line, START, None, None)
    known = [k.kind for k in knows.knowledge([f], lambda _at: memory.date(2026, 12, 1))]
    assert known == ([kind] if kind else [])


def test_a_day_put_right_after_an_order_still_moves_what_was_told(tmp_path):
    s = MemoryStore(tmp_path / "a.sqlite3", clock=lambda: START)
    for i, said in enumerate(["The bike is booked in for a service on Thursday.", "remind me about it", "No wait, Tuesday, not Thursday."]):
        s.add_turn(f"t{i}", said, "Mm.", "Mm.", at=START + 60 * i)
        s.learn_from(said, at=START + 60 * i, turn_id=f"t{i}")
    assert [memory.date.fromisoformat(f.event_on).strftime("%A") for f in s.facts() if f.event_on] == ["Tuesday"]


def test_a_memory_from_before_loses_what_was_never_told(tmp_path):
    """What build 51 could hold: a habit from her own reply, said twice and so "confirmed"; a dislike from a question; a
    complaint kept as a dislike. One they put right by hand (no turn) stays."""
    path = tmp_path / "m.sqlite3"
    MemoryStore(path, clock=lambda: START).close()
    db = sqlite3.connect(path)
    db.execute("UPDATE meta SET value = '1' WHERE name = 'told'")
    for turn, said in [("a", "set an alarm for 6, I start work early"), ("b", "why do you hate alarms"), ("c", "I love jazz")]:
        db.execute("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (?, ?, 'talk', ?, '', '')", (turn, START, said))
    for key, kind, text, turn, sure in [
            ("learned:1", "learned", "He sets his alarms in the evening.", "a", "confirmed"), ("learned:2", "learned", "He has a lasting dislike of alarms.", "b", "suspected"),
            ("learned:3", "learned", "He loves jazz.", "c", "suspected"), ("learned:4", "learned", "He likes boats.", "gone", "confirmed"),
            ("learned:5", "learned", "They are left handed.", None, "confirmed"), ("learned:6", "learned", "He likes trains.", None, "suspected"), ("likes:x", "said", 'They said: "I hate when you do that"', "b", "confirmed"),
            ("likes:y", "said", 'They said: "I love jazz"', "c", "confirmed")]:
        db.execute("INSERT INTO facts (key, kind, text, at, turn_id, sure) VALUES (?, ?, ?, ?, ?, ?)", (key, kind, text, START, turn, sure))
    db.commit()
    db.close()
    store = MemoryStore(path, clock=lambda: START)
    assert {f.key: f.text for f in store.facts()} == {"learned:3": "They love jazz.", "learned:5": "They are left handed.",
                                                      "likes:y": 'They said: "I love jazz"'}
    store.close()
