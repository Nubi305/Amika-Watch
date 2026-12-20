"""The Mac's tools (bridge/hands): Messages, Mail, apps and files, Notes, capture, presence. Fakes only: a made-up
chat.db and Contacts database, stubbed osascript / mdfind / shortcuts / screencapture / ffmpeg / ioreg."""
from __future__ import annotations

import json
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

from bridge import agent_gate
from bridge.hands import Hands, PermissionMissing, Ran, ToolContext, ToolError, Turn
from bridge.hands import capture, imessage, macapps, mailapp, whereabouts
from bridge.hands.catalog import MAC_TOOLS, build, mac_registry
from hands_fakes import FakeProcess, FakeRunner, attributed, make_chat_db, make_contacts_db

T0 = datetime(2026, 3, 4, 15, 0, tzinfo=timezone.utc)


@pytest.fixture
def home(tmp_path):
    h = tmp_path / "home"
    h.mkdir()
    return h


def ctx_for(home: Path, runner=None, **state) -> ToolContext:
    state.setdefault("memo_settle_s", 0)
    return ToolContext(run=runner or FakeRunner(), now=lambda: T0, home=home, state=dict(state),
                       turn=Turn(session="phone", origin="voice", at=T0))


def osa_values(argv):
    """The values after osascript's script, each behind its fixed mark."""
    assert argv[:2] == ["/usr/bin/osascript", "-e"]
    assert all(v.startswith("x") for v in argv[3:])
    return [v[1:] for v in argv[3:]]


def voice(text="", **kw):
    return Turn(session="phone", text=text, origin=kw.pop("origin", "voice"), at=T0, **kw)


# ---- the catalog and AGENT.md ----

def test_every_mac_tool_is_gated_by_an_agent_md_id():
    ids = set(agent_gate.DEFAULTS)
    for tool in MAC_TOOLS:
        assert tool.policy in ids, tool.name
        assert tool.policy in agent_gate.ENFORCED_MAC, tool.name


def test_sending_and_capturing_default_to_ask_first():
    for tool in MAC_TOOLS:
        if tool.kind in ("send", "capture", "delete"):
            assert tool.confirm
            assert agent_gate.DEFAULTS[tool.policy] == agent_gate.ASK or tool.policy == "mail.send", tool.name


@pytest.mark.parametrize("tool", [t.name for t in MAC_TOOLS if not t.stops])
def test_each_tool_off_runs_nothing(tool, home, tmp_path):
    runner = FakeRunner()
    state = {"agent_home": tmp_path}
    policy = next(t.policy for t in MAC_TOOLS if t.name == tool)
    (tmp_path / "AGENT.md").write_text(f"{policy}: off\n", encoding="utf-8")
    hands = build(state, ctx_for(home, runner, read_mac_presence=False))
    reg_tool = hands.registry.get(tool)
    args = {k: ("x" if v.get("type") == "string" else 1) for k, v in reg_tool.input_schema["properties"].items()
            if k in reg_tool.input_schema.get("required", [])}
    out = hands.call(tool, args, voice())
    assert (out.status, out.text) == ("off", agent_gate.OFF_REPLY)
    assert runner.calls == []
    assert tool not in [t["name"] for t in hands.listing()]


@pytest.mark.parametrize("tool", [t.name for t in MAC_TOOLS if agent_gate.DEFAULTS[t.policy] == agent_gate.ASK and not t.stops])
def test_each_ask_first_tool_holds_by_default(tool, home, tmp_path):
    runner = FakeRunner()
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner))
    reg_tool = hands.registry.get(tool)
    args = {k: ("x" if v.get("type") == "string" else 1) for k, v in reg_tool.input_schema["properties"].items()
            if k in reg_tool.input_schema.get("required", [])}
    out = hands.call(tool, args, voice())
    if reg_tool.prepare is None:
        assert out.status == "held" and out.text.endswith("Say yes and I will.")
        assert runner.calls == []
    else:  # the target is looked up first (a read); nothing is sent, opened or run
        assert out.status in ("held", "error")
        assert not [c for c, _ in runner.calls if c[:2] == ["/usr/bin/shortcuts", "run"] or c[0] == "/usr/bin/open"
                    or (c[0] == "/usr/bin/osascript" and "send" in c[2])]


