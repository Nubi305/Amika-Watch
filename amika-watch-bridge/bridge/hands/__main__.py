"""The Mac's tool host over MCP's stdio transport, for any MCP client on the Mac (docs/MAC_HANDS.md):

    .venv/bin/python -m bridge.hands

An MCP client's calls are never the person's own turns: it lists and runs the reads AGENT.md has on, nothing else.
This process holds nothing for a yes and keeps no search results, so the Bridge's Delete All has nothing of it to
reach; it reads AGENT.md again on every call.

AGENT.md is read from the brain's home (agent_gate.brain_home, or AMIKA_BRAIN_HOME), as the Bridge reads it.
"""
from __future__ import annotations

import argparse
import sys

from .catalog import build
from .mcp import McpServer, serve_stdio


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="python -m bridge.hands", description="Amika's Mac tools over MCP (stdio)")
    parser.parse_args(argv)
    server = McpServer(build({}), session="mcp-stdio")
    serve_stdio(server, sys.stdin, sys.stdout)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
