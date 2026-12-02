"""Home Assistant through OpenAmika's own MCP client (D-38, docs/CONTEXT.md). Only if the user runs Home Assistant.

The Bridge never talks to Home Assistant and never holds its token. OpenAmika's MCP client (brain/f_tools.py, commit
eaf2a641) is pointed at Home Assistant's MCP server (`<url>/api/mcp`; `/mcp_server/sse` is the legacy endpoint) through
OpenAmika's config/tools.json, which this module writes out for the user to paste (`python -m bridge.home
--print-config`) and checks (`--check <path to tools.json>`).

How a device action reaches the user's Yes:
- OpenAmika resolves each tool's policy (`resolve_policy`): an explicit "auto"/"confirm"/"deny" in the server's
  `tools`, else "auto" only for names starting with list_/get_/read_/search_/query_/describe_ or health/status, else
  "confirm". Home Assistant's action tools (HassTurnOn, HassLightSet, ...) match none of these, so they are "confirm".
- A "confirm" call is parked as `pending` in the brain; the approvals piece (bridge/approvals.py) shows it on the Watch
  as "Let Amika run home_assistant HassTurnOn?" and approves or dismisses it in the brain only on the user's decision.
- Home Assistant's read tools (GetLiveContext, GetDateTime) do not match the prefixes either; the config written here
  marks exactly those two "auto", so she can say whether the lights are on without asking. `check_tools_json` refuses
  any other Home Assistant tool marked "auto".
- OpenAmika also holds every smart-home server off until its IoT safety statement is accepted on its Tools page.

GET /home tells the iPhone whether Home Assistant is set up and connected, from the brain status the approvals piece
already filters (no tool arguments, no config, no token). With the Home switch on, her context says the home is
connected and that changes wait for his Yes. The switch is the Watch app's, not OpenAmika's: to take the home away from
her entirely, turn the server off on OpenAmika's Tools page (docs/CONTEXT.md).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any, Optional

from pydantic import BaseModel

SERVER_NAME = "home_assistant"
MCP_PATH = "/api/mcp"
LEGACY_PATH = "/mcp_server/sse"
# A placeholder the user replaces with their own token, not a secret (bandit B105).
TOKEN_PLACEHOLDER = "Bearer PASTE-A-HOME-ASSISTANT-LONG-LIVED-ACCESS-TOKEN"  # nosec B105
# Home Assistant's MCP server tools that only read (from its Assist API); every other one changes a device.
READ_TOOLS = ("GetLiveContext", "GetDateTime")
# OpenAmika brain/f_tools.py _AUTO_PREFIXES and resolve_policy, mirrored so the rule is tested here.
AUTO_PREFIXES = ("list_", "get_", "read_", "search_", "query_", "health", "status", "describe_")
AGENT_TOOLS = frozenset({"ask", "status", "answer", "stop"})
# OpenAmika brain/iot_disclaimer.py: how it recognises Home Assistant's server.
_HA_NAME = re.compile(r"home[\s_-]?assistant|(?<![a-z])hass(?![a-z])|^ha$", re.I)
_HA_URL = re.compile(r"/mcp_server\b|/api/mcp\b|home-?assistant|:8123(?:/|$)", re.I)


def openamika_policy(server_cfg: dict, tool_name: str) -> str:
    """What OpenAmika does with a call to `tool_name` on a plain MCP server: auto, confirm or deny."""
    explicit = (server_cfg.get("tools") or {}).get(tool_name) if isinstance(server_cfg.get("tools"), dict) else None
    if explicit in ("auto", "confirm", "deny"):
        return explicit
    if tool_name in AGENT_TOOLS and server_cfg.get("kind") == "agent":
        return "auto"
    low = tool_name.lower()
    return "auto" if any(low.startswith(p) or low == p.rstrip("_") for p in AUTO_PREFIXES) else "confirm"


def is_home_assistant(name: str, server_cfg: Any) -> bool:
    cfg = server_cfg if isinstance(server_cfg, dict) else {}
    return bool(_HA_NAME.search(str(name or "")) or _HA_URL.search(str(cfg.get("url") or "")))


def tools_json_entry(base_url: str) -> dict:
    """The `mcpServers` entry for OpenAmika's config/tools.json. The token is a placeholder the user replaces there."""
    url = base_url.rstrip("/")
    if url.endswith(MCP_PATH):
        url = url[: -len(MCP_PATH)]
    return {SERVER_NAME: {"url": url + MCP_PATH, "headers": {"Authorization": TOKEN_PLACEHOLDER}, "enabled": True,
                          "kind": "iot", "tools": {tool: "auto" for tool in READ_TOOLS}}}