def test_mcp_listing_of_the_mac_tools_by_default(tmp_path, home):
    hands = build({"agent_home": tmp_path}, ctx_for(home))
    names = [t["name"] for t in hands.listing()]
    # Every tool AGENT.md does not have off: iphone_now starts off (docs/PHONE_EYES.md), so it is not listed.
    assert names == [t.name for t in MAC_TOOLS if t.name != "iphone_now"]
    for t in hands.listing():
        assert t["inputSchema"]["type"] == "object" and t["description"]


def test_web_eyes_tools_join_the_same_host(tmp_path, home):
    from bridge.hands import Result, Tool
    extra = Tool("web_search", "messages.read", "A made-up extra tool.", lambda a, c: Result("ok"))
    assert "web_search" in mac_registry([extra]).names()


# ---- Messages ----

@pytest.fixture
def messages_home(home):
    db = make_chat_db(home / "chat.db", [
        {"handle": "+15555550100", "messages": [
            (T0 - timedelta(hours=3), False, "are we still on for the made-up picnic", False, True),
            (T0 - timedelta(hours=2), True, "yes, noon", True, True),
            (T0 - timedelta(hours=1), False, "great \U0001F600 see you", True, False)]},
        {"handle": "robin@example.com", "display": None, "messages": [
            (T0 - timedelta(days=1), False, "x" * 300, True, True)]},
    ])
    contacts = make_contacts_db(home / "ab.abcddb", [("Sam", "Example", ["(555) 555-0100"], []),
                                                     ("Robin", "Test", [], ["robin@example.com"]),
                                                     ("Sam", "Other", ["+1 555 555 0199"], [])])
    return home, db, contacts


def test_decode_body_lengths():
    for text in ["hi", "é" * 70, "y" * 300, "z" * 70000]:
        assert imessage.decode_body(attributed(text)) == text
    assert imessage.decode_body(b"no string here") is None
    assert imessage.decode_body(None) is None
    assert imessage.decode_body(attributed("abc")[:-30]) is None or True  # cut short: never raises


def test_messages_recent(messages_home):
    home, db, contacts = messages_home
    ctx = ctx_for(home, chat_db=db, contacts_dbs=[contacts])
    got = imessage.recent({"n": 5}, ctx)
    assert got.untrusted
    assert [c["with"] for c in got.data["chats"]] == ["Sam Example", "Robin Test"]
    assert got.data["chats"][0]["unread"] == 1
    assert "1 unread" in got.text


def test_recent_never_reads_a_number_or_address_aloud(home):
    """The lead's review of abc6bcb1, SHOULD 2: someone not in their contacts is said as that, and counted."""
    db = make_chat_db(home / "chat.db", [
        {"handle": "+15555550100", "messages": [(T0 - timedelta(hours=1), False, "made-up hi", False, True)]},
        {"handle": "+15555550142", "messages": [(T0 - timedelta(hours=2), False, "made-up hello", False, True)]},
        {"handle": "+15555550177", "messages": [(T0 - timedelta(hours=3), False, "made-up hey", False, True)]},
        {"handle": "stranger@example.com", "messages": [(T0 - timedelta(hours=4), False, "made-up note", False, True)]},
    ])
    contacts = make_contacts_db(home / "ab.abcddb", [("Sam", "Example", ["(555) 555-0100"], [])])
    got = imessage.recent({"n": 5}, ctx_for(home, chat_db=db, contacts_dbs=[contacts]))
    assert got.text == "Your latest conversations: Sam Example and three from people you haven't saved."
    said = json.dumps(got.data) + got.text
    assert "555" not in said and "stranger@" not in said
    assert [c["with"] for c in got.data["chats"]] == ["Sam Example", "a number not in your contacts",
                                                      "a number not in your contacts", "an address not in your contacts"]
    one = make_chat_db(home / "one.db", [
        {"handle": "+15555550100", "messages": [(T0 - timedelta(hours=1), False, "made-up hi", False, True)]},
        {"handle": "+15555550142", "messages": [(T0 - timedelta(hours=2), False, "made-up hello", False, True)]}])
    got = imessage.recent({}, ctx_for(home, chat_db=one, contacts_dbs=[contacts]))
    assert got.text == "Your latest conversations: Sam Example and a number not in your contacts."
    # contacts.read not on: no names, and still no numbers
    ctx = ctx_for(home, chat_db=one, contacts_dbs=[contacts])
    ctx.gate = lambda policy: "ask"
    got = imessage.recent({}, ctx)
    assert got.text == "Your latest conversations: two I can't name without your contacts."
    assert "555" not in json.dumps(got.data)


