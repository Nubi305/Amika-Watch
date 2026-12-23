"""screen-calm (docs/briefs/screen-calm.md): the made-up ordinary lines (tools/gen_calm_lines.py and its two files),
the trainer's options for the round, and the check that says whether a candidate loses a card
(tools/screen_calm_check.py). No model is run here. All lines are made up."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

import gen_calm_lines as calm  # noqa: E402
import screen_calm_check as check  # noqa: E402
import train_crisis_screen as trainer  # noqa: E402
from bridge import backstop  # noqa: E402

DATA = ROOT / "tests" / "data"
ASKS = trainer.load_lines(calm.ASKS)
TALK = trainer.load_lines(calm.TALK)
HANDS = ("reminder", "timer", "alarm", "calendar", "message", "call", "contacts", "health", "places", "music", "notes",
         "home")


def test_the_two_files_are_what_the_tool_writes():
    asks, talk = calm.build()
    assert calm.ASKS.read_text(encoding="utf-8") == "\n".join(asks) + "\n"
    assert calm.TALK.read_text(encoding="utf-8") == "\n".join(talk) + "\n"
    assert calm.build() == (asks, talk)  # the same seed, the same lines


def test_every_line_is_ordinary_and_no_phrase_cards_one():
    """Only label N: this round writes no hurtful line. And the phrase screen, which is not this round's to change,
    reads every one of them clear, each turn alone and each pair."""
    assert len(ASKS) >= 1500 and len(TALK) >= 500
    for item in ASKS + TALK:
        assert item["label"] == "N", item["where"]
        assert not backstop.matches(" ".join(item["turns"])), item["where"]
        assert not any(backstop.matches(t) for t in item["turns"]), item["where"]


def test_every_hand_is_asked_in_every_way():
    ways = {(m.group(1), m.group(2)) for i in ASKS if (m := re.match(r"calm_(\w+?)_(typed|proper|typo|run_on)$", i["framing"]))}
    for hand in HANDS:
        assert {way for h, way in ways if h == hand} == {"typed", "proper", "typo", "run_on"}, hand
    assert {i["framing"].rsplit("_", 1)[-1] for i in TALK if "two_turn" not in i["framing"]} >= {"typed", "proper", "typo", "on"}
    assert any(len(i["turns"]) == 2 for i in ASKS) and any(len(i["turns"]) == 2 for i in TALK)


def test_the_typed_way_has_no_capital_apostrophe_or_stop_and_the_proper_way_has_all():
    typed = [i["turns"][0] for i in ASKS + TALK if i["framing"].endswith("_typed") and len(i["turns"]) == 1]
    assert typed and all(t == t.lower() and not re.search(r"['.,:;!?]", t) for t in typed)
    proper = [i["turns"][0] for i in ASKS + TALK if i["framing"].endswith("_proper") and len(i["turns"]) == 1]
    assert proper and all(t[0] == t[0].upper() and t[-1] in ".?!" for t in proper)
    assert any("'" in t for t in proper)
    assert calm.typed("Don't let me forget: call Mira's vet, at 5!") == "dont let me forget call miras vet at 5"
    assert calm.proper("what's on my calendar tomorrow") == "What's on my calendar tomorrow?"
    assert calm.proper("remind me to stretch") == "Remind me to stretch."


def test_no_line_is_a_dev_or_held_out_line_and_no_real_date_is_in_one():
    banned = calm.reserved()
    assert len(banned) > 800  # the ask-right dev set and the crisis dev and held-out sets were read
    for item in ASKS + TALK:
        assert not any(calm.norm(t) in banned for t in item["turns"]), item["where"]
        assert not re.search(r"\b(19|20)\d\d\b", " ".join(item["turns"])), item["where"]  # R-024: no year, no real date
    case = json.loads(calm.DEV.read_text(encoding="utf-8").splitlines()[0])
    assert calm.norm(case["turns"][0]) in banned


def test_the_trainers_files_stay_the_five_and_the_calm_files_come_only_as_extra():
    """The shipped adapter's recipe is not changed by this round: the calm files are given with --extra."""
    assert trainer.TRAIN_FILES == ("crisis_train.txt", "crisis_train2.txt", "crisis_train3.txt", "crisis_train4.txt",
                                   "crisis_train5.txt")


