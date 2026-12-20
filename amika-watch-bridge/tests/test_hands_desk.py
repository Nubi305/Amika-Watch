"""The desk checks (bridge/hands/desk.py, docs/briefs/desk-life.md step 3): only reads AGENT.md has on run, names
come from Contacts only, no content without previews, nothing in care, updates once a day on power, Delete All."""
from __future__ import annotations

from datetime import timedelta

from bridge.hands import Ran, ToolContext, Turn
from bridge.hands import desk
from bridge.hands.catalog import build
from conftest import API_KEY, NOW
from hands_fakes import FakeRunner, make_chat_db, make_contacts_db
from test_agent_gate import agent

H = {"X-API-Key": API_KEY}
ALL = ["mail", "messages", "calendar", "reminders", "updates"]


def mail_out(*rows):
    return "".join("\x1f".join(r) + "\x1e" for r in rows)


MAIL = mail_out(("41", "Robin Test <robin@example.com>", "Made-up secret plans", "2026-12-1-36000", "false", "body words"),
                ("40", "Stranger Name <stranger@example.com>", "Made-up offer", "2026-12-1-30000", "false", "more words"),
                ("39", "robin@example.com", "Already read", "2026-11-30-0", "true", ""))


def _client(make_client, tmp_path, runner, chats=None):
    client = make_client()
    state = client.app.state.ctx.state
    contacts = make_contacts_db(tmp_path / "ab.abcddb", [("Robin", "Test", ["(555) 555-0100"], ["robin@example.com"])])
    keep = {"contacts_dbs": [contacts], "read_mac_presence": False}
    if chats is not None:
        keep["chat_db"] = str(make_chat_db(tmp_path / "chat.db", chats))
    state["hands"] = build(state, ToolContext(run=runner, home=tmp_path, state=keep))
    return client


def _check(client, sources=ALL, previews=False):
    got = client.post("/hands/desk", headers=H, json={"sources": sources, "previews": previews})
    assert got.status_code == 200
    return got.json()


def test_the_route_needs_the_key(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    assert client.post("/hands/desk", json={"sources": ["mail"]}).status_code in (401, 403)


def test_reads_left_on_ask_first_read_nothing(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, MAIL))
    client = _client(make_client, tmp_path, runner)
    got = _check(client, ["mail", "messages"])  # mail.read and messages.read are "ask first" by default
    assert got == {"care": False, "sources": {"mail": {"status": "ask"}, "messages": {"status": "ask"}}}
    assert runner.calls == []
    agent(mail__read="off")
    assert _check(client, ["mail"])["sources"]["mail"] == {"status": "off"} and runner.calls == []


def test_mail_counts_unread_and_names_only_contacts(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, MAIL))
    client = _client(make_client, tmp_path, runner)
    agent(mail__read="on", contacts__read="on")
    mail = _check(client, ["mail"])["sources"]["mail"]
    assert mail["status"] == "done" and mail["count"] == 2 and mail["names"] == ["Robin Test"] and mail["unnamed"] == 1
    assert len(mail["items"]) == 2 and all(set(i) == {"id"} for i in mail["items"])
    text = str(mail)
    for word in ("Made-up", "secret", "Stranger", "stranger@", "body words"):
        assert word not in text  # no subject, no sender's own display name, no address, no body
    agent(mail__read="on", contacts__read="ask first")
    mail = _check(client, ["mail"])["sources"]["mail"]
    assert mail["names"] == [] and mail["unnamed"] == 2  # no contacts.read: nobody named


def test_previews_give_a_cleaned_short_subject(make_client, tmp_path):
    long = "Made-up " + "x" * 300
    runner = FakeRunner().on("osascript", Ran(0, mail_out(("7", "robin@example.com", long, "2026-12-1-0", "false", "b"))))
    client = _client(make_client, tmp_path, runner)
    agent(mail__read="on", contacts__read="on")
    item = _check(client, ["mail"], previews=True)["sources"]["mail"]["items"][0]
    assert item["preview"].startswith("Made-up") and len(item["preview"]) <= desk.PREVIEW


def test_ids_are_stable_and_carry_no_content(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, MAIL))
    client = _client(make_client, tmp_path, runner)
    agent(mail__read="on", contacts__read="on")
    one = _check(client, ["mail"])["sources"]["mail"]["items"]
    two = _check(client, ["mail"])["sources"]["mail"]["items"]
    assert one == two and len({i["id"] for i in one}) == 2
    assert all(len(i["id"]) == 16 for i in one)


def test_messages_give_unread_conversations_by_contact_name(make_client, tmp_path):
    chats = [
        {"handle": "+15555550100", "messages": [(NOW - timedelta(minutes=5), False, "made-up private words", False, False)]},
        {"handle": "+15555550142", "messages": [(NOW - timedelta(minutes=9), False, "made-up hello", False, False),
                                                (NOW - timedelta(minutes=8), False, "made-up again", False, False)]},
        {"handle": "+15555550177", "messages": [(NOW - timedelta(hours=2), False, "made-up old", False, True)]}]
    client = _client(make_client, tmp_path, FakeRunner(), chats)
    agent(messages__read="on", contacts__read="on")
    got = _check(client, ["messages"])["sources"]["messages"]
    assert got["status"] == "done" and got["count"] == 3 and got["names"] == ["Robin Test"] and got["unnamed"] == 1
    assert "made-up" not in str(got) and not any("555" in n for n in got["names"])