def check_tools_json(doc: Any) -> list[str]:
    """Problems with the Home Assistant servers in an OpenAmika tools.json document ([] = fine)."""
    servers = doc.get("mcpServers") if isinstance(doc, dict) else None
    if not isinstance(servers, dict):
        return ["no mcpServers in this file: is it OpenAmika's config/tools.json?"]
    found = {name: cfg for name, cfg in servers.items() if is_home_assistant(name, cfg)}
    if not found:
        return [f"no Home Assistant server: add the entry from `python -m bridge.home --print-config`"]
    problems = []
    for name, cfg in found.items():
        if not isinstance(cfg, dict):
            problems.append(f"{name}: not an object")
            continue
        url = str(cfg.get("url") or "")
        if LEGACY_PATH in url:
            problems.append(f"{name}: {LEGACY_PATH} is the legacy endpoint; use {MCP_PATH}")
        elif not url.rstrip("/").endswith(MCP_PATH):
            problems.append(f"{name}: url should end with {MCP_PATH}")
        auth = str((cfg.get("headers") or {}).get("Authorization") or "") if isinstance(cfg.get("headers"), dict) else ""
        if not auth.startswith("Bearer ") or auth == TOKEN_PLACEHOLDER:
            problems.append(f"{name}: put a Home Assistant long-lived access token in headers.Authorization (Bearer ...)")
        policies = cfg.get("tools") if isinstance(cfg.get("tools"), dict) else {}
        for tool, policy in sorted(policies.items()):
            if policy == "auto" and tool not in READ_TOOLS and openamika_policy({}, tool) != "auto":
                problems.append(f"{name}: {tool} is set to auto; a device action must wait for his Yes (confirm)")
        if not cfg.get("enabled"):
            problems.append(f"{name}: not enabled")
    return problems


class HomeStatus(BaseModel):
    enabled: bool  # the user's Home switch (home_context_enabled)
    configured: bool  # HOME_ASSISTANT_URL is set in the Bridge's .env
    server: Optional[str] = None  # its name in OpenAmika's tools, when OpenAmika has one
    server_enabled: bool = False
    connected: bool = False
    pending_approvals: int = 0  # Home Assistant actions waiting for his Yes
    openamika: str = "mock"  # up | down | mock


def status_from(filtered: dict, enabled: bool, configured: bool, openamika: str) -> HomeStatus:
    """From bridge/openamika_tools.filter_status output (servers: enabled/connected/kind only)."""
    servers = filtered.get("servers") or {}
    name = next((n for n in sorted(servers) if is_home_assistant(n, {})), None)
    server = servers.get(name) or {}
    pending = sum(1 for p in filtered.get("pending") or () if name and p.get("server") == name)
    return HomeStatus(enabled=enabled, configured=configured, server=name, server_enabled=bool(server.get("enabled")),
                      connected=bool(server.get("connected")), pending_approvals=pending, openamika=openamika)


# Not a promise that every change waits: that is OpenAmika's tool policy (tools.json), which the Bridge cannot see at
# runtime (`--check` verifies it by hand). Her line says what she should do, not what the system guarantees.
CONTEXT_PART = ("his home is connected through Home Assistant: you can read its state; ask him before you change any "
                "device (OpenAmika asks him on his Watch for device actions unless he set them to run on their own)")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m bridge.home", description=__doc__.split("\n")[0])
    parser.add_argument("--print-config", action="store_true", help="print the tools.json entry for OpenAmika")
    parser.add_argument("--url", default="", help="Home Assistant's address (default: HOME_ASSISTANT_URL)")
    parser.add_argument("--check", metavar="TOOLS_JSON", help="check OpenAmika's config/tools.json")
    args = parser.parse_args(argv)
    if args.check:
        try:
            doc = json.loads(Path(args.check).read_text(encoding="utf-8-sig"))
        except (OSError, ValueError) as exc:
            print(f"Cannot read {args.check}: {exc}")
            return 2
        problems = check_tools_json(doc)
        print("\n".join(f"- {p}" for p in problems) if problems else "Home Assistant: OK (actions wait for his Yes).")
        return 1 if problems else 0
    if args.print_config:
        url = args.url
        if not url:
            from .config import ConfigError, load_settings

            try:
                url = load_settings().home_assistant_url
            except ConfigError:
                url = ""
        if not url:
            print("Set HOME_ASSISTANT_URL in .env or pass --url http://homeassistant.local:8123")
            return 2
        print(json.dumps({"mcpServers": tools_json_entry(url)}, indent=2))
        return 0
    parser.print_help()
    return 0


if __name__ == "__main__":
    sys.exit(main())
