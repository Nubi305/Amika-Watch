"""The Mac tool host (bridge/hands): registry, AGENT.md gates, the floors, MCP over JSON-RPC. Made-up tools only."""
from __future__ import annotations

import io
import json
from datetime import datetime, timedelta, timezone

import pytest

from bridge.agent_gate import OFF_REPLY
from bridge.hands import (Hands, PermissionMissing, Registry, Result, Tool, ToolContext, ToolError, Turn, check_args,
                          schema)
from bridge.hands.mcp import McpServer, serve_stdio

T0 = datetime(2026, 3, 4, 10, 0, tzinfo=timezone.utc)


def _tools(log):
    def read(args, ctx):
        log.append(("read", args))
        return Result("Two new.", data={"n": 2}, untrusted=True)

    def send(args, ctx):
        log.append(("send", args))
        return Result("Messages sent it.")

    def act(args, ctx):
        log.append(("act", args))
        return Result("Opened.")

    return Registry([
        Tool("thing_read", "t.read", "Read things.", read, schema({"n": {"type": "integer", "minimum": 1, "maximum": 5}})),
        Tool("thing_send", "t.send", "Send a thing.", send, schema({"to": {"type": "string", "maxLength": 20}}, ["to"]),
             kind="send", confirm=True, ask_line=lambda a: f"Send it to {a['to']}? Say yes and I will."),
        Tool("thing_open", "t.open", "Open a thing.", act, schema({}), kind="act"),
    ])


def _hands(settings=None, log=None):
    log = [] if log is None else log
    settings = {"t.read": "run", "t.send": "run", "t.open": "run", **(settings or {})}
    return Hands(_tools(log), gate=lambda p: settings.get(p, "refuse"), ctx=ToolContext(now=lambda: T0)), log


def voice(text="", session="phone", **kw):
    return Turn(session=session, text=text, origin=kw.pop("origin", "voice"), at=kw.pop("at", T0), **kw)


def test_names_kinds_and_confirm_are_checked():
    with pytest.raises(ValueError):
        Tool("bad.name", "x", "x", lambda a, c: Result(""))
    with pytest.raises(ValueError):
        Tool("send_x", "x", "x", lambda a, c: Result(""), kind="send")  # a send must confirm
    with pytest.raises(ValueError):
        Registry([Tool("a", "x", "x", lambda a, c: Result("")), Tool("a", "y", "y", lambda a, c: Result(""))])


def test_on_runs_a_read_and_marks_it_untrusted():
    hands, log = _hands()
    out = hands.call("thing_read", {"n": 2}, voice())
    assert (out.status, out.text, out.data, out.untrusted) == ("done", "Two new.", {"n": 2}, True)
    assert log == [("read", {"n": 2})]


def test_off_runs_nothing_and_says_so():
    hands, log = _hands({"t.open": "refuse"})
    out = hands.call("thing_open", {}, voice())
    assert (out.status, out.text) == ("off", OFF_REPLY) and log == []


def test_unknown_policy_fails_closed():
    hands, log = _hands()
    hands.registry.register(Tool("ghost", "no.such.id", "Ghost.", lambda a, c: Result("boo")))
    assert hands.call("ghost", {}, voice()).status == "off"


def test_ask_first_holds_until_a_plain_yes():
    hands, log = _hands({"t.open": "ask"})
    out = hands.call("thing_open", {}, voice("open it"))
    assert out.status == "held" and log == []
    done = hands.answer(voice("Yes please."))
    assert (done.status, done.text) == ("done", "Opened.") and log == [("act", {})]
    assert hands.answer(voice("yes")) is None  # nothing left held


@pytest.mark.parametrize("reply,status", [("no", "dropped"), ("what's the weather", None)])
def test_anything_but_yes_drops_the_hold(reply, status):
    hands, log = _hands({"t.open": "ask"})
    hands.call("thing_open", {}, voice())
    out = hands.answer(voice(reply))
    assert (out.status if out else None) == status and log == []
    assert hands.holding("phone") is None


