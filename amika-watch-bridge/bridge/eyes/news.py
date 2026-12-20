"""news.today: "what's going on today", with no account: public RSS for top news and Google Trends' daily trending
searches for the person's country.

The country is the device's own region (the iPhone sends its locale's region with the call; on the Mac, the system
locale), used for that request and never written down: not to the repo, not to a setting, not to a log.
Feeds are parsed with htmltext in its XML mode: no entity expansion, no external fetches.
"""
from __future__ import annotations

import os
import re
import subprocess  # nosec B404 - one fixed command, no shell, no input from outside
import sys
from typing import Optional

from . import htmltext, untrusted
from .fetch import Fetcher
from .tool import Item, Result

TRENDS_RSS = "https://trends.google.com/trending/rss?geo={cc}"
NEWS_RSS = "https://news.google.com/rss?hl={lang}-{cc}&gl={cc}&ceid={cc}:{lang}"
WORLD_RSS = "https://feeds.bbci.co.uk/news/world/rss.xml"
_CC = re.compile(r"^[A-Z]{2}$")


def country_from(locale: Optional[str]) -> Optional[str]:
    """"en_US", "en-GB", "fr_FR.UTF-8", "en_US@rg=gbzzzz" -> "US", "GB", "FR", "GB" (a region override wins)."""
    if not locale:
        return None
    m = re.search(r"@rg=([a-zA-Z]{2})", locale)
    if m:
        return m.group(1).upper()
    base = locale.split(".")[0].split("@")[0].replace("-", "_")
    parts = base.split("_")
    for part in parts[1:]:
        if _CC.match(part.upper()) and len(part) == 2:
            return part.upper()
    return None


def language_from(locale: Optional[str]) -> str:
    base = (locale or "en").split(".")[0].replace("-", "_").split("_")[0].lower()
    return base if re.fullmatch(r"[a-z]{2,3}", base) else "en"


def mac_locale(env=os.environ) -> Optional[str]:  # pragma: no cover - reads the Mac's own setting
    if sys.platform == "darwin":
        try:
            out = subprocess.run(["/usr/bin/defaults", "read", "-g", "AppleLocale"], capture_output=True, text=True,
                                 timeout=3, check=False)  # nosec B603 - fixed arguments
            if out.returncode == 0 and out.stdout.strip():
                return out.stdout.strip()
        except (OSError, subprocess.SubprocessError):
            pass
    return env.get("LC_ALL") or env.get("LANG")


def _plain(text: str) -> str:
    """A feed's description is often HTML in CDATA: its text only."""
    return htmltext.parse(text).text() if "<" in text else text


def parse_feed(xml: str, source: str, limit: int = 8) -> list[Item]:
    root = htmltext.parse(xml, xml=True)
    out: list[Item] = []
    for entry in htmltext.find_all(root, lambda n: n.tag in ("item", "entry")):
        def child(*names: str) -> Optional[htmltext.Node]:
            return next((c for c in entry.children if isinstance(c, htmltext.Node) and c.tag in names), None)
        title = child("title")
        link = child("link")
        href = (link.get("href") or link.text()) if link is not None else ""
        desc = child("description", "summary", "ht:news_item_title")
        traffic = child("ht:approx_traffic")
        when = child("pubdate", "updated", "published")
        snippet = _plain(desc.text()) if desc is not None else ""
        if traffic is not None:
            snippet = (traffic.text() + " searches" + (": " + snippet if snippet else "")).strip()
        got = untrusted.item(_plain(title.text()) if title is not None else "", href, snippet, source,
                             when.text() if when is not None else "")
        if got.title:
            out.append(got)
        if len(out) >= limit:
            break
    return out


class News:
    def __init__(self, fetcher: Fetcher, locale=mac_locale):
        self.fetcher, self.locale = fetcher, locale

    async def _feed(self, url: str, source: str, limit: int) -> list[Item]:
        try:
            page = await self.fetcher.get(url)
        except Exception:  # noqa: BLE001 - one feed down: the others still answer
            return []
        return parse_feed(page.text, source, limit) if page.status == 200 else []

    async def today(self, args: dict) -> Result:
        locale = args.get("locale") or self.locale()
        cc = (args.get("country") or country_from(locale) or "").upper()
        lang = language_from(locale)
        parts: list[str] = []
        items: list[Item] = []
        if _CC.match(cc):
            trends = await self._feed(TRENDS_RSS.format(cc=cc), "google-trends", 6)
            news = await self._feed(NEWS_RSS.format(cc=cc, lang=lang), "google-news", 6)
        else:
            trends, news = [], []
        if not news:
            news = await self._feed(WORLD_RSS, "bbc-world", 6)
        clean = lambda xs: [i.title for i in xs if i.title != untrusted.WITHHELD]  # noqa: E731
        if news:
            parts.append("In the news: " + "; ".join(clean(news)[:3]) + ".")
        if trends:
            parts.append("People are searching for " + ", ".join(clean(trends)[:4]) + ".")
        items = news + trends
        if not items:
            return Result("news.today", False, "I couldn't reach the news just now.", error="unavailable")
        return Result("news.today", True, " ".join(parts), items=items, done=True)
