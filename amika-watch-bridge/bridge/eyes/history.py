"""history.recent: what the person has been looking for, from the Mac's own Safari and Chrome history.

Read-only: each database (with its -wal) is copied to a private temporary folder and opened there read-only, so the
browser's file is never locked, changed or truncated; the copy is deleted at once. macOS asks for Full Disk Access
for Safari's file; without it she says so and where to turn it on.

What comes back is summarized by topic (their searches first, then the sites they spent visits on), so she can
follow up ("you were looking at flights to Lisbon"). It is never sent anywhere, never logged, never saved by her;
Delete All has nothing of it to delete and never touches the browser's own history. Default AGENT.md: ask first.

Safari: History.db, `history_items` (url, visit_count) and `history_visits` (history_item, visit_time in seconds
since 2001-01-01, title). Chrome: History, `urls` (url, title, visit_count, last_visit_time in microseconds since
1601-01-01) and `keyword_search_terms` (term, url_id). Searches in Safari are read from the search engines' URLs.
"""
from __future__ import annotations

import os
import shutil
import sqlite3
import sys
import tempfile
from collections import Counter
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Optional
from urllib.parse import parse_qs, urlsplit

from . import untrusted
from .tool import Item, Result

APPLE_EPOCH = datetime(2001, 1, 1, tzinfo=timezone.utc)
CHROME_EPOCH = datetime(1601, 1, 1, tzinfo=timezone.utc)
DEFAULT_DAYS = 3
MAX_ROWS = 2000
# Search engines' query parameters: host suffix -> parameter.
SEARCH_PARAMS = {"google.": "q", "bing.com": "q", "duckduckgo.com": "q", "search.yahoo.com": "p", "youtube.com": "search_query",
                 "ecosia.org": "q", "search.brave.com": "q", "amazon.": "k", "reddit.com": "q", "x.com": "q",
                 "kagi.com": "q", "startpage.com": "query"}
STOP = {"the", "a", "an", "to", "for", "of", "in", "on", "and", "or", "is", "how", "what", "best", "near", "me", "my",
        "with", "vs", "from", "at", "by", "do", "i", "can", "does", "are", "you", "it"}
NO_ACCESS = ("I can't read your browsing history yet: your Mac needs to let me. Turn on Full Disk Access for Amika in "
             "System Settings, Privacy & Security, Full Disk Access.")


@dataclass(frozen=True)
class Visit:
    url: str
    title: str
    at: datetime
    search: str = ""  # the search terms, when this was a search
    browser: str = ""


def default_paths(env=os.environ) -> dict[str, Path]:
    home = Path(env.get("HOME") or Path.home())
    if sys.platform != "darwin" and not env.get("AMIKA_HISTORY_ANY_OS"):
        return {}
    return {"safari": home / "Library" / "Safari" / "History.db",
            "chrome": home / "Library" / "Application Support" / "Google" / "Chrome" / "Default" / "History"}


def _copy(path: Path, into: Path) -> Path:
    target = into / path.name
    shutil.copyfile(path, target)
    for suffix in ("-wal", "-shm"):
        side = path.with_name(path.name + suffix)
        if side.exists():
            shutil.copyfile(side, into / (path.name + suffix))
    return target


def _open(path: Path) -> sqlite3.Connection:
    return sqlite3.connect(f"file:{path}?mode=ro", uri=True)


def search_terms(url: str) -> str:
    parts = urlsplit(url)
    host = (parts.hostname or "").lower()
    for suffix, param in SEARCH_PARAMS.items():
        if suffix in host:
            got = parse_qs(parts.query).get(param, [""])[0].strip()
            return " ".join(got.split())[:120]
    return ""


def read_safari(path: Path, since: datetime) -> list[Visit]:
    cutoff = (since - APPLE_EPOCH).total_seconds()
    with _open(path) as conn:
        rows = conn.execute(
            "SELECT i.url, v.title, v.visit_time FROM history_visits v JOIN history_items i ON i.id = v.history_item "
            "WHERE v.visit_time >= ? ORDER BY v.visit_time DESC LIMIT ?", (cutoff, MAX_ROWS)).fetchall()
    return [Visit(url or "", title or "", APPLE_EPOCH + timedelta(seconds=float(t)), search_terms(url or ""), "safari")
            for url, title, t in rows]


