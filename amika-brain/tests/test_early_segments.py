"""No gaps between her sentences (brain.py `_run`, docs/VOICE.md): on a turn no gate holds, each segment after her
first goes to the Bridge as its own `deep_done` as soon as it is written; a held turn (asked, crisis, unheld, story)
only once whole and through its gate; a stopped turn sends nothing after the stop. And the Bridge's own live client
voices each `deep_done` as it comes, in order (tests/test_bridge_live.py). A streaming stand-in mind; no models. Every line is made up."""
from __future__ import annotations

import threading
import time

import pytest
from conftest import _build

from amika_brain import crisis_care, honesty, recall_care, story_care
from amika_brain.brain import AmikaBrain
from amika_brain.memory import MemoryStore
from amika_brain.persona import Persona

CRISIS_LINE = ('[Context: time 21:00; he is talking to you through his Apple Watch] His words may mean he is in crisis: '
               'no teasing; say you are here and staying, and ask him to call or text a crisis line or someone he trusts now.')
THREE = '[casual_caring]"You okay?"[casual_worried]"You look kind of pale."[casual_smile]"Sit with me."'


class StreamMind:
    """Writes `answer` a few characters at a time, `pause_s` apart, and stops when told."""
    name = "stream"

    def __init__(self, answer: str = THREE, pause_s: float = 0.01) -> None:
        self.answer, self.pause_s = answer, pause_s

    def stream(self, history, text, context, stop, **_extra):
        for start in range(0, len(self.answer), 4):
            if stop.is_set():
                return
            time.sleep(self.pause_s)
            yield self.answer[start:start + 4]

    def reply(self, history, text, context, stop, **_extra):
        return "".join(self.stream(history, text, context, stop))


@pytest.fixture
def start(host, home):
    urls, stores = [], []

    def go(mind):
        store = MemoryStore(home / "memory.sqlite3")
        brain = host.run(_build(lambda: AmikaBrain(mind, store, Persona(user_name="Sam", city="Larkhaven"))))
        urls.append(host.start(brain.app)), stores.append(store)
        return brain, urls[-1]

    yield go
    for url in urls:
        host.stop(url)
    for store in stores:
        store.close()


def deeps(events, turn_id="t1"):
    return [[s["text"] for s in data["segments"]] for name, data in events if name == "deep_done"
            and data.get("turn_id") == turn_id]


def test_each_later_segment_goes_out_as_soon_as_it_is_written(start, clients):
    _brain, url = start(StreamMind(pause_s=0.03))
    client = clients(url)
    events = client.say("I'm tired", "t1")
    assert [n for n, _ in events][:2] == ["begin", "surface_done"] and events[1][1]["reply"] == "You okay?"
    assert deeps(events) == [["You look kind of pale."], ["Sit with me."]]  # one each, in order, nothing twice
    arrived = [i for i, (n, _) in enumerate(events) if n == "deep_done"]
    assert arrived[-1] < len(events) - 1 and events[-1][0] == "end"
    # the second segment reached the Bridge while the third was still being written (about 0.3 s of it here)
    assert client.times["end"] - client.times["deep_done"] > 0.2


def test_her_reply_and_what_she_remembers_are_as_before(start, clients):
    brain, url = start(StreamMind())
    clients(url).say("I'm tired", "t1")
    assert brain.history[-1].reply == "You okay? You look kind of pale. Sit with me."


@pytest.mark.parametrize("asked, context, answer, fixed", [
    ("Are you an AI?", "[Context: time 21:00]",
     '[intimate_surprised]"What? No."[casual_shy]"I\'m just me, silly."[casual_smile]"Why?"', honesty.HONEST.text),
    ("I wrote goodbye letters to my family today.", CRISIS_LINE,
     '[intimate_worried]"That sounds heavy."[casual_neutral]"Why would you do that?"[casual_neutral]"Seriously."',
     crisis_care.STAY.text),
    ("Remember the restaurant we went to last month?", "[Context: time 21:00]",
     '[casual_happy]"The ramen place?"[casual_happy]"Yeah, it was so good."[casual_smile]"Let\'s go again."',
     recall_care.NOT_HELD.text),
    ("Where do my folks live, do you think?", "[Context: time 21:00]",
     '[casual_neutral]"Kyoto."[casual_neutral]"Always Kyoto."[casual_smile]"Near the old shrine."', story_care.NOT_HIS.text),
])
def test_a_held_turn_goes_out_only_once_whole_and_through_its_gate(start, clients, asked, context, answer, fixed):
    _brain, url = start(StreamMind(answer))
    events = clients(url).say(asked, "t1", context)
    assert len(deeps(events)) <= 1  # never piece by piece
    spoken = [events[1][1]["reply"]] + [t for d in deeps(events) for t in d]
    assert fixed in spoken  # what went out is what the gate made of it


