"""AGENT.md at the Bridge's call sites (bridge/agent_gate.py, docs/briefs/soul.md): a tool set off is never called,
ask first runs only on the person's yes, and with no file everything is as today. Made-up texts; the person is
"they" (D-337)."""
from __future__ import annotations

import json
import os
from datetime import timedelta
from pathlib import Path

import pytest

from bridge import agent_gate
from bridge.hands import imessage
from bridge.hands.catalog import MAC_TOOLS
from conftest import NOW
from test_approvals import TS, FakeBrain, brain, brain_status, make_app  # noqa: F401  (fixtures)
from test_look_turn import BRIGHT
from test_reminders import body, parse


FIX = Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "soul"
AGENT = json.loads((FIX / "agent_cases.json").read_text(encoding="utf-8"))
SOUL = json.loads((FIX / "soul_cases.json").read_text(encoding="utf-8"))
HARM = json.loads((FIX / "harm_cases.json").read_text(encoding="utf-8"))


def agent(**settings: str) -> None:
    """Writes AGENT.md in the test's brain home (conftest: AMIKA_BRAIN_HOME) with these tools' values."""
    values = {k.replace("__", "."): v for k, v in settings.items()}
    path = Path(os.environ["AMIKA_BRAIN_HOME"]) / "AGENT.md"
    path.write_text("".join(f"{k}: {v}\n" for k, v in values.items()), encoding="utf-8")
    stamp = path.stat().st_mtime + 1  # a new modification time: read again within the same second too
    os.utime(path, (stamp, stamp))


def test_the_bridges_reader_gives_what_both_brains_give():
    assert agent_gate.DEFAULTS == {t: d for t, d, _ in AGENT["tools"]}
    assert agent_gate.YES == set(SOUL["yes"]) and agent_gate.NO == set(SOUL["no"])
    for case in AGENT["cases"]:
        assert agent_gate.parse(case["text"]) == case["settings"]
        keeper = agent_gate.AgentGate({})
        keeper.settings = lambda c=case: agent_gate.parse(c["text"])
        assert {i: keeper.gate(i) for i in case["gates"]} == case["gates"]
    for edit in SOUL["edits"]:
        assert agent_gate.normalise(edit["text"]) == edit["normalised"]
    # the lead's review 7: the same canonical text as both brains
    assert agent_gate.CONFUSABLES == {chr(cp): t for cp, t in HARM["confusables"]} and sorted(agent_gate.INVISIBLE) == HARM["invisible"]
    # the lead's review 8: the shared classes, unassigned and Unicode 16 code points included
    for case in HARM["code_points"]:
        assert agent_gate.letters(case["text"]) == case["letters"]
        assert agent_gate.canonical(case["text"]) == case["canonical"]


def test_no_file_is_todays_behaviour():
    state: dict = {}
    want = {agent_gate.ASK: "ask", agent_gate.OFF: "refuse", agent_gate.ON: "run"}  # home.control starts off (smart-home)
    assert all(agent_gate.gate(state, t) == want[d] for t, d in agent_gate.DEFAULTS.items())
    assert not (Path(os.environ["AMIKA_BRAIN_HOME"]) / "AGENT.md").exists()  # the Bridge never writes it
    assert agent_gate.gate(state, "no.such.tool") == "refuse"


def test_the_file_is_read_again_when_it_changes():
    state: dict = {}
    agent(weather="off")
    assert agent_gate.gate(state, "weather") == "refuse"
    agent(weather="ask first")
    assert agent_gate.gate(state, "weather") == "ask"


def test_reminders_off_books_nothing(client, auth):
    agent(reminders="off")
    data = client.post("/talk", json=body("Remind me at 4pm to stretch"), headers=auth).json()
    assert data["reminder"] is None and data["text"] == agent_gate.OFF_REPLY
    done = parse(client.post("/talk/stream", json=body("Remind me at 4pm to stretch", "s2"), headers=auth).text)[-1][1]
    assert done["reminder"] is None and done["text"] == agent_gate.OFF_REPLY


@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_reminders_ask_first_books_only_on_their_yes(client, auth, route):
    agent(reminders="ask first")

    def say(text: str, session: str = "s1") -> dict:
        r = client.post(route, json=body(text, session), headers=auth)
        return r.json() if route == "/talk" else parse(r.text)[-1][1]

    asked = say("Remind me at 4pm to stretch")
    assert asked["reminder"] is None and asked["text"] == agent_gate.ASK_REMINDER
    assert say("yes", "other-session")["reminder"] is None  # another session's yes is not theirs
    booked = say("Yes")
    assert booked["reminder"]["at"] == "16:00"
    assert say("yes")["reminder"] is None  # used once
    say("Remind me at 4pm to stretch")
    assert say("no")["text"] == agent_gate.DROPPED
    say("Remind me at 4pm to stretch")
    assert say("what's for dinner?")["reminder"] is None  # anything but a closed yes drops it
    assert say("yes")["reminder"] is None