def read_chrome(path: Path, since: datetime) -> list[Visit]:
    cutoff = int((since - CHROME_EPOCH).total_seconds() * 1_000_000)
    with _open(path) as conn:
        rows = conn.execute("SELECT id, url, title, last_visit_time FROM urls WHERE last_visit_time >= ? "
                            "ORDER BY last_visit_time DESC LIMIT ?", (cutoff, MAX_ROWS)).fetchall()
        try:
            terms = dict(conn.execute("SELECT url_id, term FROM keyword_search_terms").fetchall())
        except sqlite3.DatabaseError:
            terms = {}
    return [Visit(url or "", title or "", CHROME_EPOCH + timedelta(microseconds=int(t)),
                  " ".join(str(terms.get(i) or search_terms(url or "")).split())[:120], "chrome")
            for i, url, title, t in rows]


READERS = {"safari": read_safari, "chrome": read_chrome}


def read_all(paths: dict[str, Path], since: datetime) -> tuple[list[Visit], list[str]]:
    """(the visits since `since`, newest first; the browsers whose file could not be read for want of permission)."""
    visits: list[Visit] = []
    denied: list[str] = []
    for browser, path in paths.items():
        if not path.exists():
            continue
        with tempfile.TemporaryDirectory(prefix="amika-history-") as tmp:
            os.chmod(tmp, 0o700)
            try:
                copy = _copy(path, Path(tmp))
            except PermissionError:
                denied.append(browser)
                continue
            except OSError:
                continue
            try:
                visits.extend(READERS[browser](copy, since))
            except sqlite3.DatabaseError:
                continue
    visits.sort(key=lambda v: v.at, reverse=True)
    return visits, denied


def _site(url: str) -> str:
    host = (urlsplit(url).hostname or "").lower()
    return host[4:] if host.startswith("www.") else host


def summarize(visits: list[Visit], limit: int = 8) -> list[Item]:
    """By topic: their searches (the same terms once, most recent first), then the sites they visited most, each with
    the page titles seen there. Search-engine result pages are not counted as sites."""
    items: list[Item] = []
    seen: set[str] = set()
    for v in visits:
        key = v.search.lower()
        if v.search and key not in seen:
            seen.add(key)
            items.append(untrusted.item(v.search, v.url, "searched", v.browser, v.at.isoformat(timespec="minutes")))
    searches = items[: max(3, limit // 2)]
    sites = Counter(_site(v.url) for v in visits if not v.search and _site(v.url))
    out = list(searches)
    for site, count in sites.most_common():
        if len(out) >= limit:
            break
        titles = []
        for v in visits:
            if _site(v.url) == site and v.title and v.title not in titles:
                titles.append(v.title)
            if len(titles) >= 3:
                break
        out.append(untrusted.item(site, "https://" + site, "; ".join(titles), "visited", f"{count} visits"))
    return out[:limit]


def topics(visits: list[Visit], n: int = 3) -> list[str]:
    """The words their searches came back to most, for her line."""
    words = Counter()
    for term in {v.search.lower() for v in visits if v.search}:
        for w in term.split():
            if w not in STOP and len(w) > 2:
                words[w] += 1
    return [w for w, _ in words.most_common(n)]


class History:
    def __init__(self, now, paths: Optional[dict[str, Path]] = None):
        self.now = now
        self.paths = paths if paths is not None else default_paths()

    async def recent(self, args: dict) -> Result:
        import asyncio
        days = int(args.get("days", DEFAULT_DAYS))
        since = self.now().astimezone(timezone.utc) - timedelta(days=days)
        if not self.paths:
            return Result("history.recent", False, "I can only read browsing history on your Mac.", error="unsupported")
        visits, denied = await asyncio.to_thread(read_all, self.paths, since)
        query = (args.get("about") or "").lower().strip()
        if query:
            visits = [v for v in visits if query in (v.search + " " + v.title + " " + v.url).lower()]
        if not visits and denied:
            return Result("history.recent", False, NO_ACCESS, error="no_permission")
        if not visits:
            return Result("history.recent", True, "I don't see anything you looked for in that time.", done=True)
        items = summarize(visits)
        searches = [i.title for i in items if i.snippet == "searched" and i.title != untrusted.WITHHELD][:3]
        if searches:
            said = "Lately you've been looking for " + (", ".join(searches[:-1]) + " and " + searches[-1]
                                                        if len(searches) > 1 else searches[0]) + "."
        else:
            said = "Lately you've mostly been on " + ", ".join(i.title for i in items[:3]) + "."
        return Result("history.recent", True, said, items=items, done=True)
