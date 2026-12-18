"""web.search: free and private. A local SearXNG first (setup-mac.sh --web-search on), DuckDuckGo's HTML page when
SearXNG is not running. Results are titles, links and snippets, each untrusted data (untrusted.item).

SearXNG is open source metasearch run on the Mac itself (127.0.0.1): the query leaves the Mac only as SearXNG's own
anonymous requests to the engines it asks. Its JSON API is `GET /search?q=…&format=json` (the settings file
setup-mac.sh writes turns the json format on). DuckDuckGo's HTML endpoint needs no key and no account.
"""
from __future__ import annotations

from typing import Optional, Protocol
from urllib.parse import parse_qs, unquote, urlsplit

import httpx

from . import htmltext, untrusted
from .fetch import Fetcher
from .tool import Item

SEARXNG_URL = "http://127.0.0.1:8888"
DDG_URL = "https://html.duckduckgo.com/html/"
MAX_RESULTS = 8


class SearchBackend(Protocol):
    name: str

    async def search(self, query: str, limit: int) -> list[Item]: ...


class SearchUnavailable(Exception):
    pass


class Searxng:
    name = "searxng"

    def __init__(self, base_url: str = SEARXNG_URL, transport: Optional[httpx.AsyncBaseTransport] = None,
                 timeout_s: float = 8.0):
        host = urlsplit(base_url).hostname or ""
        if host not in ("127.0.0.1", "localhost", "::1"):
            raise ValueError("SearXNG runs on this Mac: a loopback address only")
        self.base_url, self.transport, self.timeout_s = base_url.rstrip("/"), transport, timeout_s

    async def search(self, query: str, limit: int) -> list[Item]:
        try:
            async with httpx.AsyncClient(transport=self.transport, timeout=self.timeout_s) as client:
                r = await client.get(self.base_url + "/search", params={"q": query, "format": "json", "safesearch": "1"})
            if r.status_code != 200:
                raise SearchUnavailable(f"searxng {r.status_code}")
            data = r.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise SearchUnavailable("searxng") from exc
        out: list[Item] = []
        for row in data.get("results", []) if isinstance(data, dict) else []:
            if not isinstance(row, dict):
                continue
            got = untrusted.item(row.get("title"), str(row.get("url") or ""), row.get("content"), self.name,
                                 str(row.get("publishedDate") or ""))
            if got.url and got.title and all(got.url != o.url for o in out):
                out.append(got)
            if len(out) >= limit:
                break
        return out


def _ddg_link(href: str) -> str:
    """DuckDuckGo wraps each result in //duckduckgo.com/l/?uddg=<the link>: the link itself."""
    if href.startswith("//"):
        href = "https:" + href
    parts = urlsplit(href)
    if parts.hostname and parts.hostname.endswith("duckduckgo.com") and parts.path.startswith("/l/"):
        target = parse_qs(parts.query).get("uddg", [""])[0]
        return unquote(target)
    return href


def parse_ddg(html: str, limit: int) -> list[Item]:
    root = htmltext.parse(html)
    out: list[Item] = []
    for block in htmltext.find_all(root, lambda n: "result" in n.get("class").split()):
        if "result--ad" in block.get("class").split():  # an advert, not a result
            continue
        link = next((n for n in block.iter() if n.tag == "a" and "result__a" in n.get("class").split()), None)
        if link is None:
            continue
        snippet = next((n for n in block.iter() if "result__snippet" in n.get("class").split()), None)
        got = untrusted.item(link.text(), _ddg_link(link.get("href")), snippet.text() if snippet else "", "duckduckgo")
        if got.url and got.title and all(got.url != o.url for o in out):
            out.append(got)
        if len(out) >= limit:
            break
    return out


class DuckDuckGoHtml:
    name = "duckduckgo"

    def __init__(self, fetcher: Fetcher, url: str = DDG_URL):
        self.fetcher, self.url = fetcher, url

    async def search(self, query: str, limit: int) -> list[Item]:
        try:
            page = await self.fetcher.get(self.url, data={"q": query, "kl": "wt-wt"})
        except Exception as exc:  # noqa: BLE001 - Blocked / FetchFailed / network: the search is unavailable
            raise SearchUnavailable("duckduckgo") from exc
        if page.status != 200:
            raise SearchUnavailable(f"duckduckgo {page.status}")
        return parse_ddg(page.text, limit)


class Search:
    """SearXNG, then the fallbacks in order; the first that answers wins (an empty answer counts as an answer)."""

    def __init__(self, backends: list[SearchBackend]):
        self.backends = backends

    async def search(self, query: str, limit: int = MAX_RESULTS) -> tuple[list[Item], str]:
        for backend in self.backends:
            try:
                return await backend.search(query, limit), backend.name
            except SearchUnavailable:
                continue
        raise SearchUnavailable("no search backend answered")