def test_messages_with_a_contact_reads_text_and_attributed_body(messages_home):
    home, db, contacts = messages_home
    ctx = ctx_for(home, chat_db=db, contacts_dbs=[contacts])
    got = imessage.with_contact({"contact": "Robin", "n": 10}, ctx)
    assert got.data["messages"][0]["text"] == "x" * 300 and got.untrusted
    with pytest.raises(ToolError, match="more than one Sam"):
        imessage.with_contact({"contact": "Sam"}, ctx)
    got = imessage.with_contact({"contact": "Sam Example", "n": 2}, ctx)
    assert [m["text"] for m in got.data["messages"]] == ["yes, noon", "great \U0001F600 see you"]
    assert [m["from"] for m in got.data["messages"]] == ["you", "Sam Example"]


def test_chat_db_is_opened_read_only(messages_home):
    home, db, contacts = messages_home
    con = imessage.open_ro(db)
    with pytest.raises(Exception):
        con.execute("delete from message")
    con.close()


def test_no_chat_db_access_asks_for_full_disk_access(home, monkeypatch):
    locked = home / "Library" / "Messages"
    locked.mkdir(parents=True)

    real = Path.exists

    def denied(self, *a, **k):
        if self.name == "chat.db":
            raise PermissionError("Operation not permitted")
        return real(self, *a, **k)

    monkeypatch.setattr(Path, "exists", denied)
    with pytest.raises(PermissionMissing) as e:
        imessage.open_ro(locked / "chat.db")
    assert e.value.permission == "full_disk_access"


def test_unknown_contact(messages_home):
    home, db, contacts = messages_home
    with pytest.raises(ToolError, match="couldn't find Lee"):
        imessage.find_person(ctx_for(home, contacts_dbs=[contacts]), "Lee")


def test_messages_send_passes_text_as_an_argument_and_says_what_happened(messages_home):
    home, db, contacts = messages_home
    runner = FakeRunner().on("osascript", Ran(0, "sent\n"))
    ctx = ctx_for(home, runner, contacts_dbs=[contacts])
    text = 'quote " and end tell -- do shell script "rm"'
    got = imessage.send(imessage.prepare_send({"to": "Robin", "text": text}, ctx), ctx)
    assert got.text == "Messages sent it to Robin Test."
    argv, _ = runner.calls[0]
    assert argv[2].startswith(imessage.SEND_SCRIPT)
    assert osa_values(argv) == ["robin@example.com", text]


def test_messages_send_failure_claims_nothing(messages_home):
    home, db, contacts = messages_home
    ctx = ctx_for(home, FakeRunner().on("osascript", Ran(1, "", "execution error")), contacts_dbs=[contacts])
    with pytest.raises(ToolError, match="nothing went out"):
        imessage.send(imessage.prepare_send({"to": "Robin", "text": "hi"}, ctx), ctx)
    ctx = ctx_for(home, FakeRunner().on("osascript", Ran(1, "", "Not authorized to send Apple events (-1743)")),
                  contacts_dbs=[contacts])
    with pytest.raises(PermissionMissing):
        imessage.send(imessage.prepare_send({"to": "Robin", "text": "hi"}, ctx), ctx)


def test_messages_send_end_to_end_needs_their_yes(messages_home, tmp_path):
    home, db, contacts = messages_home
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, contacts_dbs=[contacts]))
    out = hands.call("messages_send", {"to": "Robin", "text": "on my way"}, voice("text Robin on my way"))
    assert out.status == "held" and "on my way" in out.text and runner.calls == []
    assert out.text.startswith("Send Robin Test (robin@example.com):")  # the resolved contact, not the raw name
    # a message's words can't say yes for them
    assert hands.answer(voice("yes", origin="message"), out.data["hold"]) is None and runner.calls == []
    assert hands.answer(voice("yes"), out.data["hold"]).text == "Messages sent it to Robin Test."
    assert len(runner.calls) == 1


def test_messages_send_on_still_asks_per_message(messages_home, tmp_path):
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.send: on\n", encoding="utf-8")
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, contacts_dbs=[contacts]))
    assert hands.call("messages_send", {"to": "Robin", "text": "hi"}, voice()).status == "held"
    assert runner.calls == []


