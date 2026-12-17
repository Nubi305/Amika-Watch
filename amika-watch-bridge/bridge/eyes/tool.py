"""The shape of a web-eyes tool, before the tool host (bridge/hands) takes it.

Each tool is a name, a description, a JSON schema for its arguments, the AGENT.md id that gates it and an async run
function giving a `Result`. hands_tools.py registers each on mac-hands' one tool host (bridge/hands `Hands`), which
holds every floor for them as for the Mac's own hands (docs/WEB_EYES.md, docs/MAC_HANDS.md):
- AGENT.md: off runs nothing; ask first holds the call for the person's plain yes, which must name that hold's id
  (and its digest of exactly what runs); a second call while one is held drops both.
- A write (`writes`: a post or a reply) is a "send" that always confirms, with a preview of exactly what goes out.
- Only the person's own spoken or typed turn starts an action or gives the yes; a page, a feed, a search result, an
  MCP client or an app that names no origin runs reads AGENT.md has on, and nothing else.
- A flagged turn runs nothing, drops every hold and starts a care episode: no post or reply runs or is held in it.
  Every string argument is screened as well as the turn.
- What she says about a write comes from what the tool reported (`Result.done`), never from what was asked.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Awaitable, Callable, Optional

@dataclass(frozen=True)
class Item:
    """One thing read from outside: always untrusted data, with where it came from."""
    title: str
    url: str = ""
    snippet: str = ""
    source: str = ""  # "searxng", "duckduckgo", "x", "reddit", "youtube", "safari", "chrome", "rss", ...
    when: str = ""  # as the source gave it, ISO when known

    def as_dict(self) -> dict[str, Any]:
        return {"title": self.title, "url": self.url, "snippet": self.snippet, "source": self.source,
                "when": self.when, "untrusted": True}


@dataclass
class Result:
    """What a tool did. `said` is her line, built from what happened; `items` are untrusted data; `done` is True
    only when the tool itself reported the deed (a write sent, a page read)."""
    tool: str
    ok: bool
    said: str
    items: list[Item] = field(default_factory=list)
    text: str = ""  # a page's main text (web.read), untrusted
    done: bool = False
    error: str = ""
    preview: Optional[dict[str, Any]] = None

    @property
    def links(self) -> list[str]:
        return [i.url for i in self.items if i.url]

    def as_dict(self) -> dict[str, Any]:
        return {"tool": self.tool, "ok": self.ok, "said": self.said, "items": [i.as_dict() for i in self.items],
                "text": self.text, "done": self.done, "error": self.error, "links": self.links,
                "preview": self.preview, "untrusted": bool(self.items or self.text)}


Run = Callable[[dict[str, Any]], Awaitable[Result]]
Preview = Callable[[dict[str, Any]], dict[str, Any]]


@dataclass(frozen=True)
class Tool:
    name: str
    description: str
    schema: dict[str, Any]
    agent_id: str
    run: Run
    writes: bool = False  # a write: always ask first, with `preview`
    preview: Optional[Preview] = None
    keep: bool = True  # False: what it read is never kept in her notes (history.recent: their browsing stays theirs)


def ask_line(tool: Tool, preview: dict[str, Any]) -> str:
    """Her ask before a write: exactly what goes out, where, and for a reply which post it answers."""
    if tool.writes:
        what, where, kind = preview.get("text", ""), preview.get("site", ""), preview.get("kind", "post")
        if kind == "reply":
            to = preview.get("target_link") or preview.get("target", "")
            return f'Here\'s your reply on {where} to {to}: "{what}". Shall I send it? Say yes and I will.'
        return f'Here\'s the post for {where}: "{what}". Shall I send it? Say yes and I will.'
    return preview.get("ask") or READ_ASKS.get(tool.name, f"Want me to use {tool.name}?") + " Say yes and I will."


# Her ask when AGENT.md has a read on "ask first".
READ_ASKS = {
    "web.search": "Want me to search the web for that?",
    "web.read": "Want me to read that page?",
    "social.trending": "Want me to look at what's trending?",
    "social.feed": "Want me to look at your feed?",
    "social.search": "Want me to search that site?",
    "history.recent": "Want me to look at what you've been searching for lately? It stays on your Mac.",
    "news.today": "Want me to get today's news?",
}
