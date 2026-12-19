"""The closed grammar for the person's spoken or typed asks that web-eyes answers (docs/WEB_EYES.md).

Closed: a turn matches only when the whole of it (after "Amika", "please", "can you" and the like) is one of these
shapes; anything else is talk for her brain. `parse(text)` gives (tool, arguments) or None. Only the person's own turn
is parsed: text read from a page never is (the tool host, bridge/hands, takes actions only from the person).
"""
from __future__ import annotations

import re
from typing import Any, Optional

from ..agent_gate import plain_normalise as normalise  # an address or a text is data: never canonical

_SITE = r"(x|twitter|reddit|youtube|you tube)"
SITE_IDS = {"x": "x", "twitter": "x", "reddit": "reddit", "youtube": "youtube", "you tube": "youtube"}
_ORDINAL = {"first": 0, "top": 0, "1st": 0, "second": 1, "2nd": 1, "third": 2, "3rd": 2, "fourth": 3, "fifth": 4}
_URL = r"(https?://\S+)"
_LEAD = r"(?:(?:i want you to|i'd like you to|i need you to|go|quickly)\s+)?"

RULES: list[tuple[re.Pattern[str], str]] = [(re.compile("^" + _LEAD + p + "$"), tool) for p, tool in (
    # writes first: "post on x: ..." must not read as a search
    (r"(?:post|tweet) (?:on|to) " + _SITE + r"[:,]?\s+(?P<text>.+)", "social.post"),
    (r"tweet[:,]?\s+(?P<text>.+)", "social.post"),
    (r"reply (?:to )?" + _URL + r"(?: on " + _SITE + r")?(?: with| saying)?[:,]?\s+(?P<text>.+)", "social.reply"),
    # one site
    (r"(?:search|look on|check) " + _SITE + r" for (?P<query>.+)", "social.search"),
    (r"(?:look for|look up|find me|find|search for) (?P<query>.+?) on " + _SITE, "social.search"),
    (r"what(?:'s| is| are) (?:people )?(?:trending|talking about|popular)(?: right now| today)? on " + _SITE + r"(?: right now| today)?", "social.trending"),
    (r"what(?:'s| is) trending(?: right now| today)?", "social.trending"),
    (r"(?:what(?:'s| is) (?:on|in)|check|read me|summari[sz]e) my " + _SITE + r" (?P<which>feed|timeline|notifications|home)", "social.feed"),
    (r"(?:what(?:'s| is) (?:on|in)|check|read me|summari[sz]e) my (?P<which>feed|timeline|notifications) on " + _SITE, "social.feed"),
    # history
    (r"what (?:have i|was i|did i) been (?:looking for|searching for|searching|looking at|looking up|browsing)(?: online| lately| recently| today| this week)?", "history.recent"),
    (r"what (?:was i|have i been|did i) (?:looking for|searching for|search for|look up|looking up|looking at)(?: online| lately| recently| today| yesterday| this week)?", "history.recent"),
    # news
    (r"what(?:'s| is) (?:going on|happening)(?: today| in the world| in the news| right now)?", "news.today"),
    (r"(?:what(?:'s| is) )?(?:in )?the news(?: today)?", "news.today"),
    (r"(?:tell me|give me|read me) the (?:news|headlines)(?: today)?", "news.today"),
    # read a page
    (r"(?:read|open|read me|summari[sz]e)(?: me)?(?: this| that| the)?(?: page| link| article)?[:,]?\s+" + _URL, "web.read"),
    (r"(?:read|open|read me)(?: me)? the (?P<ordinal>first|top|1st|second|2nd|third|3rd|fourth|fifth)(?: result| link| one)", "web.read"),
    # search the web (last: the widest)
    (r"(?:look for|look up|find me|search for|search the web for|search the internet for|search online for|google|web search|search)\s+(?P<query>.+)", "web.search"),
)]
_NOT_SEARCH = re.compile(r"^(my |a reminder|reminders?|a timer|time|the time|out\b|after\b)")


def parse(text: str, last_links: Optional[list[str]] = None) -> Optional[tuple[str, dict[str, Any]]]:
    t = normalise(text or "")
    if not t or len(t) > 400:
        return None
    for pattern, tool in RULES:
        m = pattern.match(t)
        if not m:
            continue
        groups = [g for g in m.groups() if g]
        site = next((SITE_IDS[g] for g in groups if g in SITE_IDS), None)
        url = next((g for g in groups if g.startswith(("http://", "https://"))), None)
        d = m.groupdict()
        if tool == "web.search":
            query = d["query"].strip(" ?.")
            if _NOT_SEARCH.match(query) or len(query) < 2:
                return None
            return tool, {"query": _original(text, query)}
        if tool == "social.search":
            return tool, {"site": site or "reddit", "query": _original(text, d["query"].strip(" ?."))}
        if tool == "social.trending":
            return tool, {"site": site or "x"}
        if tool == "social.feed":
            which = "notifications" if d.get("which") == "notifications" else "feed"
            return tool, {"site": site or "x", "which": which}
        if tool in ("social.post", "social.reply"):
            body = _tail(text, d["text"].strip())
            if tool == "social.reply":
                return "social.post", {"site": site or "x", "kind": "reply", "text": body,
                                       "target": _status_id(url or "")}
            return "social.post", {"site": site or "x", "kind": "post", "text": body}
        if tool == "history.recent":
            return tool, {}
        if tool == "news.today":
            return tool, {}
        if tool == "web.read":
            if url:
                return tool, {"url": _original(text, url)}
            index = _ORDINAL[d["ordinal"]]
            if last_links and index < len(last_links):
                return tool, {"url": last_links[index]}
            return None
    return None


def _original(text: str, lowered: str) -> str:
    """The person's own casing for a part found in the normalised text (a URL's path, a name in a post)."""
    i = text.lower().replace("\u2019", "'").find(lowered)
    return text[i:i + len(lowered)] if i >= 0 else lowered


def _tail(text: str, lowered: str) -> str:
    """What they dictated, in their own case, to the end (normalise dropped its closing "!" or "?"): the stretch of
    `text` matching `lowered` word by word that only punctuation follows, so "Post on X: on" gives "on", not
    "on X: on", and "Post on X: Hi  There" keeps "Hi  There"."""
    words = lowered.split()
    if not words:
        return lowered
    body = r"[\s\W]+".join(re.escape(w).replace("'", "['\u2019]") for w in words)
    for m in re.finditer(r"(?=(" + body + r"))", text, flags=re.IGNORECASE):
        if not text[m.start() + len(m.group(1)):].strip(" \t\n.,!?;:'\")\u2019"):
            return text[m.start():].strip()
    return lowered


def _status_id(url: str) -> str:
    m = re.search(r"/status/(\d+)", url)
    return m.group(1) if m else ""