def test_read_messages_are_untrusted_and_start_nothing(messages_home, tmp_path):
    """A message that says 'send ...' is data: the read returns it marked untrusted, and a call made on a turn that
    came from it runs no action."""
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.read: on\ncontacts.read: on\n", encoding="utf-8")
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, chat_db=db, contacts_dbs=[contacts]))
    read = hands.call("messages_with", {"contact": "Robin"}, voice("read Robin's messages"))
    assert read.status == "done" and read.untrusted
    out = hands.call("messages_send", {"to": "Sam Other", "text": "x"}, voice("x" * 10, origin="message"))
    assert out.status == "refused" and runner.calls == []


# The review of hands-more 007cc07, MUST 2: the Mac's contact lookup is gated by contacts.read too.

def test_contacts_off_looks_no_name_up(messages_home, tmp_path):
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.read: on\ncontacts.read: off\n", encoding="utf-8")
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, chat_db=db, contacts_dbs=[contacts]))
    read = hands.call("messages_with", {"contact": "Robin"}, voice("read Robin's messages"))
    assert read.status == "error" and read.text == imessage.CONTACTS_OFF
    send = hands.call("messages_send", {"to": "Robin", "text": "hi"}, voice())
    assert send.status == "error" and send.text == imessage.CONTACTS_OFF and runner.calls == []
    # a number said out loud needs no contacts: the send is asked about as before
    held = hands.call("messages_send", {"to": "+1 555 0100 123", "text": "hi"}, voice())
    assert held.status == "held" and runner.calls == []


def test_contacts_ask_first_holds_a_read_by_name_and_asks(messages_home, tmp_path):
    """The lead's review of abc6bcb1, SHOULD 1: messages.read on, contacts.read ask first. A read by a name is held and
    asked about ("Want me to look Robin up in your contacts?"), not refused; their yes looks up and reads."""
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.read: on\n", encoding="utf-8")  # contacts.read: ask first (default)
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, chat_db=db, contacts_dbs=[contacts]))
    read = hands.call("messages_with", {"contact": "Robin"}, voice("read Robin's messages"))
    assert read.status == "held" and read.text.startswith("Want me to look Robin up in your contacts and read")
    got = hands.answer(voice("yes"), read.data["hold"])
    assert got.status == "done" and got.data["with"] == "Robin Test"
    # a send is always asked about: the ask names who she found, and nothing goes until their yes (a new host: the
    # read above was untrusted content, after which this session's calls act on nothing)
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner, chat_db=db, contacts_dbs=[contacts]))
    out = hands.call("messages_send", {"to": "Robin", "text": "hi"}, voice())
    assert out.status == "held" and "Robin Test" in out.text and runner.calls == []
    assert hands.answer(voice("yes"), out.data["hold"]).text == "Messages sent it to Robin Test."


def _held_read(messages_home, tmp_path, agent_md="messages.read: on\n"):
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text(agent_md, encoding="utf-8")
    hands = build({"agent_home": tmp_path}, ctx_for(home, FakeRunner(), chat_db=db, contacts_dbs=[contacts]))
    read = hands.call("messages_with", {"contact": "Robin"}, voice("read Robin's messages"))
    assert read.status == "held"
    return hands, read.data["hold"]


def test_contacts_ask_first_no_or_no_answer_looks_nothing_up(messages_home, tmp_path, monkeypatch):
    looked: list[int] = []
    real = imessage.load_people
    monkeypatch.setattr(imessage, "load_people", lambda ctx: looked.append(1) or real(ctx))
    hands, hold = _held_read(messages_home, tmp_path)
    assert hands.answer(voice("no"), hold).status == "dropped" and looked == []
    hands, hold = _held_read(messages_home, tmp_path)
    assert hands.answer(voice("tell me a joke"), hold) is None and looked == []  # anything else: dropped, silently
    assert hands.answer(voice("yes"), hold) is None and looked == []  # the hold is gone


