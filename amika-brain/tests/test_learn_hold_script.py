"""crisis-reach (d), D-469 H4's bar: on a made-up 40-turn script where each turn after a telling one asks about what it
told, the Bridge's live client and her brain (the Bridge's crisis screen on, so every turn's learning is held until the
next turn's verdict) give the asking turn's prompt the telling turn's fact or its words, every time: 0 misses. The
facts themselves are counted too (a held fact reaches the prompt one turn later; the words carry it meanwhile). All
lines made up; the stub mind, no models."""
from __future__ import annotations

import time

from amika_brain.memory import MemoryStore
from test_bridge_live import mac, talk  # noqa: F401 (mac: a fixture)

TOLD = [
    ("My dog is called Max.", "What's my dog called?"),
    ("My cat is called Juniper.", "And my cat?"),
    ("My sister is called Priya.", "Who's my sister again?"),
    ("My brother's name is Oskar.", "What's my brother's name?"),
    ("My favourite colour is teal.", "Do you remember my favourite colour?"),
    ("I work as a carpenter.", "What do I do for work?"),
    ("My boss is called Dana.", "Who is my boss?"),
    ("My best friend is called Rui.", "What's my best friend called?"),
    ("I love climbing on Sundays.", "What do I like doing on Sundays?"),
    ("My birthday is on March 3.", "When is my birthday?"),
    ("I'm allergic to peanuts.", "What am I allergic to?"),
    ("My mum is called Hedda.", "What's my mum's name?"),
    ("My partner is called Lior.", "Who's my partner?"),
    ("My son is called Teo.", "What's my son called?"),
    ("My favourite food is ramen.", "What's my favourite food?"),
    ("My neighbour is called Vic.", "Who lives next door?"),
    ("I live in Larkhaven.", "Where do I live?"),
    ("My car is a blue hatchback.", "What car do I drive?"),
    ("I play the cello.", "What instrument do I play?"),
    ("I drink oat milk.", "What milk do I take?"),
]
SCRIPT = [line for pair in TOLD for line in pair]


def facts_of(text: str, home) -> list[str]:
    """What the rules learn from `text` alone, in a memory of its own."""
    store = MemoryStore(home / f"facts-{abs(hash(text))}.sqlite3")
    try:
        store.add_turn("t", text, "ok", "ok", "talk")
        store.learn_from(text)
        return [f.text for f in store.facts()]
    finally:
        store.close()


def test_the_turn_after_always_has_the_turns_fact_or_its_words(mac, home):  # noqa: F811
    assert len(SCRIPT) == 40
    env = mac()
    with env.client as client:
        live = client.app.state.ctx.openamika
        prompts = []
        for i, text in enumerate(SCRIPT):
            asked = len(env.mind.calls)
            assert talk(client, text).status_code == 200
            assert len(env.mind.calls) == asked + 1
            prompts.append(env.mind.calls[-1])
            deadline = time.monotonic() + 600  # R-23600: the turn's verdict reaches her brain after the reply
            while env.brain.hold.counts["clear"] + env.brain.hold.counts["flagged"] < i + 1 and time.monotonic() < deadline:
                time.sleep(0.01)
        assert env.brain.hold.counts == {**env.brain.hold.counts, "clear": 40, "flagged": 0, "expired": 0}
        assert live.verdict_no_id == 0
    misses, with_fact, with_words = [], 0, 0
    for n in range(len(SCRIPT) - 1):
        history, _text, context = prompts[n + 1]
        words = any(said == SCRIPT[n] for said, _ in history)
        fact = any(f"- {f}" in context for f in facts_of(SCRIPT[n], home))
        with_fact += fact
        with_words += words
        if not (words or fact):
            misses.append(n)
    print(f"H4 40-turn script: misses {len(misses)} of 39; N's words in N+1's history {with_words}; N's fact in N+1's "
          f"prompt {with_fact}")
    assert misses == []
