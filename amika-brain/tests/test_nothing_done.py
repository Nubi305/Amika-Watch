"""The lead's context note (nothing_done.py): one wording with AmikaCore's NothingDone.note, off by default, and on
only in his newest message's context line. Made-up lines."""
from __future__ import annotations

import re
from pathlib import Path

from amika_brain import nothing_done

SWIFT = Path(__file__).resolve().parents[2] / "AmikaCore/Sources/AmikaCore/NothingDone.swift"


def test_one_wording_with_the_swift():
    body = re.search(r'public static let note = (.*?)\n\n', SWIFT.read_text(encoding="utf-8"), re.S).group(1)
    assert "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', body)) == nothing_done.NOTE


def test_the_note_goes_inside_his_context_line_after_what_is_there():
    assert nothing_done.with_note("[Context: time 08:15; city Portland]") == \
        "[Context: time 08:15; city Portland; " + nothing_done.NOTE + "]"
    assert nothing_done.with_note("") == "[Context: " + nothing_done.NOTE + "]"
    assert nothing_done.with_note("plain") == "plain [Context: " + nothing_done.NOTE + "]"


def test_her_mind_has_it_off():
    src = Path(nothing_done.__file__).with_name("ollama.py").read_text(encoding="utf-8")
    assert "self.nothing_done_note = False" in src


def test_the_guard_keeps_the_note():
    from amika_brain import context_guard
    line = nothing_done.with_note("[Context: time 08:15]")
    assert nothing_done.NOTE in context_guard.guard(line)


class _SeenMind:
    """Answers one line and keeps the context each turn was given."""
    name = "seen"

    def __init__(self, on: bool) -> None:
        self.nothing_done_note = on
        self.contexts: list[str] = []

    def stream(self, history, text, context, stop, **_extra):
        self.contexts.append(context)
        yield '[casual_smile]"Long day, huh."'

    def reply(self, history, text, context, stop, **_extra):
        return "".join(self.stream(history, text, context, stop))


def _contexts(host, home, clients, on: bool, **extra) -> list[str]:
    from conftest import _build

    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from amika_brain.persona import Persona
    mind = _SeenMind(on)
    store = MemoryStore(home / f"memory-{on}.sqlite3")
    brain = host.run(_build(lambda: AmikaBrain(mind, store, Persona(user_name="Sam", city="Larkhaven"))))
    url = host.start(brain.app)
    try:
        client = clients(url)
        if extra:  # the message's own fields (`acted`), as the Bridge sends them
            client.events.clear(); client.ended.clear()
            client.sio.emit("message", {"text": "I had such a long day.", "turn_id": "t1", "context": "[Context: time 21:00]",
                                        "channel": "voice", "voice": True, **extra})
            assert client.ended.wait(10), client.names()
        else:
            client.say("I had such a long day.", "t1", context="[Context: time 21:00]")
    finally:
        host.stop(url)
        store.close()
    return mind.contexts


def test_the_brain_adds_it_only_with_the_switch_on(host, home, clients):
    off, on = _contexts(host, home, clients, False), _contexts(host, home, clients, True)
    assert off and on
    assert nothing_done.NOTE not in off[0]
    assert "[Context: time 21:00; " + nothing_done.NOTE + "]" in on[0]


def test_a_turn_the_message_says_acted_has_no_note(host, home, clients):
    on = _contexts(host, home, clients, True, acted="mac")
    assert on and nothing_done.NOTE not in on[0]