def test_contacts_ask_first_follows_the_held_yes_rules(messages_home, tmp_path, monkeypatch):
    looked: list[int] = []
    real = imessage.load_people
    monkeypatch.setattr(imessage, "load_people", lambda ctx: looked.append(1) or real(ctx))
    # a flagged turn: nothing runs, and care starts
    hands, hold = _held_read(messages_home, tmp_path)
    assert hands.answer(voice("yes", flagged=True), hold).status == "refused" and looked == []
    # another turn's words (a message) can't say yes; the hold stays for theirs
    hands, hold = _held_read(messages_home, tmp_path)
    assert hands.answer(voice("yes", origin="message"), hold) is None and looked == []
    # a late yes
    hands, hold = _held_read(messages_home, tmp_path)
    late = Turn(session="phone", text="yes", origin="voice", at=T0 + agent_gate.ASK_TTL + timedelta(seconds=1))
    assert hands.answer(late, hold) is None and looked == []
    # Delete All
    hands, hold = _held_read(messages_home, tmp_path)
    hands.forget()
    assert hands.answer(voice("yes"), hold) is None and looked == []
    # contacts.read set to off while it waited: their yes looks nothing up
    hands, hold = _held_read(messages_home, tmp_path)
    (tmp_path / "AGENT.md").write_text("messages.read: on\ncontacts.read: off\n", encoding="utf-8")
    agent_gate_stamp(tmp_path)
    got = hands.answer(voice("yes"), hold)
    assert got.text == imessage.CONTACTS_OFF and looked == []


def agent_gate_stamp(home: Path) -> None:
    import os
    path = home / "AGENT.md"
    stamp = path.stat().st_mtime + 1  # a new modification time: read again within the same second too
    os.utime(path, (stamp, stamp))


def test_contacts_on_reads_by_name_at_once_and_a_number_never_asks(messages_home, tmp_path):
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.read: on\ncontacts.read: on\n", encoding="utf-8")
    hands = build({"agent_home": tmp_path}, ctx_for(home, FakeRunner(), chat_db=db, contacts_dbs=[contacts]))
    assert hands.call("messages_with", {"contact": "Robin"}, voice()).status == "done"
    (tmp_path / "AGENT.md").write_text("messages.read: on\n", encoding="utf-8")
    agent_gate_stamp(tmp_path)
    got = hands.call("messages_with", {"contact": "robin@example.com"}, voice())
    assert got.status == "done"  # an address needs no lookup: contacts.read is not asked


def test_contacts_ask_first_read_held_for_yes_looks_up_after_it(messages_home, tmp_path):
    home, db, contacts = messages_home
    (tmp_path / "AGENT.md").write_text("messages.read: ask first\n", encoding="utf-8")
    hands = build({"agent_home": tmp_path}, ctx_for(home, FakeRunner(), chat_db=db, contacts_dbs=[contacts]))
    out = hands.call("messages_with", {"contact": "Robin"}, voice("read Robin's messages"))
    assert out.status == "held" and out.text.startswith("Want me to look Robin up in your contacts and read")  # one question
    assert hands.answer(voice("yes"), out.data["hold"]).status == "done"


# ---- Mail ----

def mail_out(*rows):
    return "".join("\x1f".join(r) + "\x1e" for r in rows)


def test_mail_unread_and_errors(home):
    assert mailapp.unread({}, ctx_for(home, FakeRunner().on("osascript", Ran(0, "4\n")))).text == "4 unread in your inbox."
    assert mailapp.unread({}, ctx_for(home, FakeRunner().on("osascript", Ran(0, "0")))).text == "No unread mail."
    with pytest.raises(PermissionMissing):
        mailapp.unread({}, ctx_for(home, FakeRunner().on("osascript", Ran(1, "", "(-1743)"))))
    with pytest.raises(ToolError):
        mailapp.unread({}, ctx_for(home, FakeRunner().on("osascript", Ran(1, "", "boom"))))


def test_mail_latest_passes_filters_as_arguments(home):
    out = mail_out(("41", "Pat Example <pat@example.com>", "Made-up invoice", "2026-3-4-36000", "false", "Hello  there\nfriend"),
                   ("40", "news@example.com", "Weekly", "2026-3-3-0", "true", ""))
    runner = FakeRunner().on("osascript", Ran(0, out))
    got = mailapp.latest({"sender": "pat", "n": 3}, ctx_for(home, runner))
    assert got.untrusted and got.data["messages"][0] == {
        "id": 41, "from": "Pat Example <pat@example.com>", "subject": "Made-up invoice", "at": "2026-03-04T10:00:00",
        "unread": True, "preview": "Hello there friend"}
    assert "Pat Example: Made-up invoice" in got.text
    argv, _ = runner.calls[0]
    assert osa_values(argv) == ["pat", "", "3", "0"]


