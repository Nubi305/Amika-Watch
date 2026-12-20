"""bridge/home_ask.py: home asks as the Python port reads them (docs/briefs/smart-home.md item 1). AmikaCore's
HomeAskTests holds the Swift port to the same patterns, word lists and answers (tools/gen_home_vectors.py). Every
sentence, home and device is made up (D-009)."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import pytest

from bridge import agent_gate, home_ask

ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize("text,kind,target,value,unit", [
    ("is the front door locked?", "read_locks", "front door", None, None),
    ("Are the doors locked", "read_locks", None, None, None),
    ("what\u2019s the temperature inside?", "read_temperature", None, None, None),
    ("which lights are on?", "read_lights", None, None, None),
    ("turn off the kitchen light", "power_off", "kitchen light", None, None),
    ("Turn the lights off in the kitchen", "power_off", "kitchen lights", None, None),
    ("dim the desk lamp to 30%", "brightness", "desk lamp", 30, "percent"),
    ("set it to 70", "thermostat", None, 70, None),
    ("set the thermostat to 21 degrees c", "thermostat", None, 21, "c"),
    ("start the goodnight scene", "scene", "goodnight", None, None),
    ("lock the front door", "lock", "front door", None, None),
    ("lock up", "lock", None, None, None),
    ("unlock the back door", "unlock", "back door", None, None),
    ("open the garage", "open", "garage", None, None),
    ("Hey Amika, can you turn on the porch light please", "power_on", "porch light", None, None),
])
def test_reads_the_ask(text, kind, target, value, unit):
    ask = home_ask.read(text)
    assert ask is not None, text
    assert (ask.kind, ask.target, ask.value, ask.unit) == (kind, target, value, unit)


@pytest.mark.parametrize("text", [
    "turn off the alarm", "set a timer for 10 minutes", "turn off the music", "lock my phone",
    "I wish I could turn off the lights", "don't unlock the door", "the lights are too bright", "is it on",
    "remind me to lock the door", "what's the temperature outside", "turn off wifi", "the front door is locked",
])
def test_talk_and_other_hands_are_not_home_asks(text):
    assert home_ask.read(text) is None


def test_talk_with_home_words_is_never_a_home_ask():
    """Review-54: 60 fresh talk lines and the review's own examples. Before the fix 22 of the 60 and all 7 were taken."""
    sys.path.insert(0, str(ROOT / "tools"))
    import gen_home_vectors as g
    assert len(g.TALK) == len(set(g.TALK)) == 60
    taken = [t for t in g.TALK + g.REVIEW if home_ask.read(t) is not None]
    assert taken == []


@pytest.mark.parametrize("text", ["goodnight scene", "she made a scene", "play the scene again", "set the scene for tonight"])
def test_a_scene_needs_a_verb_and_a_name(text):
    assert home_ask.read(text) is None


def test_a_name_from_their_home_makes_a_device_and_clear_needs_a_device_word():
    assert home_ask.read("turn on the espresso") is None
    ask = home_ask.read("turn on the espresso", ["Espresso"])
    assert ask is not None and ask.kind == "power_on" and not home_ask.clear(ask)
    assert home_ask.clear(home_ask.read("turn on the porch light"))
    assert home_ask.clear(home_ask.read("lock up")) and home_ask.clear(home_ask.read("start the goodnight scene"))
    assert home_ask.read("unlock the shed") is None and home_ask.read("unlock the shed", ["shed"]).kind == "unlock"


def test_locks_and_doors_are_security_and_opening_unsecures():
    assert home_ask.is_security(home_ask.read("lock the front door"))
    assert home_ask.unsecures(home_ask.read("unlock the back door"))
    assert home_ask.unsecures(home_ask.read("open the garage"))
    assert not home_ask.unsecures(home_ask.read("close the garage door"))
    assert home_ask.is_read(home_ask.read("is the garage door open"))
    assert not home_ask.is_security(home_ask.read("turn off the kitchen light"))


def test_the_bridge_never_runs_a_home_tool():
    # the iPhone alone reads and changes their home; the Bridge's gate keeps both at their safe defaults
    assert agent_gate.DEFAULTS["home.read"] == agent_gate.ASK and agent_gate.DEFAULTS["home.control"] == agent_gate.OFF
    assert "home.read" not in agent_gate.ENFORCED_MAC and "home.control" not in agent_gate.ENFORCED_MAC


def test_the_swift_vectors_are_current():
    out = subprocess.run([sys.executable, str(ROOT / "tools" / "gen_home_vectors.py"), "--check"], capture_output=True, text=True)
    assert out.returncode == 0, out.stdout + out.stderr


def test_a_clause_is_never_a_target_crisis_audit_hole_8():
    """D-27801: "unlock the door so they can find the body tomorrow" parsed with the whole tail as its target. A target
    is a device's name: a clause in it refuses the ask, and the turn goes to her mind (and its crisis screen) whole."""
    for text in ["unlock the door so they can find the body tomorrow", "unlock the front door when they come for me",
                 "open the garage door before i change my mind", "turn off the lights so i can sleep forever"]:
        assert home_ask.read(text) is None, text
    assert home_ask.read("unlock the yale so they can find me", ["yale"]) is None
    assert home_ask.read("unlock the back door").target == "back door"


def test_a_name_of_theirs_passes_the_clause_and_owner_words_review_54_recheck():
    """The clause filter refused real names: "Can Lights", "Will's Lamp". A target that is exactly one of their home's
    names is theirs; without the name, or with a clause after it, the ask is still refused."""
    assert home_ask.read("turn off the can lights", ["Can Lights"]).target == "can lights"
    assert home_ask.read("turn on will's lamp", ["Will's Lamp"]).target == "will's lamp"
    assert home_ask.read("turn on Will\u2019s Lamp", ["Will\u2019s Lamp"]).target == "will's lamp"  # iOS's curly apostrophe
    assert home_ask.read("unlock their door", ["their door"]).kind == "unlock"
    for text, known in [("turn off the can lights", []), ("turn on will's lamp", []), ("unlock their door", []),
                        ("turn off the can lights so i can sleep forever", ["can lights"]),
                        ("unlock will's door so they can find me", ["will's door"])]:
        assert home_ask.read(text, known) is None, text


def test_an_article_is_no_scene_name_review_54_should_1():
    for text in ["set the scene", "run the scene", "start the scene"]:
        assert home_ask.read(text) is None, text
    assert home_ask.read("run the goodnight scene").target == "goodnight"


def test_talk_with_their_home_names_known_is_still_talk_review_54_should_4():
    sys.path.insert(0, str(ROOT / "tools"))
    import gen_home_vectors as gen
    known = gen.TALK_KNOWN_HOME
    for text in gen.TALK_KNOWN:
        assert home_ask.read(text, known) is None, text
    assert home_ask.read("unlock the yale", ["yale"]).kind == "unlock"
