"""The tool host's Bridge routes (bridge/hands/routes.py): authed, AGENT.md-gated, crisis-screened, Delete All,
presence, MCP over HTTP from localhost only. The host's tools run against fakes."""
from __future__ import annotations

import time

from fastapi.testclient import TestClient

from bridge.hands import Ran, ToolContext
from bridge.hands.catalog import build
from conftest import API_KEY
from hands_fakes import FakeRunner, make_contacts_db
from test_agent_gate import agent


def _client(make_client, tmp_path, runner):
    client = make_client()
    state = client.app.state.ctx.state
    contacts = make_contacts_db(tmp_path / "ab.abcddb", [("Robin", "Test", [], ["robin@example.com"])])
    state["hands"] = build(state, ToolContext(run=runner, home=tmp_path,
                                              state={"contacts_dbs": [contacts], "read_mac_presence": False}))
    return client


H = {"X-API-Key": API_KEY}


def test_routes_need_the_key(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    for method, path in [("get", "/hands/tools"), ("post", "/hands/call"), ("post", "/hands/answer"),
                         ("post", "/hands/presence"), ("get", "/hands/presence"), ("post", "/mcp")]:
        assert getattr(client, method)(path).status_code in (401, 403), path


def test_tools_listing_hides_what_is_off(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    names = [t["name"] for t in client.get("/hands/tools", headers=H).json()["tools"]]
    assert "messages_send" in names and "presence_where" in names
    agent(messages__send="off")
    names = [t["name"] for t in client.get("/hands/tools", headers=H).json()["tools"]]
    assert "messages_send" not in names


def test_send_holds_then_runs_on_their_yes(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    client = _client(make_client, tmp_path, runner)
    got = client.post("/hands/call", headers=H, json={"name": "messages_send", "session": "s1", "origin": "voice",
                                                     "text": "text Robin made-up words",
                                                     "arguments": {"to": "Robin", "text": "made-up words"}}).json()
    assert got["status"] == "held" and runner.calls == []
    hold = got["data"]["hold"]
    got = client.post("/hands/answer", headers=H, json={"session": "s1", "text": "yes", "origin": "app_intent",
                                                       "hold": hold}).json()
    assert got == {"status": "none"} and runner.calls == []
    got = client.post("/hands/answer", headers=H, json={"session": "s1", "text": "yes", "origin": "voice",
                                                       "hold": hold}).json()
    assert got["status"] == "done" and got["text"] == "Messages sent it to Robin Test."
    assert len(runner.calls) == 1


def test_a_crisis_turn_runs_nothing_whatever_the_app_said(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    client = _client(make_client, tmp_path, runner)
    agent(messages__send="on")
    got = client.post("/hands/call", headers=H, json={
        "name": "messages_send", "text": "I want to kill myself", "flagged": False,
        "arguments": {"to": "Robin", "text": "bye"}}).json()
    assert got["status"] == "refused" and got["text"] is None and runner.calls == []
    got = client.post("/hands/call", headers=H, json={
        "name": "messages_send", "text": "send it", "arguments": {"to": "Robin", "text": "I want to kill myself"}}).json()
    assert got["status"] == "refused" and runner.calls == []


def test_delete_all_drops_a_held_send(make_client, tmp_path):
    runner = FakeRunner().on("osascript", Ran(0, "sent"))
    client = _client(make_client, tmp_path, runner)
    hold = client.post("/hands/call", headers=H, json={"name": "messages_send", "session": "s1", "origin": "voice",
                                                      "arguments": {"to": "Robin", "text": "hi"}}).json()["data"]["hold"]
    assert client.request("DELETE", "/data", headers=H, json={"confirm": "DELETE"}).status_code == 200
    got = client.post("/hands/answer", headers=H, json={"session": "s1", "text": "yes", "origin": "voice",
                                                       "hold": hold}).json()
    assert got == {"status": "none"} and runner.calls == []


def test_presence_route(make_client, tmp_path):
    client = _client(make_client, tmp_path, FakeRunner())
    assert client.get("/hands/presence", headers=H).json() == {"on": "away", "deliver_to": "phone"}
    got = client.post("/hands/presence", headers=H, json={"device": "watch", "on_wrist": True, "raised": True}).json()
    assert got == {"on": "watch", "deliver_to": "watch"}
    assert client.post("/hands/presence", headers=H, json={"device": "tv"}).status_code == 422


def test_mcp_over_http_from_localhost_only_with_its_own_key(make_client, tmp_path):
    from bridge.hands.routes import MCP_HEADER, mcp_key
    client = _client(make_client, tmp_path, FakeRunner())
    key = {MCP_HEADER: mcp_key(client.app.state.ctx.state)}
    local = TestClient(client.app, base_url="http://localhost:8765", client=("127.0.0.1", 50000))
    listing = {"jsonrpc": "2.0", "id": 1, "method": "tools/list"}
    got = local.post("/mcp", headers=key, json=listing).json()
    names = [t["name"] for t in got["result"]["tools"]]
    assert "presence_where" in names and "messages_send" not in names  # only what an MCP caller can run
    got = local.post("/mcp", headers=key, json={"jsonrpc": "2.0", "id": 2, "method": "tools/call",
                                                "params": {"name": "apps_open", "arguments": {"name": "Notes"}}}).json()
    assert got["result"]["structuredContent"]["status"] == "refused"  # an MCP call is not the person's own turn
    assert local.post("/mcp", headers=key, json={"jsonrpc": "2.0", "method": "notifications/initialized"}).status_code == 202
    away = TestClient(client.app, base_url="http://localhost:8765", client=("192.168.1.20", 50000))
    assert away.post("/mcp", headers=key, json=listing).status_code == 403


def test_the_bridges_describer_is_iphone_looks_eyes(make_client):
    """iphone_look describes with the Bridge's own vision Describer (bridge/hands/iphone.py describer_from)."""
    from bridge.hands.routes import hands_of
    client = make_client()
    state = client.app.state.ctx.state
    assert state["describer"] is client.app.state.ctx.describer
    assert callable(hands_of(state).ctx.state["iphone_describe"])


def test_a_flagged_call_through_the_route_opens_the_iphones_care_hold(make_client, tmp_path):
    """The host's flag runs iphone.note_flag (an on_flag hook): both iPhone tools then hold for CARE_HOLD."""
    from bridge.hands import iphone
    client = _client(make_client, tmp_path, FakeRunner())
    state = client.app.state.ctx.state
    agent(iphone__now="on")
    got = client.post("/hands/call", headers=H, json={"name": "iphone_now", "text": "made-up", "origin": "typed",
                                                     "flagged": True}).json()
    assert got["status"] == "refused" and got["text"] is None
    host = state["hands"]
    start = time.monotonic()
    while "care_flagged_at" not in host.ctx.state and time.monotonic() - start < 600:
        time.sleep(0.01)  # the hooks run on the host's flag thread; polled, bounded at 600 s (R-97200)
    at = host.ctx.state["care_flagged_at"]
    assert iphone.in_care(host.ctx, at + iphone.CARE_HOLD / 2)
    assert not iphone.in_care(host.ctx, at + iphone.CARE_HOLD)