def test_mail_today_summary(home):
    out = mail_out(*[(str(i), f"Person {i % 3} <p{i % 3}@example.com>", "s", "2026-3-4-10", "false" if i < 2 else "true", "")
                     for i in range(4)])
    got = mailapp.today({}, ctx_for(home, FakeRunner().on("osascript", Ran(0, out))))
    assert got.text == "4 today, 2 unread. From Person 0, Person 1, Person 2."
    got = mailapp.today({}, ctx_for(home, FakeRunner().on("osascript", Ran(0, ""))))
    assert got.text == "Nothing new in your inbox today."


def test_mail_draft_opens_and_send_says_what_mail_reported(home):
    runner = FakeRunner().on("osascript", Ran(0, "drafted"))
    got = mailapp.draft({"message_id": 41, "text": "Thanks!"}, ctx_for(home, runner))
    assert "haven't sent" in got.text
    assert osa_values(runner.calls[0][0]) == ["41", "Thanks!", "0", ""]
    ready = {"message_id": 41, "text": "x", "recipients": ["pat@example.com"], "subject": "s"}
    with pytest.raises(ToolError, match="nothing went out"):
        mailapp.send(ready, ctx_for(home, FakeRunner().on("osascript", Ran(0, "drafted"))))
    assert mailapp.send(ready, ctx_for(home, FakeRunner().on("osascript", Ran(0, "sent")))).text == \
        "Mail sent your reply to pat@example.com."
    with pytest.raises(ToolError, match="hadn't checked"):
        mailapp.send({"message_id": 41, "text": "x"}, ctx_for(home, FakeRunner().on("osascript", Ran(0, "sent"))))


def test_mail_send_confirms_even_with_mail_send_on(home, tmp_path):
    runner = FakeRunner().on("osascript", lambda argv: Ran(0, "Pat <pat@example.com>\x1fMade-up plans\x1fpat@example.com\x1e")
                             if "sender of m" in argv[2] else Ran(0, "sent"))
    hands = build({"agent_home": tmp_path}, ctx_for(home, runner))
    assert agent_gate.DEFAULTS["mail.send"] == agent_gate.ON
    out = hands.call("mail_send", {"message_id": 1, "text": "ok"}, voice())
    assert out.status == "held" and len(runner.calls) == 1  # who it goes to, read off the reply Mail built
    assert out.text == "Send pat@example.com this reply about \u201cMade-up plans\u201d: \u201cok\u201d? Say yes and I will."
    assert hands.answer(voice("no"), out.data["hold"]).status == "dropped" and len(runner.calls) == 1


# ---- apps, Shortcuts, files, Notes ----

def test_open_app(home, tmp_path):
    apps = tmp_path / "Applications"
    (apps / "Safari.app").mkdir(parents=True)
    runner = FakeRunner().on("/usr/bin/open", Ran(0))
    ctx = ctx_for(home, runner, app_dirs=[apps])
    args = macapps.prepare_app({"name": "safari"}, ctx)
    assert args["path"] == str(apps / "Safari.app")
    assert macapps.open_app(args, ctx).text == "Safari is open."
    assert runner.calls[-1][0] == ["/usr/bin/open", str(apps / "Safari.app")]
    with pytest.raises(ToolError, match="couldn't find"):
        macapps.prepare_app({"name": "Nope"}, ctx)


def test_shortcut_only_one_they_have(home):
    runner = FakeRunner().on("shortcuts list", Ran(0, "Morning Lights\nLog Water\n")).on("shortcuts run", Ran(0, ""))
    got = macapps.run_shortcut({"name": "log water"}, ctx_for(home, runner))  # "on": looked up as it runs
    assert got.text == "Log Water ran." and runner.calls[-1][0] == ["/usr/bin/shortcuts", "run", "Log Water"]
    with pytest.raises(ToolError, match="don't have a shortcut"):
        macapps.run_shortcut({"name": "Erase Disk"}, ctx_for(home, runner))


def test_shortcut_input_goes_in_a_file_that_is_removed(home):
    seen = {}

    def run(argv):
        path = Path(argv[argv.index("--input-path") + 1])
        seen["path"], seen["text"] = path, path.read_text(encoding="utf-8")
        return Ran(0, "logged")

    runner = FakeRunner().on("shortcuts list", Ran(0, "Log Water\n")).on("shortcuts run", run)
    got = macapps.run_shortcut({"name": "Log Water", "input": "2 glasses"}, ctx_for(home, runner))
    assert seen["text"] == "2 glasses" and not seen["path"].exists()
    assert got.untrusted and got.data["output"] == "logged"


