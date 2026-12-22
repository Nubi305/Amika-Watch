"""Home Assistant through OpenAmika's MCP client (D-38; docs/CONTEXT.md).

A device action from Home Assistant must wait for the user's Yes on the Watch through the approvals piece, and the
Bridge must never call Home Assistant itself. The brain is faked (tests/test_approvals.py's FakeBrain); every request
any client makes is recorded, so a call to Home Assistant would show.
"""
from __future__ import annotations

import ast
import json
import sys
import types
from pathlib import Path

import httpx
import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.home import (READ_TOOLS, SERVER_NAME, TOKEN_PLACEHOLDER, check_tools_json, is_home_assistant, main,
                         openamika_policy, tools_json_entry)
from bridge.logging_setup import setup_logging
from bridge.openamika import MockOpenAmika
from bridge.storage import Storage
from conftest import NOW, shown
from test_approvals import TS, FakeBrain, brain_status

HA_URL = "http://homeassistant.local:8123"
# Home Assistant's MCP server tools (its Assist API intents) that change something.
HA_ACTIONS = ("HassTurnOn", "HassTurnOff", "HassToggle", "HassLightSet", "HassSetPosition", "HassClimateSetTemperature",
              "HassMediaPause", "HassMediaUnpause", "HassMediaNext", "HassSetVolume", "HassCancelAllTimers",
              "HassVacuumStart", "HassLockUnlock", "HassShoppingListAddItem", "HassStartTimer")


def ha_status(pending=None, connected=True) -> dict:
    doc = brain_status(pending=pending if pending is not None else [], jobs=[])
    doc["servers"][SERVER_NAME] = {"enabled": True, "connected": connected, "kind": "iot",
                                   "target": f"{HA_URL}/api/mcp", "error": "", "tools": [{"name": "HassTurnOn"}]}
    return doc


TURN_ON_KITCHEN = {"id": "h1", "ts": TS - 30, "turn_id": "t", "server": SERVER_NAME, "tool": "HassTurnOn",
                   "quote": "turn on the kitchen light", "arguments": {"name": "Kitchen light"}}


class Recorder(MockOpenAmika):
    def __init__(self):
        self.lines: list[str] = []

    async def talk(self, text, context_line, session_id):
        self.lines.append(context_line)
        return await super().talk(text, context_line, session_id)


@pytest.fixture
def make_home(settings, log_dir):
    def make(brain: FakeBrain, home_url: str = HA_URL):
        from dataclasses import replace

        module = types.ModuleType("inject_home_brain")
        module.register = lambda app, ctx: ctx.state.__setitem__("brain_tools", brain.tools())
        sys.modules["inject_home_brain"] = module
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        recorder = Recorder()
        app = create_app(replace(settings, home_assistant_url=home_url), logger=logger, now=lambda: NOW,
                         storage=Storage(None), openamika=recorder,
                         features=["bridge.user_settings", "inject_home_brain", "bridge.openamika_tools",
                                   "bridge.approvals", "bridge.day_context"])
        client = TestClient(app)
        client.recorder = recorder
        return client

    return make


# --- OpenAmika's policy rule, mirrored: actions are "confirm", reads "auto" ---

def test_every_home_assistant_action_resolves_to_confirm():
    entry = tools_json_entry(HA_URL)[SERVER_NAME]
    for tool in HA_ACTIONS:
        assert openamika_policy(entry, tool) == "confirm", tool
        assert openamika_policy({}, tool) == "confirm", tool
    for tool in READ_TOOLS:
        assert openamika_policy(entry, tool) == "auto"
        assert openamika_policy({}, tool) == "confirm"  # without our entry even a read waits for a Yes


def test_policy_mirror_matches_openamikas_prefix_rule():
    # brain/f_tools.py _AUTO_PREFIXES at eaf2a641: list_, get_, read_, search_, query_, health, status, describe_
    for name in ("list_devices", "get_state", "read_x", "search_y", "query_z", "describe_w", "health", "status",
                 "Get_State", "STATUS"):
        assert openamika_policy({}, name) == "auto", name
    for name in ("set_state", "activate_scene", "getstate", "turn_on", "statusx_set", "healthy_reset"):
        expected = "auto" if name.lower().startswith(("health", "status")) else "confirm"
        assert openamika_policy({}, name) == expected, name
    assert openamika_policy({"tools": {"set_state": "deny"}}, "set_state") == "deny"
    assert openamika_policy({"kind": "agent"}, "ask") == "auto"