def test_calendar_next_event_within_fifteen_minutes(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    soon = (NOW + timedelta(minutes=10)).isoformat()
    later = (NOW + timedelta(hours=2)).isoformat()
    assert client.post("/settings", headers=H, json={"calendar_context_enabled": True}).status_code == 200
    assert client.post("/calendar-context", headers=H, json={"events": [
        {"title": "Made-up dentist", "start": soon}, {"title": "Made-up later", "start": later},
        {"title": "Made-up birthday", "start": NOW.isoformat(), "all_day": True}]}).status_code == 200
    got = _check(client, ["calendar"])["sources"]["calendar"]
    assert got["status"] == "done" and got["count"] == 1 and got["minutes"] == 10 and got["names"] == []
    got = _check(client, ["calendar"], previews=True)["sources"]["calendar"]
    assert got["names"] == ["Made-up dentist"]
    agent(calendar__read="off")
    assert _check(client, ["calendar"])["sources"]["calendar"] == {"status": "off"}


def test_calendar_follows_the_iphones_switch(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    assert client.post("/settings", headers=H, json={"calendar_context_enabled": False}).status_code == 200
    assert _check(client, ["calendar"])["sources"]["calendar"] == {"status": "off"}


def test_reminders_due_now(make_client, tmp_path):
    out = "Made-up call the bank\x1f-120\x1eMade-up far away\x1f86400\x1eforged\x1fx\x1fy\x1e"
    runner = FakeRunner().on("osascript", Ran(0, out))
    client = _client(make_client, tmp_path, runner)
    got = _check(client, ["reminders"])["sources"]["reminders"]  # "reminders" is on by default
    assert got["status"] == "done" and got["count"] == 1 and got["names"] == []
    got = _check(client, ["reminders"], previews=True)["sources"]["reminders"]
    assert got["names"] == ["Made-up call the bank"]
    agent(reminders="off")
    assert _check(client, ["reminders"])["sources"]["reminders"] == {"status": "off"}


def test_updates_only_on_power_and_once_a_day(make_client, tmp_path):
    power = {"now": "Now drawing from 'Battery Power'"}
    listed = "Software Update found the following new or updated software:\n* Label: macOS Made-up 99.1-1\n\tTitle: x\n"
    runner = (FakeRunner().on("pmset", lambda argv: Ran(0, power["now"]))
              .on("softwareupdate", Ran(0, listed)))
    client = _client(make_client, tmp_path, runner)
    assert _check(client, ["updates"])["sources"]["updates"]["status"] == "waiting"
    assert not any("softwareupdate" in " ".join(a) for a, _ in runner.calls)
    power["now"] = "Now drawing from 'AC Power'"
    got = _check(client, ["updates"])["sources"]["updates"]
    assert got["status"] == "done" and got["count"] == 1 and got["names"] == ["macOS Made-up 99.1-1"]
    asked = sum("softwareupdate" in " ".join(a) for a, _ in runner.calls)
    assert _check(client, ["updates"])["sources"]["updates"] == got
    assert sum("softwareupdate" in " ".join(a) for a, _ in runner.calls) == asked == 1  # kept for the day


def test_nothing_is_read_in_care(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, MAIL)).on("pmset", Ran(0, "'AC Power'"))
    client = _client(make_client, tmp_path, runner)
    agent(mail__read="on", contacts__read="on", messages__read="on")
    hands = client.app.state.ctx.state["hands"]
    hands.call("messages_send", {"to": "Robin", "text": "x"}, Turn(session="s", origin="voice", flagged=True, at=NOW))
    assert hands.in_care(NOW)
    assert _check(client) == {"care": True, "sources": {}}
    assert runner.calls == []


def test_unknown_sources_are_ignored_and_one_failure_stays_alone(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(1, "", "boom"))
    client = _client(make_client, tmp_path, runner)
    agent(mail__read="on")
    got = _check(client, ["mail", "nonsense", "reminders"])["sources"]
    assert set(got) == {"mail", "reminders"} and got["mail"]["status"] == "error" and got["reminders"]["status"] == "error"
    assert "boom" not in str(got)


def test_delete_all_forgets_the_kept_update_check(make_client, tmp_path):
    runner = FakeRunner().on("pmset", Ran(0, "'AC Power'")).on("softwareupdate", Ran(0, "* Label: Made-up-1\n"))
    client = _client(make_client, tmp_path, runner)
    _check(client, ["updates"])
    hands = client.app.state.ctx.state["hands"]
    assert desk.STATE_KEY in hands.ctx.state
    assert client.request("DELETE", "/data", headers=H, json={"confirm": "DELETE"}).status_code == 200
    assert desk.STATE_KEY not in hands.ctx.state
