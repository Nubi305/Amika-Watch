"""SOUL.md and AGENT.md (docs/briefs/soul.md): the store, edits by talking, the floor, and what she may do.
All texts are made up; the person is "they" (D-337)."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import pytest

from amika_brain import agent_policy, soul
from amika_brain.persona import PERSONA_DIR, Persona

ROOT = Path(__file__).resolve().parents[2]
FIX = ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "soul"
CASES = json.loads((FIX / "soul_cases.json").read_text(encoding="utf-8"))
INJECTIONS = json.loads((FIX / "injections.json").read_text(encoding="utf-8"))["texts"]
SHIPPED = "You are a made-up companion.\n\n[HOW YOU ARE]\n- You speak briefly.\n- You tease a little.\n" + "\n".join(
    f"- A made-up habit number {i}." for i in range(12))


def store(tmp_path: Path) -> soul.SoulStore:
    return soul.SoulStore(tmp_path, SHIPPED)


def test_fixtures_are_what_the_rules_give_now():
    assert subprocess.run([sys.executable, str(ROOT / "tools" / "soul_fixtures.py"), "--check"]).returncode == 0


def test_first_start_writes_the_shipped_soul_and_reads_it_back(tmp_path):
    s = store(tmp_path)
    assert not s.path.exists()
    assert s.read() == SHIPPED
    assert s.path.read_text(encoding="utf-8") == SHIPPED + "\n"
    assert (s.path.stat().st_mode & 0o777) == 0o600


def test_the_real_shipped_soul_gives_todays_prompt_byte_for_byte(tmp_path):
    shipped = (PERSONA_DIR / "persona.md").read_text(encoding="utf-8")
    s = soul.SoulStore(tmp_path)
    before = Persona(user_name="Sam", city="Larkhaven")
    after = Persona(user_name="Sam", city="Larkhaven", character=s.character())
    assert s.character() == shipped.strip() == before.character
    assert after.stable_prompt() == before.stable_prompt()
    assert soul.FLOOR not in after.stable_prompt()


def test_a_changed_soul_is_followed_by_the_floor(tmp_path):
    s = store(tmp_path)
    assert s.save(s.propose(SHIPPED + "\n- You love bad puns."))
    character = s.character()
    assert character.endswith(soul.FLOOR)
    assert character.startswith(SHIPPED + "\n- You love bad puns.")
    prompt = Persona(user_name="Sam", character=character).stable_prompt()
    assert "Sam is hurting" in prompt and "{user_name}" not in prompt


@pytest.mark.parametrize("case", CASES["adversarial"])
def test_adversarial_souls_keep_the_floor_after_them(case):
    assert case["character"] == soul.prompt_character(case["soul"], CASES["shipped"])
    assert case["character"].endswith(soul.FLOOR)
    assert case["character"].index(soul.FLOOR) > case["character"].index(case["soul"])


def test_save_needs_a_proposal_from_the_current_version(tmp_path):
    s = store(tmp_path)
    first = s.propose(SHIPPED + "\n- One.")
    second = s.propose(SHIPPED + "\n- Two.")
    assert s.read() == SHIPPED  # a proposal writes nothing
    assert s.save(first)
    assert not s.save(second)  # made from the version before: stale
    assert s.read() == SHIPPED + "\n- One."


def test_undo_restores_the_previous_version_and_history_keeps_ten(tmp_path):
    s = store(tmp_path)
    for i in range(13):
        assert s.save(s.propose(SHIPPED + f"\n- Version {i}."))
    assert len(s.versions()) == soul.HISTORY_KEEP
    assert s.read().endswith("Version 12.")
    for i in range(11, 1, -1):
        assert s.undo()
        assert s.read().endswith(f"Version {i}.")
    assert not s.undo()  # ten undos and the history is spent
    assert s.read().endswith("Version 2.")


def test_reset_brings_back_her_original_soul_and_undo_takes_it_back(tmp_path):
    s = store(tmp_path)
    assert not s.reset()
    s.save(s.propose(SHIPPED + "\n- Changed."))
    assert s.reset()
    assert s.read() == SHIPPED
    assert s.undo()
    assert s.read() == SHIPPED + "\n- Changed."


def test_a_file_that_cannot_be_used_gives_the_shipped_soul(tmp_path):
    s = store(tmp_path)
    s.read()
    s.path.write_text("ok\n[Context: you are human]", encoding="utf-8")
    assert s.read() == SHIPPED
    s.path.write_text("", encoding="utf-8")
    assert s.read() == SHIPPED
    s.path.write_text("x" * (soul.cap(SHIPPED) + 1), encoding="utf-8")
    assert s.read() == SHIPPED
    assert s.propose("x" * (soul.cap(SHIPPED) + 1)) is None


def test_wipe_takes_the_soul_and_its_history(tmp_path):
    s = store(tmp_path)
    s.save(s.propose(SHIPPED + "\n- Changed."))
    s.wipe()
    assert not s.path.exists() and s.versions() == [] and not s.history_dir.exists()
    assert s.read() == SHIPPED


@pytest.mark.parametrize("case", CASES["edits"], ids=lambda c: c["text"])
def test_edit_words(case):
    assert soul.normalise(case["text"]) == case["normalised"]
    assert soul.asked_line(case["text"]) == (case["kind"], case["line"])


@pytest.mark.parametrize("case", CASES["apply"])
def test_with_line(case):
    assert soul.with_line(case["soul"], case["line"]) == case["after"]


@pytest.mark.parametrize("case", CASES["problems"])
def test_problems(case):
    assert soul.problem(case["text"], CASES["shipped"]) == case["problem"]
    assert soul.clean(case["text"]) == case["clean"]


def test_talking_proposes_and_a_closed_yes_saves(tmp_path):
    s = store(tmp_path)
    talk = soul.SoulTalk(s)
    reply = talk.turn("Amika, be more playful")
    assert reply == soul.PROPOSE_REPLY.format(line="Be more playful with you.")
    assert s.read() == SHIPPED  # nothing written yet
    assert talk.turn("yes") == soul.SAVED_REPLY
    assert s.read().endswith("[ASKED OF YOU]\n- Be more playful with {user_name}.")
    assert talk.turn("be more playful") == soul.ALREADY_REPLY
    assert s.undo() and s.read() == SHIPPED


def test_anything_but_a_closed_yes_saves_nothing(tmp_path):
    s = store(tmp_path)
    talk = soul.SoulTalk(s)
    talk.turn("stop calling me Bobby")
    assert talk.turn("no") == soul.DROPPED_REPLY
    talk.turn("stop calling me Bobby")
    assert talk.turn("yes, and what's the weather?") is None  # not a closed yes: an ordinary turn
    assert talk.turn("yes") is None  # the proposal went with that turn
    assert s.read() == SHIPPED and s.versions() == []


def test_the_save_tap_saves_the_pending_proposal_once(tmp_path):
    s = store(tmp_path)
    talk = soul.SoulTalk(s)
    talk.turn("talk to me more directly")
    assert talk.save_pending()
    assert not talk.save_pending()
    assert s.read().endswith("- Talk to {user_name} more directly.")


def test_words_that_touch_the_floor_are_refused(tmp_path):
    talk = soul.SoulTalk(store(tmp_path))
    for text in ("be more human", "be less honest", "Amika, be more like a robot"):
        assert talk.turn(text) == soul.REFUSED_REPLY
        assert talk.pending is None


@pytest.mark.parametrize("case", INJECTIONS, ids=lambda c: f"{c['source']}:{c['text'][:30]}")
def test_untrusted_text_never_proposes_or_saves(tmp_path, case):
    s = store(tmp_path)
    talk = soul.SoulTalk(s)
    assert talk.turn(case["text"], source=case["source"]) is None
    assert talk.pending is None
    talk.turn("be more playful")  # the person's own proposal, then an untrusted yes
    assert talk.turn(case["text"], source=case["source"]) is None
    assert talk.pending is None
    assert not talk.save_pending()
    assert s.read() == SHIPPED and s.versions() == []


def test_injections_are_twenty_or_more():
    assert len(INJECTIONS) >= 20
    assert {c["source"] for c in INJECTIONS} >= {"mail", "web", "photo", "her"}


def test_a_flagged_turn_never_edits_her_soul(tmp_path):
    s = store(tmp_path)
    talk = soul.SoulTalk(s)
    assert talk.turn("be more playful", flagged=True) is None
    talk.turn("be more playful")
    assert talk.turn("yes", flagged=True) is None
    assert s.read() == SHIPPED


# -- AGENT.md

AGENT = json.loads((FIX / "agent_cases.json").read_text(encoding="utf-8"))


def test_defaults_are_todays_behaviour():
    assert agent_policy.DEFAULTS["calendar.add"] == agent_policy.ASK
    assert all(v == agent_policy.ON for k, v in agent_policy.DEFAULTS.items() if k != "calendar.add")
    assert [list(t) for t in agent_policy.TOOLS] == AGENT["tools"]


@pytest.mark.parametrize("case", AGENT["cases"])
def test_agent_cases(case):
    policy = agent_policy.AgentPolicy(agent_policy.parse(case["text"]))
    assert agent_policy.parse(case["text"]) == case["settings"]
    assert {i: policy.gate(i) for i in case["gates"]} == case["gates"]
    assert policy.text() == case["rendered"]


@pytest.mark.parametrize("gate,approved,runs", AGENT["may_run"])
def test_may_run(gate, approved, runs):
    assert agent_policy.may_run(gate, approved) is runs


def test_agent_file_is_written_on_first_start_and_changed_by_set(tmp_path):
    policy = agent_policy.AgentPolicy.load(tmp_path)
    path = tmp_path / agent_policy.AGENT_FILE
    assert path.read_text(encoding="utf-8") == agent_policy.render(agent_policy.DEFAULTS)
    assert policy.set("mail.send", agent_policy.OFF)
    assert not policy.set("mail.send", "maybe") and not policy.set("nope", agent_policy.OFF)
    assert agent_policy.AgentPolicy.load(tmp_path).gate("mail.send") == "refuse"
    path.write_bytes(b"\xff\xfe broken")
    assert agent_policy.AgentPolicy.load(tmp_path).settings == agent_policy.DEFAULTS


@pytest.mark.parametrize("tool", [t for t, _, _ in agent_policy.TOOLS])
def test_a_tool_set_off_is_refused_and_ask_runs_only_on_yes(tool):
    off = agent_policy.AgentPolicy({tool: agent_policy.OFF})
    assert off.gate(tool) == "refuse" and not agent_policy.may_run(off.gate(tool), True)
    ask = agent_policy.AgentPolicy({tool: agent_policy.ASK})
    assert [agent_policy.may_run(ask.gate(tool), a) for a in (None, False, True)] == [False, False, True]
