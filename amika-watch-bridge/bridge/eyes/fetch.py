"""Fetching outside pages for web.read, search and RSS: public addresses only, capped in size and time.

The Mac runs her brain, the Bridge, Home Assistant and maybe a router page on its network: a link in a search result
or a page must never make her fetch one of those (server-side request forgery). Every hop (redirects followed one at
a time, at most MAX_REDIRECTS) is checked: http or https, a host name that resolves only to public addresses, and the connection goes to the
address that was checked (no second lookup for a rebinding name server to answer). The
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
TIMEOUT_S = 8.0  # each step: connect, each read
DEADLINE_S = 15.0  # the whole fetch, redirects and body included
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


async def check_url(url: str, resolver: Resolver) -> list[str]:
    """The addresses `url`'s host resolves to, every one public; Blocked (or FetchFailed) otherwise."""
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
    return list(addresses)


def pinned(url: str, address: str) -> tuple[str, str, str]:
    """`url` with its host replaced by the checked `address` (so the connection goes to exactly that address, with
    no second lookup a rebinding name server could answer differently), the Host header and the TLS name to keep."""
    parts = urlsplit(url)
    host = parts.hostname or ""
    ip = address.split("%")[0]
    literal = f"[{ip}]" if ":" in ip else ip
    netloc = literal + (f":{parts.port}" if parts.port else "")
    host_header = (f"[{host}]" if ":" in host else host) + (f":{parts.port}" if parts.port else "")
    return parts._replace(netloc=netloc).geturl(), host_header, host


class Fetcher:
    """GET (and the one POST DuckDuckGo's HTML search takes) with the checks above. `transport` and `resolver` are
    for tests (httpx.MockTransport and a made-up address book: no live network).

    Each hop resolves the host once, checks every address, and connects to the first checked address itself (the
    URL's host replaced by it, the Host header and the TLS server name kept: the certificate is still checked
    against the name). No proxy from the environment is used, so nothing resolves the name again. `deadline_s`
    bounds the whole fetch, redirects and body included; `timeout_s` each step."""

    def __init__(self, transport: Optional[httpx.AsyncBaseTransport] = None, resolver: Resolver = system_resolver,
                 max_bytes: int = MAX_BYTES, timeout_s: float = TIMEOUT_S, deadline_s: float = DEADLINE_S):
        self.transport, self.resolver, self.max_bytes = transport, resolver, max_bytes
        self.timeout_s, self.deadline_s = timeout_s, deadline_s

    async def get(self, url: str, *, params: Optional[dict] = None, data: Optional[dict] = None,
                  headers: Optional[dict] = None) -> Page:
        try:
            return await asyncio.wait_for(self._get(url, params, data, headers), self.deadline_s)
        except asyncio.TimeoutError as exc:
            raise FetchFailed("too slow") from exc

    async def _get(self, url: str, params: Optional[dict], data: Optional[dict], headers: Optional[dict]) -> Page:
        method = "POST" if data is not None else "GET"
        async with httpx.AsyncClient(transport=self.transport, timeout=self.timeout_s, follow_redirects=False,
                                     trust_env=False,
                                     headers={"User-Agent": USER_AGENT, "Accept-Language": "en;q=0.9, *;q=0.5",
                                              **(headers or {})}) as client:
            for _ in range(MAX_REDIRECTS + 1):
                addresses = await check_url(url, self.resolver)
                logical = httpx.URL(url, params=params) if params else httpx.URL(url)
                target, host_header, server_name = pinned(str(logical), addresses[0])
                extensions = {"sni_hostname": server_name} if logical.scheme == "https" else {}
                request = client.build_request(method, target, data=data, headers={"Host": host_header},
                                               extensions=extensions)
                try:
                    response = await client.send(request, stream=True)
                except httpx.HTTPError as exc:
                    raise FetchFailed("network") from exc
                try:
                    if response.status_code in (301, 302, 303, 307, 308) and response.headers.get("location"):
                        url = urljoin(str(logical), response.headers["location"])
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
                    return Page(str(logical), response.status_code, kind, text, cut)
                finally:
                    await response.aclose()
        raise FetchFailed("too many redirects")
