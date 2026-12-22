"""The tool host spoken as the Model Context Protocol (JSON-RPC 2.0): initialize, ping, tools/list, tools/call.

Two transports share `McpServer.handle`: stdio (`serve_stdio`, one JSON message per line, as MCP's stdio transport
is) and HTTP on localhost (bridge/hands/routes.py POST /mcp, with its own key). A call over MCP is never the person's
own turn (origin "mcp"): it runs reads AGENT.md has on and nothing else, and tools/list lists only those. There is no
way to give a yes over MCP: a client's model could answer it itself. A yes comes only from the person, through the
iPhone or Watch app. Every string argument is still crisis-screened (Hands.screen).

What a client read stays in its model's context, and it can connect again as if it were new. So once any client has read
outside text (a mail, a page, a search's results), no client's call sends words out to the web until Delete All: not in
another session, not with no session id, not after a restart (mark.OthersMark). One conversation is one MCP session: `initialize` starts one (over HTTP its id goes back in the `Mcp-Session-Id` header, and a client sends
it with each call, as MCP says; over stdio it is the process's own until the next `initialize`). Calls with no id share
one session. An id this server didn't give, or gave before it last started, counts as one that read outside text.
"""
from __future__ import annotations

import json
import secrets
import sys
from collections import OrderedDict
from typing import Any, Optional, TextIO

from . import Hands, Turn

PROTOCOL = "2025-06-18"
SERVER = {"name": "amika-hands", "version": "1.0.0"}
SESSION_HEADER = "Mcp-Session-Id"
NO_SESSION = "mcp"
SESSIONS_MAX = 500


def _error(rid: Any, code: int, message: str) -> dict:
    return {"jsonrpc": "2.0", "id": rid, "error": {"code": code, "message": message}}


def _ok(rid: Any, result: dict) -> dict:
    return {"jsonrpc": "2.0", "id": rid, "result": result}


class McpServer:
    def __init__(self, hands: Hands, session: str = NO_SESSION):
        self.hands = hands
        self.session = session
        self._given: OrderedDict[str, None] = OrderedDict()  # session ids `begin` gave, the newest kept

    def begin(self) -> str:
        """A new conversation's session id."""
        given = f"mcp-{secrets.token_urlsafe(16)}"
        self._given[given] = None
        while len(self._given) > SESSIONS_MAX:
            self._given.popitem(last=False)
        return given

    def _turn(self, session: Optional[str]) -> Turn:
        if session is None:
            return Turn(session=self.session, origin="mcp")
        if session not in self._given:
            session = "mcp-unknown"
            self.hands.saw_outside_in(session)
        return Turn(session=session, origin="mcp")

    def handle(self, message: Any, session: Optional[str] = None) -> Optional[dict]:
        """One JSON-RPC message in, its response out (None for a notification). `session`: the id the client sent."""
        if not isinstance(message, dict) or message.get("jsonrpc") != "2.0" or not isinstance(message.get("method"), str):
            return _error(message.get("id") if isinstance(message, dict) else None, -32600, "Invalid Request")
        rid, method, params = message.get("id"), message["method"], message.get("params") or {}
        if "id" not in message:
            return None  # notifications/initialized and friends: nothing to answer
        if not isinstance(params, dict):
            return _error(rid, -32602, "Invalid params")
        if method == "initialize":
            return _ok(rid, {"protocolVersion": PROTOCOL, "serverInfo": SERVER,
                             "capabilities": {"tools": {"listChanged": False}}})
        if method == "ping":
            return _ok(rid, {})
        if method == "tools/list":
            return _ok(rid, {"tools": self.hands.listing(untrusted=True)})
        if method == "tools/call":
            name, args = params.get("name"), params.get("arguments") or {}
            if not isinstance(name, str) or not isinstance(args, dict):
                return _error(rid, -32602, "Invalid params")
            if self.hands.registry.get(name) is None:
                return _error(rid, -32602, f"Unknown tool: {name}")
            return _ok(rid, self.hands.call(name, args, self._turn(session)).mcp())
        return _error(rid, -32601, "Method not found")

    def handle_text(self, line: str, session: Optional[str] = None) -> Optional[str]:
        try:
            message = json.loads(line)
        except ValueError:
            return json.dumps(_error(None, -32700, "Parse error"))
        if isinstance(message, list):  # a batch
            answers = [a for a in (self.handle(m, session) for m in message) if a is not None]
            return json.dumps(answers) if answers else None
        answer = self.handle(message, session)
        return json.dumps(answer) if answer is not None else None


def begins(line: str) -> bool:
    """Whether this is a client's `initialize`: a new conversation."""
    try:
        message = json.loads(line)
    except ValueError:
        return False
    return isinstance(message, dict) and message.get("method") == "initialize"


def serve_stdio(server: McpServer, stdin: TextIO = sys.stdin, stdout: TextIO = sys.stdout) -> None:
    session: Optional[str] = None
    for line in stdin:
        if not line.strip():
            continue
        if begins(line):
            session = server.begin()
        answer = server.handle_text(line, session)
        if answer is not None:
            stdout.write(answer + "\n")
            stdout.flush()
