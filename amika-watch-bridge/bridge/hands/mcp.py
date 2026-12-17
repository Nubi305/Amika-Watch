"""The tool host spoken as the Model Context Protocol (JSON-RPC 2.0): initialize, ping, tools/list, tools/call.

Two transports share `McpServer.handle`: stdio (`serve_stdio`, one JSON message per line, as MCP's stdio transport
is) and HTTP on localhost (bridge/hands/routes.py POST /mcp, authed). A call over MCP is a turn with origin "mcp":
not the person's own spoken or typed turn, so it runs reads AGENT.md has on and nothing else (bridge/hands
TRUSTED_ORIGINS). A client the person runs themselves can be started with `trusted=True` (the stdio server's
`--as-person`): its calls then count as typed turns, and ask first and confirm still hold each action for a yes,
which the person gives in that client as their next call of `confirm` (CONFIRM_TOOL) with `{"answer": "yes"}`.
"""
from __future__ import annotations

import json
import sys
from typing import Any, Optional, TextIO

from . import Hands, Turn, schema

PROTOCOL = "2025-06-18"
SERVER = {"name": "amika-hands", "version": "1.0.0"}
CONFIRM_TOOL = {
    "name": "confirm",
    "title": "Answer Amika's question",
    "description": "Your answer to the action Amika is holding for a yes (say yes to run it, no to drop it).",
    "inputSchema": schema({"answer": {"type": "string", "maxLength": 200}}, ["answer"]),
    "annotations": {"readOnlyHint": False, "destructiveHint": False},
}


def _error(rid: Any, code: int, message: str) -> dict:
    return {"jsonrpc": "2.0", "id": rid, "error": {"code": code, "message": message}}


def _ok(rid: Any, result: dict) -> dict:
    return {"jsonrpc": "2.0", "id": rid, "result": result}


class McpServer:
    def __init__(self, hands: Hands, session: str = "mcp", trusted: bool = False):
        self.hands = hands
        self.session = session
        self.trusted = trusted

    def _turn(self, text: str = "") -> Turn:
        return Turn(session=self.session, text=text, origin="typed" if self.trusted else "mcp")

    def handle(self, message: Any) -> Optional[dict]:
        """One JSON-RPC message in, its response out (None for a notification)."""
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
            tools = self.hands.listing()
            if self.trusted:
                tools = tools + [CONFIRM_TOOL]
            return _ok(rid, {"tools": tools})
        if method == "tools/call":
            name, args = params.get("name"), params.get("arguments") or {}
            if not isinstance(name, str) or not isinstance(args, dict):
                return _error(rid, -32602, "Invalid params")
            if self.trusted and name == CONFIRM_TOOL["name"]:
                answer = args.get("answer")
                out = self.hands.answer(self._turn(answer if isinstance(answer, str) else ""))
                if out is None:
                    return _ok(rid, {"content": [{"type": "text", "text": "Nothing was waiting for an answer."}],
                                     "isError": True})
                return _ok(rid, out.mcp())
            if self.hands.registry.get(name) is None:
                return _error(rid, -32602, f"Unknown tool: {name}")
            return _ok(rid, self.hands.call(name, args, self._turn()).mcp())
        return _error(rid, -32601, "Method not found")

    def handle_text(self, line: str) -> Optional[str]:
        try:
            message = json.loads(line)
        except ValueError:
            return json.dumps(_error(None, -32700, "Parse error"))
        if isinstance(message, list):  # a batch
            answers = [a for a in (self.handle(m) for m in message) if a is not None]
            return json.dumps(answers) if answers else None
        answer = self.handle(message)
        return json.dumps(answer) if answer is not None else None


def serve_stdio(server: McpServer, stdin: TextIO = sys.stdin, stdout: TextIO = sys.stdout) -> None:
    for line in stdin:
        if not line.strip():
            continue
        answer = server.handle_text(line)
        if answer is not None:
            stdout.write(answer + "\n")
            stdout.flush()
