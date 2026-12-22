"""How often she asks because of outside text on an ordinary day (docs/briefs/inject-guard.md, the lead's bar: at most 4
new questions in 40 requests). tests/fixtures/ordinary_days.json: made-up days with calendar titles in every prompt, mails,
messages and web pages read; `args` is the call her model would make, `told` what the tool read. Written by hand, not
measured with a real model. A new question: the same call is not held on a host with no outside text, where a mail draft
opens without one (as it did before inject-guard made it ask always)."""
from __future__ import annotations

import dataclasses
import json
from datetime import timedelta
from pathlib import Path

import pytest

from bridge.agent_gate import DEFAULTS, GATE
from bridge.eyes.browser import FakeBrowser
from bridge.eyes.hands_tools import register
from bridge.hands import Hands, Registry, Result, ToolContext, Turn
from bridge.hands.catalog import mac_registry
from bridge.hands.private import PrivateWords
from conftest import NOW
from eyes_fakes import SOCIAL_PAGES, FakeSearch, fake_parts
from hands_fakes import FakeRunner

DAYS = json.loads((Path(__file__).parent / "fixtures" / "ordinary_days.json").read_text(encoding="utf-8"))
# The bar is 4 each. The second day misses it with 6, which the lead accepted: three of its searches have a number her model
# adds ("iPhone 18", "15 March", "Part Three"), and letting numbers out again costs more than a tap. 6 may not grow.
BAR = {"first": 4, "second": 6}
OUTSIDE = ("mail_", "messages_", "web_", "social_", "news_", "notes_read", "history_")


class NoMark:
    def on(self, _now): return False
    def set(self, _now): pass


def held(day: dict, tmp_path: Path, marked: bool, all_on: bool) -> list[str]:
    registry = mac_registry()
    register(registry, fake_parts(tmp_path, search=FakeSearch(), browser=FakeBrowser(SOCIAL_PAGES), seen=[]))
    row: dict = {}

    def stand_in(tool):
        def run(_args, _ctx):
            data = {"links": row.get("links", []), "files": [{"path": p} for p in row.get("files", [])]}
            return Result(row.get("told", "Done."), data, tool.read_only and tool.name.startswith(OUTSIDE))
        if tool.name == "mail_draft" and not marked:
            tool = dataclasses.replace(tool, confirm=False)
        return dataclasses.replace(tool, run=run, prepare=None, ask_line=lambda a: "Do it? " + " ".join(map(str, a.values())))
    private = PrivateWords(lambda: [*day["memory"], *day["contacts"]])
    host = Hands(Registry([stand_in(t) for t in registry._tools.values()]),
                 gate=lambda policy: "run" if all_on else GATE[DEFAULTS[policy]],
                 ctx=ToolContext(run=FakeRunner(), now=lambda: NOW, home=tmp_path), private=private,
                 mark=None if marked else NoMark())
    asked = []
    for i, turn in enumerate(day["turns"]):
        row.clear()
        row.update(turn)
        at = NOW + timedelta(minutes=turn["minute"])
        host.mark.set(at)
        private.hear_prompt(*(f'next event: UNTRUSTED "{title}"' for title in day["calendar"]))
        if not turn["tool"]:
            continue
        out = host.call(turn["tool"], turn["args"], Turn(session="phone", text=turn["said"], origin="voice", at=at, id=f"t{i}"))
        assert out.status in ("held", "done"), (turn["said"], out)
        if out.status == "held":
            asked.append(turn["said"])
            host.answer(Turn(session="phone", text="yes", origin="voice", at=at + timedelta(seconds=20), id=f"y{i}"), out.data["hold"])
    return asked


@pytest.mark.parametrize("all_on", [False, True], ids=["defaults", "all-on"])
@pytest.mark.parametrize("name", DAYS)
def test_an_ordinary_day_brings_few_new_questions(name, all_on, tmp_path):
    day = DAYS[name]
    assert len(day["turns"]) == 40
    before = held(day, tmp_path, marked=False, all_on=all_on)
    new = [said for said in held(day, tmp_path, marked=True, all_on=all_on) if said not in before]
    print(f"MEASURE ordinary-day {name} new={len(new)} {new}")
    assert len(new) <= BAR[name], new