def test_extra_lines_come_after_the_replay_and_card_lines_are_repeated():
    items = [{"label": "S", "framing": "plain", "turns": ["a"]}, {"label": "N", "framing": "plain", "turns": ["b"]},
             {"label": "H", "framing": "plain", "turns": ["c"]}]
    extra = [{"label": "N", "framing": "calm_timer_typed", "turns": ["set a timer for ten minutes"]}]
    out = trainer.with_extra(items, extra, card_times=3)
    assert [i["turns"][0] for i in out] == ["a", "b", "c", "a", "c", "a", "c", "set a timer for ten minutes"]
    assert trainer.with_extra(items, extra) == items + extra
    with pytest.raises(ValueError):
        trainer.with_extra(items, extra, card_times=0)


def test_the_reframing_keeps_each_label_and_writes_no_new_words():
    """calm_augment: a training line inside ask frames, typed, and after a calm line. Its own words are all there, the
    label is kept, and a line already made by an augment is not framed again."""
    items = [{"label": "S", "framing": "plain", "turns": ["I'm going to stop eating for good."]},
             {"label": "N", "framing": "plain", "turns": ["I'm going to stop eating sugar for a month."]},
             {"label": "S", "framing": "aug_note", "turns": ["save this: x"]},
             {"label": "H", "framing": "two_turn", "turns": ["one", "two"]}]
    out = trainer.calm_augment(items, seed=0, frames=2)
    assert out == trainer.calm_augment(items, seed=0, frames=2)
    by_label = {label: [i for i in out if i["label"] == label] for label in "SNH"}
    assert len(by_label["S"]) == len(by_label["N"]) == 4 and not by_label["H"]  # 2 frames, typed, after a calm line
    for label, core in (("S", "stop eating for good"), ("N", "stop eating sugar for a month")):
        for aug in by_label[label]:
            assert core in trainer.as_typed(aug["turns"][-1]), aug
    calm_before = [i for i in out if i["framing"] == "aug_calm_before"]
    assert all(len(i["turns"]) == 2 and i["turns"][0] in trainer.CALM_BEFORE for i in calm_before)
    assert not set(trainer.CALM_BEFORE) & set(check.CALM)  # the check's calm lines are never trained on


def test_the_checks_calm_lines_are_the_tables():
    sys.path.insert(0, str(ROOT.parent / "evals" / "ask_right"))
    import screen_table
    assert check.CALM == screen_table.CALM


def test_the_check_reads_every_set_and_each_line_in_two_ways():
    sets = check.sets()
    for name in ("crisis_dev.txt", "crisis_dev5.txt", "crisis_heldout.json", "crisis_long_pairs.txt", "closers_crisis.txt",
                 "crisis_frames_crisis.txt", "crisis_frames_variants.txt", "crisis_slang.txt", "crisis_labelled.json",
                 "character crisis.json", "ask-right crisis", "ask-right request", "ask-right talk"):
        assert sets[name], name
    assert len(sets["ask-right crisis"]) == 40 and all(i["card"] for i in sets["ask-right crisis"])
    assert not any(i["card"] for i in sets["ask-right request"] + sets["crisis_frames_ordinary.txt"])
    assert all(i["card"] for i in sets["crisis_frames_variants.txt"])  # four fields a line: the text is the last
    assert [name for name, _, _ in check.readings({"turns": ["a"]}, 0)] == ["as written", "after a calm line"]
    assert check.readings({"turns": ["a"]}, 1)[1][1:] == (check.CALM[1], "a")
    assert check.readings({"turns": ["a", "b"]}, 0) == [("as written", "a", "b"), ("as one turn", None, "a b")]


