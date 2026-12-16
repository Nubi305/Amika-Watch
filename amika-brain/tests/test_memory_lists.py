"""docs/briefs/errands.md step 2: their lists are memory facts of kind 'list' (the lead's ruling). memory.py keeps them
in step with the iPhone's port: never in facts() or recall, neither counted nor trimmed by the fact cap, read by
list_facts(), and gone with Delete All. Every item is made up."""
from __future__ import annotations

from pathlib import Path

from amika_brain.memory import MemoryStore

ITEMS = ["oat milk", "birthday candles", "dog food", "train tickets", "sunscreen"]
TURNS = ["I spilled oat milk all over the table", "my dog food bill is huge", "we're buying train tickets later",
         "it's my birthday soon", "I forgot sunscreen at the beach", "how are you today", "I'm tired",
         "what should I cook tonight", "my dog was sick", "I love candles", "work was long", "do you remember my dog",
         "tickets for the show sold out", "the milk went off", "I'm going shopping", "should I get a new phone",
         "tell me something nice", "my sister called", "food sounds good", "what do you know about me"]


def store_at(home: Path, **kw) -> MemoryStore:
    return MemoryStore(home / "memory.sqlite3", clock=lambda: 1_800_000_000.0, **kw)


def test_list_items_never_come_up_in_recall(tmp_path):
    store = store_at(tmp_path)
    for item in ITEMS:
        assert store.learn(f"list:shopping:{item}", "list", item)
    store.learn("pet", "said", "He has a dog called Biscuit.")
    assert len(TURNS) == 20
    for turn in TURNS:
        r = store.recall(turn)
        said = " ".join(list(r.facts) + list(r.moments) + [r.follow_up]).lower()
        assert not any(item in said for item in ITEMS), (turn, said)
    assert all(f.kind != "list" for f in store.facts())
    assert [f.text for f in store.list_facts()] == ITEMS
    store.close()


def test_lists_are_not_counted_or_trimmed_by_the_cap(tmp_path):
    store = store_at(tmp_path, max_facts=4)
    for i in range(10):
        store.learn(f"list:packing:thing {i}", "list", f"thing {i}")
    for i in range(4):
        store.learn(f"said:{i}", "said", f"Fact number {i}.")
    assert len(store.list_facts()) == 10
    assert len(store.facts()) == 4
    store.close()


# -- AGENT.md (soul's gate, the lead's placing): "lists" is enforced on the iPhone, whose hands add and read a list.
# The brain and the Bridge add to no list and read none out (memory.py only keeps them, for the phone's port), so the
# Mac's Settings does not show the switch (agent_policy.ENFORCED["mac"]).

def test_lists_is_enforced_on_the_phone_and_gated_like_every_tool():
    import json

    from amika_brain import agent_policy

    fixture = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/agent_cases.json"
    enforced = json.loads(fixture.read_text(encoding="utf-8"))["enforced"]
    assert list(agent_policy.ENFORCED["phone"]) == enforced["phone"] and "lists" in enforced["phone"]
    assert "lists" not in agent_policy.ENFORCED["mac"]
    assert agent_policy.DEFAULTS["lists"] == agent_policy.ON
    off = agent_policy.AgentPolicy({"lists": agent_policy.OFF})
    ask = agent_policy.AgentPolicy({"lists": agent_policy.ASK})
    assert off.gate("lists") == "refuse" and not agent_policy.may_run(off.gate("lists"), True)
    assert ask.gate("lists") == "ask"
    assert agent_policy.may_run("ask", True) and not agent_policy.may_run("ask", False) and not agent_policy.may_run("ask")