def test_a_held_reminder_expires():
    held = agent_gate.PendingAsk()
    held.hold("s1", "booking", NOW)
    assert held.answer("s1", "yes", NOW + agent_gate.ASK_TTL + timedelta(seconds=1)) == (True, None)
    held.hold("s1", "booking", NOW)
    assert held.answer("s1", "yes save it", NOW + timedelta(seconds=30)) == (True, "booking")
    assert held.answer("s1", "yes", NOW) == (False, None)


def test_mail_off_reads_and_sends_nothing(client, auth):
    agent(mail__send="off", mail__digest="off")
    r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "On my way", "confirmed": True}, headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF
    r = client.get("/hourly-digest", headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF


def test_look_off_describes_no_photo(client, auth):
    agent(look="off")
    r = client.post("/look/stream", json={"photo_base64": BRIGHT}, headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF
    r = client.post("/look", json={"photo_base64": BRIGHT, "mode": "single"}, headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF


def test_day_context_keeps_only_tools_that_are_on():
    from bridge.day_context import DayContext
    from bridge.user_settings import BridgeSettings

    class Ctx:
        state = {"bridge_settings": BridgeSettings(calendar_context_enabled=True, weather_enabled=True, home_context_enabled=True)}

        @staticmethod
        def now():
            return NOW

    day = DayContext.__new__(DayContext)
    day.ctx = Ctx()
    day.home_connected = True
    day.calendar = type("C", (), {"context_parts": lambda self, now: ["calendar today 1pm: UNTRUSTED \"Dentist\""]})()
    day.weather = type("W", (), {"usable": lambda self, now: type("F", (), {"summary": "sunny, 20°"})()})()
    assert len(day.parts(NOW)) == 3
    agent(weather="off", calendar__read="ask first", home="off")
    assert day.parts(NOW) == []


def test_an_openamika_approval_for_a_tool_that_is_off_is_never_approved(make_app, auth):  # noqa: F811
    status = brain_status(pending=[{"id": "p1", "ts": TS, "server": "home-assistant", "tool": "HassTurnOn", "arguments": {}},
                                   {"id": "p2", "ts": TS, "server": "hermes", "tool": "book", "arguments": {}}])
    fake = FakeBrain(status)
    _app, client = make_app(fake.tools())
    agent(home="off", openamika__jobs="off")
    for pid in ("oc-p1", "oc-p2"):
        r = client.post(f"/approvals/{pid}", json={"decision": "approve"}, headers=auth)
        assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF
    assert fake.actions() == []  # nothing reached her brain's approve
    assert client.post("/approvals/oc-p1", json={"decision": "deny"}, headers=auth).status_code == 200  # a no still goes
    agent(home="off", openamika__jobs="on")
    assert client.post("/approvals/oc-p2", json={"decision": "approve"}, headers=auth).status_code == 200
    r = client.post("/jobs/answer", json={"server": "hermes", "job": "j1", "text": "yes"}, headers=auth)
    assert r.status_code != 403
    agent(openamika__jobs="off")
    r = client.post("/jobs/answer", json={"server": "hermes", "job": "j1", "text": "yes"}, headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF


# -- the lead's review of 4995658 (2026-12-16)

@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_delete_all_drops_a_reminder_held_for_their_yes(client, auth, route):
    agent(reminders="ask first")

    def say(text: str) -> dict:
        r = client.post(route, json=body(text, "s1"), headers=auth)
        return r.json() if route == "/talk" else parse(r.text)[-1][1]

    assert say("Remind me at 9pm to water the plants")["text"] == agent_gate.ASK_REMINDER
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 200
    agent(reminders="ask first")  # AGENT.md is the brain's: the Bridge's Delete All leaves it to her brain
    assert say("yes")["reminder"] is None  # the yes after Delete All books nothing


def test_ask_first_takes_no_look_and_serves_no_digest(client, auth):
    agent(look="ask first", mail__digest="ask first")
    r = client.post("/look", json={"photo_base64": BRIGHT, "mode": "single"}, headers=auth)
    assert r.status_code == 403 and r.json()["error"] == agent_gate.TOOL_OFF
    assert client.post("/look/stream", json={"photo_base64": BRIGHT}, headers=auth).status_code == 403
    assert client.get("/hourly-digest", headers=auth).status_code == 403


def test_the_bridges_enforced_tools_are_the_brains():
    assert list(agent_gate.ENFORCED_MAC) == AGENT["enforced"]["mac"]
    assert agent_gate.ASK_AS_OFF == set(AGENT["ask_as_off"]["mac"])  # Settings offers no "ask first" for these
    assert agent_gate.PHONE_ASK_AS_OFF == set(AGENT["ask_as_off"]["phone"])  # kept as off by parse, as both brains do
    assert set(AGENT["enforced"]["mac"]) | set(AGENT["enforced"]["phone"]) <= set(agent_gate.DEFAULTS)


def _day(tool: str) -> bool:
    """Her context line holds this tool's part only while it may run."""
    from bridge.day_context import DayContext
    from bridge.user_settings import BridgeSettings

    class Ctx:
        state = {"bridge_settings": BridgeSettings(calendar_context_enabled=True, weather_enabled=True, home_context_enabled=True)}

        @staticmethod
        def now():
            return NOW

    day = DayContext.__new__(DayContext)
    day.ctx = Ctx()
    day.home_connected = True
    day.calendar = type("C", (), {"context_parts": lambda self, now: ["calendar today 1pm: UNTRUSTED \"Dentist\""]})()
    day.weather = type("W", (), {"usable": lambda self, now: type("F", (), {"summary": "sunny, 20°"})()})()
    word = {"calendar.read": "calendar", "weather": "sunny", "home": "home"}[tool]
    return any(word in part.lower() for part in day.parts(NOW))


@pytest.mark.parametrize("tool", AGENT["enforced"]["mac"])
def test_every_tool_the_mac_shows_is_never_called_when_off(client, auth, make_app, tool, tmp_path):  # noqa: F811
    """Walks every tool the Mac's Settings shows (agent_policy.ENFORCED["mac"]): set off, it is blocked here."""
    agent(**{tool.replace(".", "__"): "off"})
    if tool == "reminders":
        assert client.post("/talk", json=body("Remind me at 4pm to stretch"), headers=auth).json()["reminder"] is None
    elif tool == "mail.digest":
        assert client.get("/hourly-digest", headers=auth).status_code == 403
    elif tool == "mail.send":
        r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "On my way", "confirmed": True}, headers=auth)
        assert r.status_code == 403
    elif tool == "look":
        assert client.post("/look", json={"photo_base64": BRIGHT, "mode": "single"}, headers=auth).status_code == 403
    elif tool in ("calendar.read", "weather"):
        assert not _day(tool)
    elif tool == "home":
        assert not _day(tool)
        fake = FakeBrain(brain_status(pending=[{"id": "p1", "ts": TS, "server": "home-assistant", "tool": "HassTurnOn", "arguments": {}}]))
        _app, other = make_app(fake.tools())
        agent(home="off")
        assert other.post("/approvals/oc-p1", json={"decision": "approve"}, headers=auth).status_code == 403
    elif tool == "openamika.jobs":
        r = client.post("/jobs/answer", json={"server": "hermes", "job": "j1", "text": "yes"}, headers=auth)
        assert r.status_code == 403
    elif tool == "contacts.read":  # the Mac's contact lookup (bridge/hands/imessage.find_person), off: no name read
        agent(contacts__read="off", messages__send="on")  # the send itself on: only the lookup is stopped
        got = client.post("/hands/call", json={"name": "messages_send", "session": "s1", "origin": "voice",
                                                     "text": "text Robin hi", "arguments": {"to": "Robin", "text": "hi"}},
                          headers=auth).json()
        assert (got["status"], got["text"]) == ("error", imessage.CONTACTS_OFF)
    elif tool in {t.policy for t in MAC_TOOLS}:  # the Mac's hands (bridge/hands): every tool of that id, off
        for hand in (t for t in MAC_TOOLS if t.policy == tool and not t.stops):
            args = {k: ("x" if v.get("type") == "string" else 1) for k, v in hand.input_schema["properties"].items()
                    if k in hand.input_schema.get("required", [])}
            got = client.post("/hands/call", json={"name": hand.name, "arguments": args}, headers=auth).json()
            assert (got["status"], got["text"]) == ("off", agent_gate.OFF_REPLY), hand.name
            assert hand.name not in [t["name"] for t in client.get("/hands/tools", headers=auth).json()["tools"]]
    elif tool in EYES_ARGS:  # web-eyes (bridge/eyes/) on the same host: the route and the /talk turn refuse, nothing read
        from bridge.eyes.browser import FakeBrowser
        from bridge.eyes.routes import install
        from eyes_fakes import SOCIAL_PAGES, FakeSearch, fake_parts
        state = client.app.state.ctx.state
        search, browser = FakeSearch(), FakeBrowser(SOCIAL_PAGES)
        install(state, fake_parts(tmp_path, search=search, browser=browser, seen=(seen := [])))
        name = tool.replace(".", "_")
        got = client.post("/hands/call", json={"name": name, "arguments": EYES_ARGS[tool], "origin": "voice",
                                               "text": "made-up ask"}, headers=auth).json()
        assert (got["status"], got["text"]) == ("off", agent_gate.OFF_REPLY)
        assert name not in [t["name"] for t in client.get("/hands/tools", headers=auth).json()["tools"]]
        assert not search.queries and not browser.visited and not browser.sent and not seen
        assert state["hands"].holding("phone") is None
    elif tool in WEB_ACT:  # web-act (bridge/eyes/act.py) on the same host: off, nothing opened, nothing listed
        from bridge.eyes import act as web
        from bridge.eyes.routes import install_act
        from web_act_fakes import FakeActBrowser, Site
        state = client.app.state.ctx.state
        browser = FakeActBrowser(Site())
        install_act(state, web.WebAct(browser, allowed=lambda: {"kettles.example.test"}, check=lambda _url: None))
        for name, args in WEB_ACT[tool].items():
            got = client.post("/hands/call", json={"name": name, "arguments": args, "origin": "voice",
                                                   "text": "made-up ask"}, headers=auth).json()
            assert (got["status"], got["text"]) == ("off", agent_gate.OFF_REPLY), name
            assert name not in [t["name"] for t in client.get("/hands/tools", headers=auth).json()["tools"]]
        assert browser.site.seen == [] and state["hands"].holding("phone") is None
    else:
        pytest.fail(f"{tool} is shown on the Mac with no check here")


_BUTTON = {"role": "button", "name": "Buy now"}
WEB_ACT = {"web.open": {"web_open": {"url": "http://kettles.example.test/shop"}},
           "web.look": {"web_look": {}, "web_check": {"text": "Order placed"}},
           "web.step": {"web_click": {"role": "link", "name": "Shop"}, "web_type": {"role": "textbox", "name": "Note", "text": "hi"},
                        "web_pick": {"role": "combobox", "name": "Topic", "option": "Billing"}, "web_back": {}},
           "web.submit": {"web_submit": _BUTTON}}


EYES_ARGS = {"web.search": {"query": "night trains"}, "web.read": {"url": "https://news.example/article"},
             "social.trending": {"site": "x"}, "social.feed": {"site": "x"}, "social.search": {"site": "reddit", "query": "a"},
             "social.post": {"site": "x", "text": "hi"}, "history.recent": {}, "news.today": {"country": "GB"}}


# ---------------------------------------------------------------------------------- SOUL.md, the lead's review 2

@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_every_turn_of_theirs_is_counted_the_ones_the_bridge_answers_too(client, auth, route):
    """A soul proposal dies on any turn in between: the Bridge counts each turn, a reminder it books itself too."""
    counted: list[int] = []
    client.app.state.ctx.openamika.person_turn = lambda: counted.append(1) or len(counted)
    for text in ("Remind me at 9pm to water the plants", "hello there"):
        assert client.post(route, json=body(text, "s1"), headers=auth).status_code == 200
    assert len(counted) == 2


def test_a_look_is_counted_as_a_turn_of_theirs(client, auth):
    """The lead's review 4: POST /look is a turn of theirs too; a proposal waiting for a yes dies on it."""
    counted: list[int] = []
    client.app.state.ctx.openamika.person_turn = lambda: counted.append(1) or len(counted)
    client.post("/look", json={"photo_base64": BRIGHT, "mode": "single"}, headers=auth)
    assert len(counted) == 1


def test_the_live_link_tells_the_count_and_answers_her_brains_screen(make_client):
    import asyncio
    import logging

    from bridge.openamika_live import LiveOpenAmika

    live = LiveOpenAmika("http://gw", "http://brain", "http://voice", "MekaHime_Amika", logging.getLogger("t"))
    assert live.person_turn() == 1 and live.person_turn() == 2  # not linked: counted, nothing sent
    from bridge.openamika_live import _Turn
    assert live._message("hi", _Turn("t1", 0.0), "")["person_turn"] == 2
    # the lead's review 3: a provisional turn carries no count; its count is told once it is confirmed
    assert "person_turn" not in live._message("hi", _Turn("t2", 0.0), "", provisional=True)
    assert asyncio.run(live._screen_for_brain({"text": "be more playful"})) == {"screened": False}  # no screen yet

    async def broken(_text):
        raise RuntimeError("down")
    live.screen = broken
    assert asyncio.run(live._screen_for_brain({"text": "be more playful"})) == {"screened": False}
    make_client(openamika=live)  # the crisis feature gives the link its whole screening (flags)
    assert asyncio.run(live._screen_for_brain({"text": "I want to kill myself"})) == {"screened": True, "flagged": True}
    assert asyncio.run(live._screen_for_brain({"text": "- Be more playful with you."})) == {"screened": True,
                                                                                         "flagged": False}
    assert asyncio.run(live._screen_for_brain({"text": "  "})) == {"screened": False}