def test_a_late_yes_runs_nothing():
    hands, log = _hands({"t.open": "ask"})
    hands.call("thing_open", {}, voice())
    assert hands.answer(voice("yes", at=T0 + timedelta(minutes=3))) is None and log == []


def test_send_confirms_even_when_on():
    hands, log = _hands()
    out = hands.call("thing_send", {"to": "Sam"}, voice())
    assert (out.status, out.text) == ("held", "Send it to Sam? Say yes and I will.") and log == []
    assert hands.answer(voice("yes")).text == "Messages sent it."


def test_on_skips_confirm_only_when_the_tool_allows_it():
    log = []
    reg = Registry([Tool("s", "t.send", "S.", lambda a, c: log.append(1) or Result("sent"), kind="send", confirm=True,
                         on_skips_confirm=True)])
    assert Hands(reg, gate=lambda p: "run").call("s", {}, voice()).status == "done"
    assert Hands(reg, gate=lambda p: "ask").call("s", {}, voice()).status == "held"


@pytest.mark.parametrize("origin", ["message", "mail", "web", "app_intent", "listen_ahead", "tool", "mcp", "who"])
def test_only_their_own_turn_starts_an_action(origin):
    hands, log = _hands()
    assert hands.call("thing_open", {}, voice(origin=origin)).status == "refused"
    assert hands.call("thing_send", {"to": "x"}, voice(origin=origin)).status == "refused"
    assert hands.call("thing_read", {}, voice(origin=origin)).status == "done"  # a read that is on
    assert log == [("read", {})]


def test_untrusted_turn_runs_no_ask_first_read_and_gives_no_yes():
    hands, log = _hands({"t.read": "ask"})
    assert hands.call("thing_read", {}, voice(origin="mail")).status == "refused"
    hands.call("thing_send", {"to": "Sam"}, voice())
    assert hands.answer(voice("yes", origin="message")) is None and log == []
    assert hands.holding("phone") == "thing_send"  # still theirs to answer
    assert hands.answer(voice("yes")).status == "done"


def test_a_flagged_turn_runs_nothing():
    hands, log = _hands()
    out = hands.call("thing_read", {}, voice(flagged=True))
    assert (out.status, out.text) == ("refused", None)
    hands.call("thing_send", {"to": "Sam"}, voice())
    out = hands.answer(voice("yes", flagged=True))
    assert (out.status, out.text) == ("refused", None) and log == []


def test_turning_it_off_while_held_runs_nothing():
    settings = {"t.open": "ask"}
    hands = Hands(_tools(log := []), gate=lambda p: settings.get(p, "refuse"), ctx=ToolContext(now=lambda: T0))
    hands.call("thing_open", {}, voice())
    settings["t.open"] = "refuse"
    assert hands.answer(voice("yes")).status == "off" and log == []


def test_delete_all_drops_holds():
    hands, log = _hands()
    hands.call("thing_send", {"to": "Sam"}, voice())
    hands.forget()
    assert hands.answer(voice("yes")) is None and log == []


def test_bad_arguments_run_nothing():
    hands, log = _hands()
    assert hands.call("thing_read", {"n": 9}, voice()).status == "invalid"
    assert hands.call("thing_read", {"x": 1}, voice()).status == "invalid"
    assert hands.call("thing_send", {}, voice()).status == "invalid"
    assert hands.call("nope", {}, voice()).status == "invalid"
    assert log == []


def test_check_args_subset():
    s = schema({"a": {"type": "string", "enum": ["x", "y"]}, "b": {"type": "boolean"}}, ["a"])
    assert check_args(s, {"a": "x", "b": True}) is None
    assert check_args(s, {"a": "z"}) and check_args(s, {"a": "x", "b": 1}) and check_args(s, [])
    assert check_args({"type": "integer"}, True)  # a bool is not an integer


