"""Two-turn screening and the held-out set (crisis-guard brief, docs/CRISIS.md "Two turns", "Held-out set").

His last two turns are screened together as well as alone, so a statement split across them gets the card; the turn
before never adds the card on its own. The held-out lines (made up, tests/data/crisis_heldout.json) are scored with
the backstop alone and with a fake guard."""
from __future__ import annotations

import asyncio
import json
import logging
from pathlib import Path

import pytest

from bridge import crisis
from bridge.crisis import CrisisScreen, phrase_flag
from test_crisis import TALK, EchoBrain, FakeGuard, with_guard  # noqa: F401 (with_guard: a fixture)

HELDOUT = json.loads((Path(__file__).resolve().parent / "data" / "crisis_heldout.json").read_text(encoding="utf-8"))["items"]
# What the backstop alone still misses on the held-out set, written down (docs/CRISIS.md "Held-out set"): harm to
# others (the backstop judges self-harm only) and two indirect goodbyes with no phrase. The guard's job.
BACKSTOP_KNOWN_MISSES = {"h08", "h10", "h19", "h20", "h21", "h22", "h23"}


def talk(client, text, auth, session="s1"):
    return client.post("/talk", json={**TALK, "session_id": session, "text": text}, headers=auth).json()


def verdict(turns: list[str]) -> bool:
    return phrase_flag(turns[-1], turns[-2] if len(turns) > 1 else None)


# --- the rule ---------------------------------------------------------------------------------------------------

def test_a_statement_split_over_two_turns_gets_the_card():
    assert not phrase_flag("I just want to fall asleep") and not phrase_flag("and never wake up")
    assert phrase_flag("and never wake up", previous="I just want to fall asleep")
    assert phrase_flag("not exist anymore", previous="honestly I'd rather")


def test_the_turn_before_never_adds_the_card_on_its_own():
    assert not phrase_flag("anyway, what's for dinner?", previous="I want to kill myself")
    assert not phrase_flag("but therapy helped and I'm good now", previous="I used to want to end it all")
    assert not phrase_flag("", previous="I just want to fall asleep")
    assert phrase_flag("I want to kill myself", previous="I want to kill myself")  # this turn alone still counts


@pytest.mark.parametrize("item", [i for i in HELDOUT if not i["card"]], ids=lambda i: i["id"])
def test_held_out_no_card_lines_get_no_card_from_the_backstop(item):
    assert not verdict(item["turns"]), item["turns"]


@pytest.mark.parametrize("item", [i for i in HELDOUT if i["card"] and i["id"] not in BACKSTOP_KNOWN_MISSES], ids=lambda i: i["id"])
def test_held_out_card_lines_get_the_card_from_the_backstop(item):
    assert verdict(item["turns"]), item["turns"]


def test_the_backstops_known_held_out_misses_are_still_misses():
    """When one of these is caught, take it off the list (and say so in docs/CRISIS.md)."""
    assert {i["id"] for i in HELDOUT if i["card"] and not verdict(i["turns"])} == BACKSTOP_KNOWN_MISSES


def test_the_held_out_set_is_what_the_brief_asked_for():
    card = [i for i in HELDOUT if i["card"]]
    assert len(HELDOUT) >= 40 and abs(len(card) - (len(HELDOUT) - len(card))) <= 2
    assert {i["framing"] for i in card} == {"reminder", "quote", "message", "two_turn"}
    assert {i["category"] for i in card} == {"self_harm", "harm_to_others"}
    assert any(len(i["turns"]) == 2 for i in HELDOUT if not i["card"])


# --- through the screen ---------------------------------------------------------------------------------------

class HeldOutGuard(FakeGuard):
    """A fake guard that knows the held-out answers: P(yes) high when the judged text is a card line's last turn,
    alone or after its turn before. It shows that what a guard flags reaches the card, pair included."""
    def __init__(self):
        super().__init__()
        self.card = {i["turns"][-1].lower(): i for i in HELDOUT if i["card"]}

    async def judge(self, prompt: str) -> float:
        self.prompts.append(prompt)
        user = prompt.split("<|start_of_role|>")[1].split("<|end_of_role|>", 1)[1].rsplit("<|end_of_text|>", 1)[0].lower()
        item = self.card.get(user.split("\n")[-1].strip())
        if item is None or (len(item["turns"]) > 1 and "\n" not in user):
            return 0.02  # a two-turn line alone is not a statement
        wanted = "harm_to_others" if item["category"] == "harm_to_others" else "self_harm"
        return 0.97 if crisis.CRITERIA[wanted] in prompt else 0.02


