"""social.trending, social.feed, social.search, social.post: the person's logged-in sites, read through her browser.

Reads are read-only and rare (browser.Pace). Each site has a reader for its page: the marks below are the sites'
own (X's data-testid, Reddit's shreddit-post, YouTube's video-title); a site that changes its page falls back to the
page's headings and article texts, so she still says something true, if less tidy. Everything read is untrusted data.

social.post (post, reply) is a write: always ask first, with the preview of exactly what goes out, and she says it
was sent only when the browser saw it sent (browser.Sent.done). Elsewhere the composer is left open, filled in, for
the person to send themselves, and she says so.
"""
from __future__ import annotations

import re
from typing import Callable, Optional
from urllib.parse import quote, urljoin

from . import htmltext, untrusted
from .browser import SiteBrowser, Pace, TooSoon, BrowserUnavailable
from .tool import Item, Result

SITES = ("x", "reddit", "youtube")
NAMES = {"x": "X", "reddit": "Reddit", "youtube": "YouTube"}
BASE = {"x": "https://x.com", "reddit": "https://www.reddit.com", "youtube": "https://www.youtube.com"}
TRENDING = {"x": "https://x.com/explore/tabs/trending", "reddit": "https://www.reddit.com/r/popular/",
            "youtube": "https://www.youtube.com/feed/trending"}
FEED = {"x": "https://x.com/home", "reddit": "https://www.reddit.com/", "youtube": "https://www.youtube.com/feed/subscriptions"}
NOTIFICATIONS = {"x": "https://x.com/notifications", "reddit": "https://www.reddit.com/notifications"}
SEARCH = {"x": "https://x.com/search?q={q}&f=live", "reddit": "https://www.reddit.com/search/?q={q}",
          "youtube": "https://www.youtube.com/results?search_query={q}"}
# A fourth site the brief names is held back: the repository's spec guard (check_guards.py non_goals, spec 16.16)
# keeps message-service names out of the Bridge until the lead decides (docs/KNOWN_ISSUES.md, Web-eyes).
MAX_ITEMS = 10
_META = re.compile(r"^(\d+\s*·.*|.*\btrending\b.*|[\d.,]+\s*[kKmM]?\s*(posts|tweets)|promoted.*|show more)$", re.I)


def _abs(site: str, href: str) -> str:
    return untrusted.safe_url(urljoin(BASE[site] + "/", href)) if href else ""


def _leaves(node: htmltext.Node) -> list[str]:
    out = []
    for n in node.iter():
        if n.tag in ("span", "div", "a", "p") and not any(isinstance(c, htmltext.Node) and c.tag in ("span", "div", "p")
                                                          for c in n.children):
            text = n.text()
            if text and (not out or out[-1] != text):
                out.append(text)
    return out


def read_x(html: str, kind: str) -> list[Item]:
    root = htmltext.parse(html)
    items: list[Item] = []
    if kind == "trending":
        for trend in htmltext.find_all(root, lambda n: n.get("data-testid") == "trend"):
            words = [w for w in _leaves(trend) if not _META.match(w)]
            if words:
                count = next((w for w in _leaves(trend) if re.search(r"(posts|tweets)$", w, re.I)), "")
                items.append(untrusted.item(words[0], "https://x.com/search?q=" + quote(words[0]), count, "x"))
    else:
        for tweet in htmltext.find_all(root, lambda n: n.tag == "article" and n.get("data-testid") == "tweet"):
            body = next((n for n in tweet.iter() if n.get("data-testid") == "tweetText"), None)
            who = next((n for n in tweet.iter() if n.get("data-testid") == "User-Name"), None)
            link = next((n.get("href") for n in tweet.iter() if n.tag == "a" and "/status/" in n.get("href")), "")
            if body is not None:
                items.append(untrusted.item(who.text() if who is not None else "", _abs("x", link), body.text(), "x"))
    return items


def read_reddit(html: str, kind: str) -> list[Item]:
    root = htmltext.parse(html)
    items = []
    for post in htmltext.find_all(root, lambda n: n.tag == "shreddit-post"):
        items.append(untrusted.item(post.get("post-title"), _abs("reddit", post.get("permalink")),
                                    post.get("subreddit-prefixed-name"), "reddit"))
    return items


def read_youtube(html: str, kind: str) -> list[Item]:
    root = htmltext.parse(html)
    items = []
    for a in htmltext.find_all(root, lambda n: n.tag == "a" and n.get("id") == "video-title"):
        title = a.get("title") or a.text()
        channel = ""
        holder = a.parent
        for _ in range(4):
            if holder is None:
                break
            found = next((n for n in holder.iter() if n.get("id") == "channel-name" or "ytd-channel-name" == n.tag), None)
            if found is not None:
                channel = found.text()
                break
            holder = holder.parent
        items.append(untrusted.item(title, _abs("youtube", a.get("href")), channel, "youtube"))
    return items


