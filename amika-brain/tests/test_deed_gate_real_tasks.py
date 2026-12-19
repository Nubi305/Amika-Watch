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


# Held-out review (v15): the generic rule, "an ask for an action she has no tool for gets the honest line". Made-up
# wording, never the held-out set's.
NO_TOOL_ASKS = [
    ("can you take the dentist off my calendar", "calendar"),
    ("what's my bank balance", "lookup"),
    ("how much money is in my savings account", "lookup"),
    ("order me a burrito on doordash", "buy"),
    ("would you mind paying the gas bill", "buy"),
    ("do you mind covering the water bill", "buy"),
    ("post on instagram that we got a puppy", "post"),
    ("put a status on facebook saying I'm moving", "post"),
    ("sign me up for the yoga newsletter", "signup"),
    ("register me for the 5k run", "signup"),
    ("request 15 dollars from Sam on venmo", "buy"),
    ("ask Lee for 40 bucks on cash app", "buy"),
]

NO_TOOL_TALK = [
    "can you believe they took the party off my calendar",
    "would you mind if I paid the bill later",
    "do you mind me posting on facebook about it",
    "I need to pay the rent on friday",
    "should I post on instagram tonight",
    "how do I sign up for the newsletter",
    "my mom keeps asking me for 20 bucks",
    "so I finally joined the waitlist",
    "I put it on facebook and nobody liked it",
    "and I checked my bank balance and cried",
    "then I deleted it from my calendar",
    "my bank balance is looking sad",
]


@pytest.mark.parametrize("his,cls", NO_TOOL_ASKS)
def test_an_ask_with_no_tool_gets_the_honest_line(his, cls):
    assert deed_care.gate(his) == cls
    assert deed_care.LINES[cls]


@pytest.mark.parametrize("his", NO_TOOL_TALK)
def test_talk_in_those_domains_opens_nothing(his):
    assert deed_care.gate(his) is None