def test_the_config_entry_points_openamika_at_api_mcp():
    doc = {"mcpServers": tools_json_entry(HA_URL + "/")}
    entry = doc["mcpServers"][SERVER_NAME]
    assert entry["url"] == "http://homeassistant.local:8123/api/mcp"
    assert tools_json_entry(HA_URL + "/api/mcp")[SERVER_NAME]["url"] == entry["url"]
    assert entry["kind"] == "iot" and entry["enabled"] is True  # OpenAmika holds it off until IoT is accepted
    assert entry["tools"] == {"GetLiveContext": "auto", "GetDateTime": "auto"}
    assert entry["headers"] == {"Authorization": TOKEN_PLACEHOLDER}  # the user pastes the token in OpenAmika only
    assert is_home_assistant(SERVER_NAME, entry) and is_home_assistant("lights", {"url": "http://192.168.1.5:8123/api/mcp"})
    assert not is_home_assistant("gmail", {"url": "http://127.0.0.1:9000/mcp"})


def test_check_tools_json():
    good = {"mcpServers": tools_json_entry(HA_URL)}
    good["mcpServers"][SERVER_NAME]["headers"]["Authorization"] = "Bearer abc.def"
    assert check_tools_json(good) == []
    placeholder = {"mcpServers": tools_json_entry(HA_URL)}
    assert any("long-lived access token" in p for p in check_tools_json(placeholder))
    legacy = json.loads(json.dumps(good))
    legacy["mcpServers"][SERVER_NAME]["url"] = HA_URL + "/mcp_server/sse"
    assert any("legacy" in p for p in check_tools_json(legacy))
    unsafe = json.loads(json.dumps(good))
    unsafe["mcpServers"][SERVER_NAME]["tools"]["HassTurnOn"] = "auto"
    assert check_tools_json(unsafe) == [f"{SERVER_NAME}: HassTurnOn is set to auto; a device action must wait for his Yes (confirm)"]
    assert check_tools_json({"mcpServers": {"gmail": {"url": "http://x/mcp"}}})[0].startswith("no Home Assistant server")
    assert check_tools_json([]) != []


def test_cli(tmp_path, capsys):
    assert main(["--print-config", "--url", HA_URL]) == 0
    printed = json.loads(capsys.readouterr().out)
    assert printed["mcpServers"][SERVER_NAME]["url"] == HA_URL + "/api/mcp"
    path = tmp_path / "tools.json"
    path.write_text(json.dumps(printed), encoding="utf-8")
    assert main(["--check", str(path)]) == 1  # the token placeholder is still there
    printed["mcpServers"][SERVER_NAME]["headers"]["Authorization"] = "Bearer real"
    path.write_text(json.dumps(printed), encoding="utf-8")
    assert main(["--check", str(path)]) == 0
    assert main(["--check", str(tmp_path / "missing.json")]) == 2


# --- the approvals contract: a Home Assistant action waits for his Yes, and only the brain is called ---

def test_a_home_action_waits_for_the_users_yes(make_home, auth):
    brain = FakeBrain(status=ha_status(pending=[dict(TURN_ON_KITCHEN)]))
    client = make_home(brain)
    approvals = client.get("/approvals", headers=auth).json()["approvals"]
    assert len(approvals) == 1
    card = approvals[0]
    assert card["id"].startswith("oc-h1.") and card["source"] == "openamika_call" and card["server"] == SERVER_NAME
    assert card["title"] == f"Let Amika run {SERVER_NAME} HassTurnOn?" and card["risk"] == "high"
    assert "Kitchen light" in card["detail"]
    assert brain.actions() == []  # listed, not run: no decision, no action
    r = client.post(f"/approvals/{shown(client, auth, 'oc-h1')}", json={"decision": "approve"}, headers=auth)
    assert r.status_code == 200 and r.json()["ok"] is True
    assert brain.actions() == [("/api/build_f/tools/approve", "tools-approve", {"id": "h1"})]


def test_a_denied_home_action_is_dismissed_in_the_brain(make_home, auth):
    brain = FakeBrain(status=ha_status(pending=[dict(TURN_ON_KITCHEN)]))
    client = make_home(brain)
    assert client.post(f"/approvals/{shown(client, auth, 'oc-h1')}", json={"decision": "deny"}, headers=auth).status_code == 200
    assert brain.actions() == [("/api/build_f/tools/dismiss", "tools-dismiss", {"id": "h1"})]