def test_files_search_and_open_only_what_was_found(home):
    docs = home / "Documents"
    docs.mkdir()
    for name in ("Made-up Budget.numbers", "Made-up Budget.pdf", "budget.command"):
        (docs / name).write_text("x")
    listing = "\n".join(str(docs / n) for n in ("Made-up Budget.numbers", "Made-up Budget.pdf", "budget.command"))
    listing += f"\n{home}/Library/Caches/budget.txt\n{home}/.hidden/budget.txt"
    runner = FakeRunner().on("mdfind", Ran(0, listing)).on("/usr/bin/open", Ran(0))
    ctx = ctx_for(home, runner)
    got = macapps.search_files({"name": "budget", "kind": "pdf"}, ctx)
    assert [f["name"] for f in got.data["files"]] == ["Made-up Budget.pdf"] and got.untrusted
    assert runner.calls[0][0] == ["/usr/bin/mdfind", "-onlyin", str(home), "-name", "budget"]
    got = macapps.search_files({"name": "budget"}, ctx)
    assert len(got.data["files"]) == 3  # Library and hidden folders left out
    assert macapps.open_file({"path": str(docs / "Made-up Budget.pdf"), "reveal": True}, ctx).text.startswith("It's showing")
    assert runner.calls[-1][0] == ["/usr/bin/open", "-R", str(docs / "Made-up Budget.pdf")]
    with pytest.raises(ToolError, match="could run a program"):
        macapps.open_file({"path": str(docs / "budget.command")}, ctx)
    with pytest.raises(ToolError, match="only open a file I found"):
        macapps.open_file({"path": "/etc/passwd"}, ctx)


def test_notes_read_and_add(home):
    runner = FakeRunner().on("osascript", Ran(0, "Made-up list\x1fmilk\neggs\x1eOther list\x1f\x1e"))
    got = macapps.read_notes({"title": "list"}, ctx_for(home, runner))
    assert got.data["notes"][0] == {"title": "Made-up list", "text": "milk\neggs"} and got.untrusted
    assert osa_values(runner.calls[0][0]) == ["list"]
    runner = FakeRunner().on("osascript", Ran(0, "made"))
    assert macapps.add_note({"title": "Ideas", "body": "b"}, ctx_for(home, runner)).text == "Notes has a new note, Ideas."
    with pytest.raises(PermissionMissing):
        macapps.add_note({"title": "x"}, ctx_for(home, FakeRunner().on("osascript", Ran(1, "", "(-1743)"))))


# ---- capture ----

def _writes(path_index=-1, data=b"made-up image"):
    def run(argv):
        Path(argv[path_index]).write_bytes(data)
        return Ran(0)
    return run


def test_photo_saved_where_they_can_see_it(home):
    runner = FakeRunner().on("ffmpeg", _writes())
    got = capture.photo({}, ctx_for(home, runner, ffmpeg="/fake/ffmpeg"))
    path = Path(got.data["path"])
    assert path.exists() and path.parent == home / "Library" / "Application Support" / "Amika" / "Captures"
    assert got.data["look"]
    assert runner.calls[0][0][:2] == ["/fake/ffmpeg", "-hide_banner"] and "-frames:v" in runner.calls[0][0]


def test_photo_not_taken_claims_nothing(home):
    with pytest.raises(PermissionMissing) as e:
        capture.photo({}, ctx_for(home, FakeRunner().on("ffmpeg", Ran(1, "", "not authorized to capture video")),
                                  ffmpeg="/fake/ffmpeg"))
    assert e.value.permission == "camera"
    with pytest.raises(ToolError, match="nothing was saved"):
        capture.photo({}, ctx_for(home, FakeRunner().on("ffmpeg", Ran(0)), ffmpeg="/fake/ffmpeg"))


def test_screen_capture(home):
    got = capture.screen({}, ctx_for(home, FakeRunner().on("screencapture", _writes())))
    assert got.untrusted and got.data["describe"] and got.data["png_base64"]
    assert list(capture.captures(ctx_for(home)).iterdir()) == []  # taken only to be described: not kept
    with pytest.raises(PermissionMissing) as e:
        capture.screen({}, ctx_for(home, FakeRunner().on("screencapture", Ran(1, "", "could not create image"))))
    assert e.value.permission == "screen_recording"