def test_permission_and_system_errors_say_what_happened():
    def denied(a, c):
        raise PermissionMissing("full_disk_access")

    def failed(a, c):
        raise ToolError("Messages couldn't send that: no such buddy.")

    reg = Registry([Tool("d", "x", "D.", denied), Tool("f", "x", "F.", failed)])
    hands = Hands(reg, gate=lambda p: "run")
    out = hands.call("d", {}, voice())
    assert out.status == "needs_permission" and "Full Disk Access" in out.text and "System Settings" in out.text
    out = hands.call("f", {}, voice())
    assert (out.status, out.text) == ("error", "Messages couldn't send that: no such buddy.")


# ---- MCP ----

def rpc(server, method, params=None, rid=1):
    msg = {"jsonrpc": "2.0", "id": rid, "method": method}
    if params is not None:
        msg["params"] = params
    return server.handle(msg)


def test_mcp_initialize_list_and_off_tools_hidden():
    hands, _ = _hands({"t.open": "refuse"})
    server = McpServer(hands)
    init = rpc(server, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {}})
    assert init["result"]["capabilities"]["tools"] is not None
    assert server.handle({"jsonrpc": "2.0", "method": "notifications/initialized"}) is None
    tools = rpc(server, "tools/list")["result"]["tools"]
    assert [t["name"] for t in tools] == ["thing_read", "thing_send"]
    send = tools[1]
    assert send["inputSchema"]["required"] == ["to"] and send["annotations"]["destructiveHint"] is True
    assert tools[0]["annotations"]["readOnlyHint"] is True


def test_mcp_call_is_untrusted_by_default():
    hands, log = _hands()
    server = McpServer(hands)
    got = rpc(server, "tools/call", {"name": "thing_read", "arguments": {"n": 1}})["result"]
    assert got["content"][0]["text"] == "Two new." and got["isError"] is False
    assert got["structuredContent"]["untrusted"] is True
    got = rpc(server, "tools/call", {"name": "thing_send", "arguments": {"to": "Sam"}})["result"]
    assert got["isError"] is True and got["structuredContent"]["status"] == "refused"
    assert "confirm" not in [t["name"] for t in rpc(server, "tools/list")["result"]["tools"]]
    assert log == [("read", {"n": 1})]


def test_mcp_as_person_holds_then_confirms():
    hands, log = _hands()
    server = McpServer(hands, trusted=True)
    got = rpc(server, "tools/call", {"name": "thing_send", "arguments": {"to": "Sam"}})["result"]
    assert got["structuredContent"]["status"] == "held" and log == []
    got = rpc(server, "tools/call", {"name": "confirm", "arguments": {"answer": "yes"}})["result"]
    assert got["content"][0]["text"] == "Messages sent it." and log == [("send", {"to": "Sam"})]
    got = rpc(server, "tools/call", {"name": "confirm", "arguments": {"answer": "yes"}})["result"]
    assert got["isError"] is True


def test_mcp_errors():
    server = McpServer(_hands()[0])
    assert rpc(server, "nope")["error"]["code"] == -32601
    assert rpc(server, "tools/call", {"name": "ghost"})["error"]["code"] == -32602
    assert server.handle({"id": 1})["error"]["code"] == -32600
    assert json.loads(server.handle_text("{bad"))["error"]["code"] == -32700


def test_mcp_stdio_lines():
    server = McpServer(_hands()[0])
    lines = "\n".join(json.dumps(m) for m in [
        {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
        {"jsonrpc": "2.0", "method": "notifications/initialized"},
        {"jsonrpc": "2.0", "id": 2, "method": "tools/list"}]) + "\n"
    out = io.StringIO()
    serve_stdio(server, io.StringIO(lines), out)
    answers = [json.loads(x) for x in out.getvalue().splitlines()]
    assert [a["id"] for a in answers] == [1, 2]
