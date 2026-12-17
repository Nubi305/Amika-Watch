"""The Mac's tool host over MCP's stdio transport, for any MCP client on the Mac (docs/MAC_HANDS.md):

    .venv/bin/python -m bridge.hands              calls are not the person's own turns: reads AGENT.md has on, only
    .venv/bin/python -m bridge.hands --as-person  a client the person types into themselves: actions held for a yes,
                                                  given with the `confirm` tool

AGENT.md is read from the brain's home (agent_gate.brain_home, or AMIKA_BRAIN_HOME), as the Bridge reads it.
"""
from __future__ import annotations

import argparse
import sys

from .catalog import build
from .mcp import McpServer, serve_stdio


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="python -m bridge.hands", description="Amika's Mac tools over MCP (stdio)")
    parser.add_argument("--as-person", action="store_true",
                        help="this client is the person's own: their calls are typed turns (actions still ask first)")
    args = parser.parse_args(argv)
    server = McpServer(build({}), session="mcp-stdio", trusted=args.as_person)
    serve_stdio(server, sys.stdin, sys.stdout)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