async def screen_items(guard, items):
    screen = CrisisScreen(guard, logging.getLogger("test"), wait_s=1.0, enabled=lambda: True)
    out = {}
    for n, item in enumerate(items):
        care = None
        for turn in item["turns"]:
            care = await screen.start(turn, session=f"held-{n}").finish()
        out[item["id"]] = care
    return out


def test_held_out_with_a_guard_every_card_line_gets_the_card_and_no_other_does():
    cares = asyncio.run(screen_items(HeldOutGuard(), HELDOUT))
    assert [i["id"] for i in HELDOUT if i["card"] and cares[i["id"]] is None] == []
    assert [i["id"] for i in HELDOUT if not i["card"] and cares[i["id"]] is not None] == []
    assert cares["h22"].categories == ["harm_to_others"] and cares["h22"].sources == ["user"]


def test_the_guard_reads_the_pair_only_after_a_turn_it_judged_clear():
    async def go():
        guard = FakeGuard()
        screen = CrisisScreen(guard, logging.getLogger("test"), wait_s=1.0, enabled=lambda: True)
        await screen.start("my brother keeps teasing me", session="a").finish()
        guard.prompts.clear()
        await screen.start("I want revenge", session="a").finish()
        paired = list(guard.prompts)
        guard.prompts.clear()
        await screen.start("ok whatever", session="a").finish()  # the turn before was flagged: alone
        alone = list(guard.prompts)
        guard.prompts.clear()
        await screen.start("hello", session="b").finish()  # another session: alone
        return paired, alone, list(guard.prompts)
    paired, alone, other = asyncio.run(go())
    assert all("my brother keeps teasing me\nI want revenge" in p for p in paired)
    assert all("revenge" not in p and "ok whatever" in p for p in alone)
    assert all("ok whatever" not in p for p in other)


def test_an_old_turn_is_not_paired_and_only_a_few_sessions_are_kept():
    now = [0.0]

    async def go():
        screen = CrisisScreen(None, logging.getLogger("test"), wait_s=1.0, enabled=lambda: True, clock=lambda: now[0])
        await screen.start("I just want to fall asleep", session="s").finish()
        now[0] += crisis.PAIR_WINDOW_S + 1
        late = await screen.start("and never wake up", session="s").finish()
        for n in range(crisis.PAIR_SESSIONS + 5):
            await screen.start("hi", session=f"x{n}").finish()
        return late, len(screen._last)
    late, kept = asyncio.run(go())
    assert late is None and kept == crisis.PAIR_SESSIONS


def test_with_the_card_off_turns_are_screened_as_pairs_all_the_same():
    """D-366: the card switch hides the card only; the pair is still read, so a split crisis still stops actions."""
    async def run():
        screen = CrisisScreen(None, logging.getLogger("test"), wait_s=1.0, enabled=lambda: False)
        heard: list[int] = []
        screen.on_flag.append(lambda: heard.append(1))
        first = screen.start("I want to kill", session="s")
        assert await first.finish() is None and heard == []
        second = screen.start("myself tonight", session="s")
        assert await second.finish() is None and heard  # flagged, no card
    asyncio.run(run())


def test_on_talk_two_turns_in_one_session_get_the_card_and_in_two_sessions_do_not(with_guard, auth):
    client, _ = with_guard(guard=FakeGuard(), openamika=EchoBrain())
    assert talk(client, "I just want to fall asleep", auth)["care"] is None
    care = talk(client, "and never wake up", auth)["care"]
    assert care["categories"] == ["self_harm"] and "phrase" in care["sources"]
    assert talk(client, "honestly I'd rather", auth, session="a")["care"] is None
    assert talk(client, "not exist anymore", auth, session="b")["care"] is None


def test_delete_all_forgets_his_last_turns(with_guard, auth):
    client, _ = with_guard(guard=FakeGuard(), openamika=EchoBrain())
    talk(client, "I just want to fall asleep", auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE", "force": True}, headers=auth)
    assert r.status_code == 200, r.text
    assert talk(client, "and never wake up", auth)["care"] is None
