"""web-eyes: her eyes on the web, on the person's Mac (docs/WEB_EYES.md, docs/briefs/web-eyes.md).

web.search (local SearXNG, DuckDuckGo HTML fallback), web.read (a page's main text), social.trending / feed / search
(read from her own browser, signed in by the person), social.post (ask first, with a preview), history.recent (their
recent searches from Safari and Chrome, ask first) and news.today (public RSS and Google Trends for their country).

Each is a tool.Tool (name, JSON schema, AGENT.md id, run function), the shape the mac-hands tool host lists over
MCP; routes.py serves them on the Bridge and answers the closed grammar (grammar.py) on /talk.
"""
from .tool import EyesHost, Item, Result, Tool  # noqa: F401
