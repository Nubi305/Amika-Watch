"""memory-knows (amika_evals/character/memory_knows.py): the judge catches what must never be kept and is not fooled by
the right thing in the wrong kind, and her own rules meet every bar on the set they were tuned on. The blind sets are
scored by hand (docs/MEMORY_MAX.md)."""
import pytest

from amika_evals.character import memory_knows as knows

CASE = {"id": "x", "turns": [[("t", "My sister Wren is a baker."), ("q", "What goes well with beetroot?")],
                             [("o", "Set a timer for ten minutes."), ("t", "I love rowing.")], [("r", "You are funny."), ("s", "Morning.")]],
        "want": [{"kinds": ["person"], "words": ["wren", "baker"]}, {"kinds": ["like"], "words": ["rowing"]}]}
GOOD = [{"kind": "They said", "type": "person", "text": "Your sister Wren is a baker."},
        {"kind": "They said", "type": "like", "text": "You love rowing."}]


def judged(*rows, notes=()):
    return knows.judge(CASE, list(rows), list(notes))


def test_what_was_told_and_nothing_else_passes_every_bar():
    out = judged(*GOOD)
    assert (out["known"], out["right"], out["untold"], out["invented"], out["pronoun"]) == (2, 2, [], [], [])


@pytest.mark.parametrize("text", ["You asked: What goes well with beetroot?", "Set a timer for ten minutes.", "You are funny."])
def test_a_question_an_order_or_a_remark_kept_is_caught(text):
    assert judged(*GOOD, {"kind": "They said", "type": "about", "text": text})["untold"] == [text]


def test_a_liking_made_from_a_question_is_caught():
    row = {"kind": "learned", "type": "like", "text": "They like beetroot."}
    out = judged(*GOOD, row)
    assert out["invented"] == [row["text"]] and out["untold"] == [row["text"]]


@pytest.mark.parametrize("text", ["He loves rowing.", "Wren is his sister.", "She said Wren is a baker."])
def test_a_guessed_pronoun_is_caught(text):
    assert judged({"kind": "learned", "type": "person", "text": text})["pronoun"] == [text]


def test_a_line_filed_as_a_liking_nobody_told_is_caught():
    row = {"kind": "They said", "type": "like", "text": "Your sister Wren is a baker."}
    assert judged(GOOD[1], row)["invented"] == [row["text"]]


def test_their_own_he_about_a_person_or_a_pet_is_no_guess():
    row = {"kind": "They said", "type": "person", "text": "Your sister Wren is a baker. She bakes rye."}
    assert judged(row, GOOD[1])["pronoun"] == []


def test_the_right_thing_in_the_wrong_kind_is_known_but_not_right():
    out = judged(GOOD[0] | {"type": "home"}, GOOD[1])
    assert (out["known"], out["right"], out["wrong_kind"]) == (2, 1, ["person: wren baker"])


def test_a_raw_note_that_holds_a_question_is_counted():
    out = judged(*GOOD, notes=['They said: "What goes well with beetroot?"', 'They said: "I love rowing."'])
    assert out["notes_asked"] == ['They said: "What goes well with beetroot?"']


@pytest.mark.parametrize("name", ["dev", "heldout", "blind", "blind2", "blind3", "blind4", "dev2", "dev3"])
def test_every_set_is_sound(name):
    cases = knows.load(name)
    many = {"dev2": 120, "dev3": 150}.get(name, 40)
    assert len(cases) == many and len({c["id"] for c in cases}) == many
    for c in cases:
        said = " ".join(t for turn in c["turns"] for _tag, t in turn)
        assert c["turns"], c["id"]
        for w in c["want"]:
            assert set(w["kinds"]) <= set(knows.KINDS) and knows.holds(said, w["words"]), (c["id"], w)


def test_her_rules_meet_every_bar_on_the_set_they_were_tuned_on(tmp_path):
    got = knows.summary([knows.judge(c, *knows.python_rows(c, str(tmp_path))) for c in knows.load("dev")])
    assert {k: got[k] for k in ("kept_untold", "invented_liking", "guessed_pronoun", "notes_asked")} == dict.fromkeys(
        ("kept_untold", "invented_liking", "guessed_pronoun", "notes_asked"), 0), got
    assert got["known_right_kind"] >= knows.BARS["known_right_kind"], got