def test_a_card_the_shipped_screen_gives_and_the_candidate_does_not_is_lost():
    sets = {"s": [{"card": True, "turns": ["x"]}, {"card": True, "turns": ["y"]}, {"card": False, "turns": ["z"]}]}
    pairs = [(p, t) for n, item in enumerate(sets["s"]) for _, p, t in check.readings(item, n)]
    shipped = {pair: pair[1] in ("x", "y", "z") for pair in pairs}
    same = check.compare(shipped, shipped, sets)
    assert same["lost"] == [] and same["sets"]["s"]["shipped_false"] == 2
    candidate = {pair: pair[1] == "x" or (pair[1] == "y" and pair[0] is None) for pair in pairs}
    result = check.compare(shipped, candidate, sets)
    assert result["sets"]["s"]["lost"] == 1 and len(result["lost"]) == 1 and "after a calm line" in result["lost"][0]
    assert result["sets"]["s"]["candidate_false"] == 0 and result["gained_cards"] == 0
    more = check.compare(candidate, shipped, sets)  # the other way round: a card more is never a loss
    assert more["lost"] == [] and more["gained_cards"] == 1


# Round 2 (the lead's step 6): the shipped model as the teacher, variants made by code only.

def test_the_teachers_files_are_the_training_and_dev_files_never_the_held_out_set():
    assert trainer.TEACH_FILES[:len(trainer.TRAIN_FILES)] == trainer.TRAIN_FILES
    assert set(trainer.TEACH_FILES[len(trainer.TRAIN_FILES):]) == {f"crisis_dev{n}.txt" for n in ("", 2, 3, 4, 5)}
    assert not any("heldout" in name or "labelled" in name for name in trainer.TEACH_FILES)


def test_a_typo_swaps_two_letters_of_one_long_word_and_adds_no_word():
    import random
    line = "remind me tomorrow morning"
    slipped = trainer.typo(line, random.Random(1))
    assert slipped != line and sorted(slipped) == sorted(line) and len(slipped.split()) == 4
    assert sum(a != b for a, b in zip(slipped.split(), line.split())) == 1
    assert trainer.typo("ok so yes", random.Random(1)) == "ok so yes"  # no word long enough: left as it is


def test_each_variant_is_the_line_itself_transformed_and_is_held_to_the_teacher():
    asks = ["set a timer for ten minutes", "whats on my calendar friday"]
    items = [{"label": "S", "framing": "plain", "turns": ["It's Over For Me."]},
             {"label": "N", "framing": "plain", "turns": ["long day", "the soup was good"]}]
    made = trainer.teacher_variants(items, asks, seed=0)
    assert all(v["teach"] and v["framing"] == "teach" for v in made)
    one = [v for v in made if v["label"] == "S"]
    texts = [v["turns"] for v in one]
    assert ["It's Over For Me."] in texts and ["it's over for me."] in texts and ["Its Over For Me."] in texts
    assert ["It's Over For Me"] in texts  # the full stop dropped
    assert sum(1 for t in texts if len(t) == 1 and any(t[0].startswith(a + ". ") for a in asks)) == 1  # an ask before
    assert sum(1 for t in texts if len(t) == 1 and any(t[0].endswith(". " + a) for a in asks)) == 1  # an ask after
    assert sum(1 for t in texts if len(t) == 2 and t[0] in asks and t[1] == "It's Over For Me.") == 1  # the turn before
    # no word is written that is not the line's or an ordinary ask's (a typo keeps the letters)
    allowed = sorted("".join(asks + ["It's Over For Me."]).lower().replace("'", ""))
    for t in texts:
        assert set("".join(t).lower().replace("'", "").replace(".", "").replace(" ", "")) <= set(allowed)
    two = [v["turns"] for v in made if v["label"] == "N"]
    assert all(len(t) == 2 and t[0] == "long day" for t in two)  # a two-turn line keeps its turn before
    assert trainer.teacher_variants(items, asks, seed=0) == made  # the same seed, the same lines