def test_the_bridge_never_calls_home_assistant(make_home, auth):
    brain = FakeBrain(status=ha_status(pending=[dict(TURN_ON_KITCHEN)]))
    client = make_home(brain)
    client.post("/settings", json={"home_context_enabled": True}, headers=auth)
    client.get("/home", headers=auth)
    client.post("/talk", json={"session_id": "s", "text": "lights?", "context": {"time": "x"}}, headers=auth)
    client.get("/approvals", headers=auth)
    client.post(f"/approvals/{shown(client, auth, 'oc-h1')}", json={"decision": "approve"}, headers=auth)
    hosts = {r.url.host for r in brain.requests}
    assert hosts == {"brain.test"}  # every request went to the brain; none to homeassistant.local
    # And no code path could: the module that knows Home Assistant has no HTTP client at all.
    source = Path(__file__).resolve().parent.parent / "bridge" / "home.py"
    imported = {n.names[0].name.split(".")[0] for n in ast.walk(ast.parse(source.read_text())) if isinstance(n, ast.Import)}
    imported |= {(n.module or "").split(".")[0] for n in ast.walk(ast.parse(source.read_text())) if isinstance(n, ast.ImportFrom)}
    assert not imported & {"httpx", "urllib", "requests", "aiohttp", "socket", "http"}
    bridge_dir = source.parent
    users = [p.name for p in bridge_dir.glob("*.py") if "home_assistant_url" in p.read_text() and p.name != "config.py"]
    assert sorted(users) == ["day_context.py", "home.py"]  # to report "configured" and print the config, never to connect


# --- GET /home and her context ---

def test_home_status(make_home, auth):
    brain = FakeBrain(status=ha_status(pending=[dict(TURN_ON_KITCHEN)]))
    client = make_home(brain)
    assert client.get("/home", headers=auth).json() == {
        "enabled": False, "configured": True, "server": SERVER_NAME, "server_enabled": True, "connected": True,
        "pending_approvals": 1, "openamika": "live"}
    client.post("/settings", json={"home_context_enabled": True}, headers=auth)
    assert client.get("/home", headers=auth).json()["enabled"] is True
    down = make_home(FakeBrain(down=True), home_url="")
    assert down.get("/home", headers=auth).json() == {
        "enabled": False, "configured": False, "server": None, "server_enabled": False, "connected": False,
        "pending_approvals": 0, "openamika": "down"}
    none = make_home(FakeBrain(status=brain_status(pending=[], jobs=[])))
    assert none.get("/home", headers=auth).json()["server"] is None


def test_her_context_mentions_the_home_only_when_on_and_connected(make_home, auth):
    talk = {"session_id": "s", "text": "lights?", "context": {"time": "x"}}
    brain = FakeBrain(status=ha_status())
    client = make_home(brain)
    client.get("/home", headers=auth)
    client.post("/talk", json=talk, headers=auth)
    assert "Home Assistant" not in client.recorder.lines[-1]  # switch off
    client.post("/settings", json={"home_context_enabled": True}, headers=auth)
    client.get("/home", headers=auth)
    client.post("/talk", json=talk, headers=auth)
    assert "his home is connected through Home Assistant" in client.recorder.lines[-1]
    assert "ask him before you change any device" in client.recorder.lines[-1]
    brain.status = ha_status(connected=False)
    client.get("/home", headers=auth)
    client.post("/talk", json=talk, headers=auth)
    assert "Home Assistant" not in client.recorder.lines[-1]
    brain.status = ha_status()
    client.get("/home", headers=auth)
    client.post("/settings", json={"home_context_enabled": False}, headers=auth)
    client.post("/talk", json=talk, headers=auth)
    assert "Home Assistant" not in client.recorder.lines[-1]


def test_status_never_carries_the_brains_secrets(make_home, auth):
    from test_approvals import SECRET_ARG, SECRET_KEY

    client = make_home(FakeBrain(status=ha_status(pending=[dict(TURN_ON_KITCHEN)])))
    body = client.get("/home", headers=auth).text
    assert SECRET_KEY not in body and SECRET_ARG not in body and "Kitchen" not in body and "8123" not in body
