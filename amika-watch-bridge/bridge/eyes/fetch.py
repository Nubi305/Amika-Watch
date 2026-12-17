"""Fetching outside pages for web.read, search and RSS: public addresses only, capped in size and time.

The Mac runs her brain, the Bridge, Home Assistant and maybe a router page on its network: a link in a search result
or a page must never make her fetch one of those (server-side request forgery). Every hop (redirects followed one at
a time, at most MAX_REDIRECTS) is checked: http or https, a host name that resolves only to public addresses. The
body is read up to MAX_BYTES and then cut; only text types are read. Nothing fetched is logged.
"""
from __future__ import annotations

import asyncio
import ipaddress
import socket
from dataclasses import dataclass
from typing import Awaitable, Callable, Optional
from urllib.parse import urljoin, urlsplit

import httpx

MAX_BYTES = 2_000_000
MAX_REDIRECTS = 4
TIMEOUT_S = 12.0
USER_AGENT = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
TEXT_TYPES = ("text/html", "application/xhtml+xml", "text/plain", "application/rss+xml", "application/atom+xml",
              "application/xml", "text/xml", "application/json")

Resolver = Callable[[str], Awaitable[list[str]]]


class Blocked(Exception):
    """The address is not one she may fetch (not public, not http(s))."""


class FetchFailed(Exception):
    pass


@dataclass
class Page:
    url: str
    status: int
    content_type: str
    text: str
    cut: bool = False


async def system_resolver(host: str) -> list[str]:
    infos = await asyncio.to_thread(socket.getaddrinfo, host, None, proto=socket.IPPROTO_TCP)
    return sorted({info[4][0] for info in infos})


def public(address: str) -> bool:
    try:
        ip = ipaddress.ip_address(address.split("%")[0])
    except ValueError:
        return False
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    return ip.is_global and not (ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_multicast
                                 or ip.is_reserved or ip.is_unspecified)


async def check_url(url: str, resolver: Resolver) -> None:
    parts = urlsplit(url)
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise Blocked("not an http(s) link")
    if parts.username or parts.password:
        raise Blocked("a link with a login in it")
    host = parts.hostname.rstrip(".").lower()
    if host == "localhost" or host.endswith((".localhost", ".local", ".internal", ".lan", ".home.arpa")):
        raise Blocked("a local address")
    try:
        ipaddress.ip_address(host)
        addresses = [host]
    except ValueError:
        try:
            addresses = await resolver(host)
        except OSError as exc:
            raise FetchFailed("could not resolve") from exc
    if not addresses or not all(public(a) for a in addresses):
        raise Blocked("not a public address")


class Fetcher:
    """GET (and the one POST DuckDuckGo's HTML search takes) with the checks above. `transport` and `resolver` are
    for tests (httpx.MockTransport and a made-up address book: no live network)."""

    def __init__(self, transport: Optional[httpx.AsyncBaseTransport] = None, resolver: Resolver = system_resolver,
                 max_bytes: int = MAX_BYTES, timeout_s: float = TIMEOUT_S):
        self.transport, self.resolver, self.max_bytes, self.timeout_s = transport, resolver, max_bytes, timeout_s

    async def get(self, url: str, *, params: Optional[dict] = None, data: Optional[dict] = None,
                  headers: Optional[dict] = None) -> Page:
        method = "POST" if data is not None else "GET"
        async with httpx.AsyncClient(transport=self.transport, timeout=self.timeout_s, follow_redirects=False,
                                     headers={"User-Agent": USER_AGENT, "Accept-Language": "en;q=0.9, *;q=0.5",
                                              **(headers or {})}) as client:
            for _ in range(MAX_REDIRECTS + 1):
                await check_url(url, self.resolver)
                request = client.build_request(method, url, params=params, data=data)
                try:
                    response = await client.send(request, stream=True)
                except httpx.HTTPError as exc:
                    raise FetchFailed("network") from exc
                try:
                    if response.status_code in (301, 302, 303, 307, 308) and response.headers.get("location"):
                        url = urljoin(str(response.url), response.headers["location"])
                        params = None
                        if response.status_code == 303 or response.status_code in (301, 302):
                            method, data = "GET", None
                        continue
                    kind = response.headers.get("content-type", "").split(";")[0].strip().lower()
                    if kind and kind not in TEXT_TYPES:
                        raise FetchFailed("not a text page")
                    body, cut = bytearray(), False
                    async for chunk in response.aiter_bytes():
                        body.extend(chunk)
                        if len(body) > self.max_bytes:
                            del body[self.max_bytes:]
                            cut = True
                            break
                    encoding = response.encoding or "utf-8"
                    try:
                        text = body.decode(encoding, errors="replace")
                    except LookupError:
                        text = body.decode("utf-8", errors="replace")
                    return Page(str(response.url), response.status_code, kind, text, cut)
                finally:
                    await response.aclose()
        raise FetchFailed("too many redirects")