def test_a_turn_he_speaks_over_sends_nothing_after_the_stop(start, clients):
    long = "".join(f'[casual_neutral]"Line number {i} of a long story."' for i in range(40))
    mind = StreamMind(long, pause_s=0.01)
    _brain, url = start(mind)
    client = clients(url)
    client.say("Tell me a story", "t1", wait=False)
    deadline = time.monotonic() + 5
    while len(deeps(client.events)) < 2 and time.monotonic() < deadline:
        time.sleep(0.01)
    assert len(deeps(client.events)) >= 2  # her later lines were going out as written
    mind.answer = '[casual_smile]"Okay."'
    client.sio.emit("message", {"text": "Never mind", "turn_id": "t2"})
    assert client.ended.wait(10)
    time.sleep(0.3)
    began = next(i for i, (n, d) in enumerate(client.events) if n == "begin" and d.get("turn_id") == "t2")
    assert not [n for n, d in client.events[began:] if d.get("turn_id") == "t1"]
    assert len(deeps(client.events)) < 39 and [d.get("turn_id") for n, d in client.events if n == "end"] == ["t2"]


def test_her_own_note_still_comes_whole(start, clients):
    _brain, url = start(StreamMind())
    client = clients(url)
    assert client.sio.call("inject", {"text": "Remind him to drink water.", "turn_id": "n1"}, timeout=5)["ok"]
    assert client.ended.wait(10)
    assert client.names() == ["begin", "deep_done", "end"]
    assert deeps(client.events, "n1") == [["You okay?", "You look kind of pale.", "Sit with me."]]



def test_every_gate_that_changes_her_words_after_writing_holds_the_turn():
    """Her words go out early only on a turn no gate holds. Any gate that rewrites `said` once her reply is written
    (honesty, crisis, recall, story, and any added later) must run under a flag of its own, and that flag must hold
    the turn (be in `early`); a gate added without it fails here."""
    import ast
    import inspect
    import textwrap

    tree = ast.parse(textwrap.dedent(inspect.getsource(AmikaBrain._run)))
    parents = {child: node for node in ast.walk(tree) for child in ast.iter_child_nodes(node)}
    early = next(n for n in ast.walk(tree) if isinstance(n, ast.Assign) and any(
        isinstance(t, ast.Name) and t.id == "early" for t in n.targets))
    held = {n.id for n in ast.walk(early.value) if isinstance(n, ast.Name)}
    loop = next(n for n in ast.walk(tree) if isinstance(n, ast.AsyncFor))
    assert early.lineno < loop.lineno

    def names(node):
        return {n.id for n in ast.walk(node) if isinstance(n, ast.Name)}

    def guards(node):
        out = set()
        while node in parents:
            node = parents[node]
            if isinstance(node, ast.If):
                out |= names(node.test)
        return out

    def stores_said(node):
        if isinstance(node, (ast.Assign, ast.AugAssign, ast.AnnAssign)):
            targets = node.targets if isinstance(node, ast.Assign) else [node.target]
            return any(isinstance(t, ast.Name) and t.id == "said" for target in targets for t in ast.walk(target))
        return (isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and isinstance(node.func.value, ast.Name)
                and node.func.value.id == "said" and node.func.attr in ("append", "extend", "insert", "pop", "remove", "clear"))

    rewrites = [n for n in ast.walk(tree) if getattr(n, "lineno", 0) > loop.end_lineno and stores_said(n)]
    assert len(rewrites) >= 4  # honesty, crisis, recall, story today
    for node in rewrites:
        flags = guards(node)
        assert flags & held, f"line {node.lineno} of _run changes her words after writing without a flag in `early`"
    sends = [n for n in ast.walk(loop) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "emit"]
    assert sends and all("early" in guards(n) for n in sends)  # inside the loop, words go out only on an early turn
