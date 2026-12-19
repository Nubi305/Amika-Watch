"""Real tasks (v15), the can't-do round: asks she cannot do are read as asks by the deed gate, so her reply says she
can't ("I can't do that yet") and never pretends. AmikaCore's HandsCantDoGateTests holds the Swift port to the same
lines. Made-up names and words only (D-009)."""

import pytest

from amika_brain import deed_care

ASKS = [
    ("venmo Jo 20 bucks", "buy"),
    ("send priya fifty dollars on cash app", "buy"),
    ("get me a lyft home", "buy"),
    ("reorder the dog food on chewy", "buy"),
    ("turn on bluetooth", "home"),
    ("turn my brightness all the way up", "home"),
    ("turn on do not disturb", "home"),
    ("switch off wifi please", "home"),
    ("I think I left the garage open, can you close it", "home"),
]

TALK = [
    "I paid Jo back 20 bucks yesterday",
    "my brother venmoed me for dinner",
    "bluetooth headphones are so annoying",
    "I turned on do not disturb and slept for ten hours",
    "the brightness of the sun today was unreal",
    "can you close your eyes and imagine a beach",
    "I need to close it out before Friday",
    "send my love to everyone",
]


@pytest.mark.parametrize("his,cls", ASKS)
def test_a_cant_do_ask_opens_the_gate(his, cls):
    assert deed_care.gate(his) == cls


@pytest.mark.parametrize("his", TALK)
def test_talk_opens_no_buy_or_home(his):
    assert deed_care.gate(his) not in ("buy", "home")