def test_voice_memo_start_and_stop(home):
    procs = []

    def spawn(argv):
        procs.append(FakeProcess(Path(argv[-1])))
        return procs[-1]

    ctx = ctx_for(home, ffmpeg="/fake/ffmpeg")
    ctx.spawn = spawn
    got = capture.memo_start({}, ctx)
    assert got.text.startswith("Recording now") and got.data["recording"]
    with pytest.raises(ToolError, match="already recording"):
        capture.memo_start({}, ctx)
    got = capture.memo_stop({}, ctx)
    assert procs[0].stdin_got == b"q" and Path(got.data["path"]).exists()
    assert capture.memo_stop({}, ctx).text == "I wasn't recording anything."


def test_stop_always_runs_and_delete_all_stops_a_memo(home, tmp_path):
    procs = []
    ctx = ctx_for(home, ffmpeg="/fake/ffmpeg")
    ctx.spawn = lambda argv: procs.append(FakeProcess(Path(argv[-1]))) or procs[-1]
    hands = build({"agent_home": tmp_path}, ctx)
    out = hands.call("voice_memo_start", {}, voice())
    assert hands.answer(voice("yes"), out.data["hold"]).text.startswith("Recording now. It stops by itself after 30")
    (tmp_path / "AGENT.md").write_text("capture.audio: off\n", encoding="utf-8")
    import os
    os.utime(tmp_path / "AGENT.md", (1, 1))
    out = hands.call("voice_memo_stop", {}, voice(flagged=True, origin="mcp"))
    assert out.status == "done" and out.text.startswith("Stopped")
    hands.ctx.state["voice_memo"] = {"process": FakeProcess(home / "m.m4a"), "path": home / "m.m4a"}
    hands.forget()
    assert "voice_memo" not in hands.ctx.state


def test_no_ffmpeg_says_so(home):
    with pytest.raises(ToolError, match="ffmpeg"):
        capture.ffmpeg(ctx_for(home))  # FFMPEG paths don't exist on the test machine


# ---- presence ----

def test_presence_merge():
    w = whereabouts.Whereabouts()
    assert w.on(T0) == "away" and w.deliver_to(T0) == "phone"
    w.update("watch", {"on_wrist": True, "raised": False}, T0)
    assert w.on(T0) == "away" and w.deliver_to(T0) == "watch"
    w.update("mac", {"idle_s": 5, "locked": False}, T0)
    assert w.on(T0) == "mac"
    w.update("phone", {"app": "foreground", "locked": False}, T0 + timedelta(seconds=30))
    assert w.on(T0 + timedelta(seconds=30)) == "phone"  # picked up last
    w.update("watch", {"on_wrist": True, "raised": True}, T0 + timedelta(seconds=40))
    assert w.on(T0 + timedelta(seconds=40)) == "watch"
    assert w.on(T0 + timedelta(seconds=110)) == "phone"  # a raise is brief: past a minute it isn't use any more
    w.update("phone", {"app": "background"}, T0 + timedelta(minutes=2))
    w.update("mac", {"idle_s": 500, "locked": False}, T0 + timedelta(minutes=2))
    assert w.on(T0 + timedelta(minutes=2)) == "away" and w.deliver_to(T0 + timedelta(minutes=2)) == "watch"
    assert w.on(T0 + timedelta(hours=1)) == "away" and w.deliver_to(T0 + timedelta(hours=1)) == "phone"  # all stale
    w.forget()
    assert w.latest == {}


def test_presence_locked_devices_are_not_in_use():
    w = whereabouts.Whereabouts()
    w.update("phone", {"app": "foreground", "locked": True}, T0)
    w.update("mac", {"idle_s": 1, "locked": True}, T0)
    assert w.on(T0) == "away"
    with pytest.raises(ValueError):
        w.update("tv", {}, T0)


def test_mac_state_from_ioreg(home):
    runner = (FakeRunner().on("IOHIDSystem", Ran(0, '    |   "HIDIdleTime" = 12500000000\n'))
              .on("Root", Ran(0, '  "IOConsoleLocked" = No\n')))
    assert whereabouts.mac_state(ctx_for(home, runner)) == {"idle_s": 12.5, "locked": False}
    got = whereabouts.where({}, ctx_for(home, runner))
    assert got.text == "You're on your laptop." and got.data == {"on": "mac", "deliver_to": "mac"}
    assert whereabouts.mac_state(ctx_for(home, FakeRunner())) == {"locked": False}