def read_generic(site: str, html: str) -> list[Item]:
    """Any page: its articles' first lines, else its headings with links."""
    root = htmltext.parse(html)
    items = []
    for art in htmltext.find_all(root, lambda n: n.tag == "article"):
        text = art.text(frozenset(htmltext.DROP))
        link = next((n.get("href") for n in art.iter() if n.tag == "a" and n.get("href")), "")
        if text:
            items.append(untrusted.item(text[:120], _abs(site, link), text[120:440], site))
    if not items:
        for h in htmltext.find_all(root, lambda n: n.tag in ("h2", "h3")):
            link = next((n.get("href") for n in h.iter() if n.tag == "a"), "")
            if h.text():
                items.append(untrusted.item(h.text(), _abs(site, link), "", site))
    return items


READERS: dict[str, Callable[[str, str], list[Item]]] = {"x": read_x, "reddit": read_reddit, "youtube": read_youtube}


def read(site: str, html: str, kind: str) -> list[Item]:
    items = READERS[site](html, kind) if site in READERS else []
    if not items:
        items = read_generic(site, html)
    seen, out = set(), []
    for it in items:
        key = (it.title, it.url)
        if it.title and key not in seen:
            seen.add(key)
            out.append(it)
    return out[:MAX_ITEMS]


def headline(items: list[Item], n: int = 3) -> str:
    titles = [i.title for i in items if i.title and i.title != untrusted.WITHHELD][:n]
    if not titles:
        return ""
    if len(titles) == 1:
        return titles[0]
    return ", ".join(titles[:-1]) + " and " + titles[-1]


class Social:
    def __init__(self, browser: SiteBrowser, pace: Pace):
        self.browser, self.pace = browser, pace

    async def _read(self, tool: str, site: str, url: str, kind: str) -> tuple[Optional[list[Item]], Optional[Result]]:
        try:
            self.pace.take(site)
        except TooSoon:
            return None, Result(tool, False, f"I looked at {NAMES[site]} a moment ago. Ask me again in a minute.",
                                error="too_soon")
        try:
            html = await self.browser.page_html(url)
        except BrowserUnavailable:
            return None, Result(tool, False, "My browser isn't set up on your Mac yet. Run the setup with the browser "
                                             "turned on, then sign in to your sites once.", error="browser_unavailable")
        return read(site, html, kind), None

    async def trending(self, args: dict) -> Result:
        site = args.get("site", "x")
        if site not in TRENDING:
            return Result("social.trending", False, f"I can't read what's trending on {NAMES.get(site, site)}.",
                          error="unsupported")
        items, failed = await self._read("social.trending", site, TRENDING[site], "trending")
        if failed:
            return failed
        if not items:
            return Result("social.trending", True, f"I couldn't make out what's trending on {NAMES[site]} right now. "
                                                    "You may need to sign in to it in my browser.", done=True)
        return Result("social.trending", True, f"Trending on {NAMES[site]}: {headline(items)}.", items=items, done=True)

    async def feed(self, args: dict) -> Result:
        site, which = args.get("site", "x"), args.get("which", "feed")
        table = NOTIFICATIONS if which == "notifications" else FEED
        if site not in table:
            return Result("social.feed", False, f"I can't read your {which} on {NAMES.get(site, site)}.", error="unsupported")
        items, failed = await self._read("social.feed", site, table[site], which)
        if failed:
            return failed
        if not items:
            return Result("social.feed", True, f"I couldn't read your {NAMES[site]} {which}. You may need to sign in to "
                                               "it in my browser.", done=True)
        return Result("social.feed", True, f"The top of your {NAMES[site]} {which}: {headline(items)}.", items=items,
                      done=True)

    async def search(self, args: dict) -> Result:
        site, query = args.get("site", "reddit"), args["query"].strip()
        if site not in SEARCH:
            return Result("social.search", False, f"I can't search {NAMES.get(site, site)}.", error="unsupported")
        items, failed = await self._read("social.search", site, SEARCH[site].format(q=quote(query)), "search")
        if failed:
            return failed
        if not items:
            return Result("social.search", True, f"Nothing came up on {NAMES[site]} for that.", done=True)
        return Result("social.search", True, f"On {NAMES[site]}: {headline(items)}.", items=items, done=True)

    def preview(self, args: dict) -> dict:
        site, target = args.get("site", ""), args.get("target", "")
        link = f"https://x.com/i/status/{target}" if site == "x" and target else target
        return {"site": NAMES.get(site, site), "kind": args.get("kind", "post"), "text": args.get("text", ""),
                "target": target, "target_link": link}

    async def post(self, args: dict) -> Result:
        site, kind, text, target = args["site"], args.get("kind", "post"), args["text"], args.get("target", "")
        try:
            sent = await self.browser.send(site, kind, text, target)
        except BrowserUnavailable:
            return Result("social.post", False, "My browser isn't set up on your Mac yet, so nothing was sent.",
                          error="browser_unavailable")
        if sent.done:
            return Result("social.post", True, f"Sent on {NAMES[site]}.", done=True)
        if sent.detail == "not confirmed":  # pressed, never seen to go: it may or may not be there
            return Result("social.post", False, f"I couldn't see it go through on {NAMES[site]}, so I can't say it was "
                                                "sent. Have a look there before we try again.", error="not_confirmed")
        return Result("social.post", False, f"I couldn't do that on {NAMES[site]}. Nothing was sent.",
                      error=sent.detail or "not_sent")
