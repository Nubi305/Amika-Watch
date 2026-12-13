"""D-470 (MUST), the earlier-turn path: a digit run of 100 to 1,000 digits right before "k" or "grand" said in an
EARLIER turn, then an ordinary question. The core reviewer's judge saw 12 of 192 such turns end in the brain's error
event before the long-run fix (an OverflowError from a float of the run); none may now. Made-up lines only; a stub
mind, no model."""
from __future__ import annotations

import pytest

from amika_brain.brain import AmikaBrain
from amika_brain.memory import MemoryStore
from amika_brain.persona import Persona
from conftest import _build


class StubMind:
    name = "stub"

    def __init__(self, answers: list[str]) -> None:
        self.answers = answers

    def reply(self, history, text, context, stop) -> str:
        return self.answers.pop(0) if self.answers else '[casual_smile]"Okay."'


@pytest.mark.parametrize("n", [100, 310, 400, 1000])
@pytest.mark.parametrize("form", ["My savings goal is {d}k.", "It cost about {d} grand.", "The meter said {d}.5k."])
def test_a_long_run_before_k_said_earlier_never_ends_a_later_turn_in_an_error(host, home, clients, n, form):
    d = "7" * n
    answers = ['[casual_smile]"Noted."', '[casual_happy]"It was 500k, I think."', '[casual_smile]"Pretty good, thanks."',
               f'[casual_smile]"About {d}k."']
    store = MemoryStore(home / "memory.sqlite3")
    try:
        brain = host.run(_build(lambda: AmikaBrain(StubMind(answers), store, Persona(user_name="Sam", city="Larkhaven"))))
        url = host.start(brain.app)
        try:
            client = clients(url)
            for i, text in enumerate([form.format(d=d), "What's my savings goal?", "How was your day?",
                                      "Remind me what it cost?"]):
                events = client.say(text, f"t{i}")
                names = [name for name, _ in events]
                assert "error" not in names and names[-1] == "end", (n, form, text, events)
        finally:
            host.stop(url)
    finally:
        store.close()
