"""The companion app (D-50, D-51, docs/COMPANION_APP.md): Amika on the PC and in the iPhone's browser.

    GET  /app/                 the page (amika-watch-bridge/web/dist/index.html); /app redirects here
    GET  /app/{file}           its bundled files: script, styles, icons, manifest, service worker. No key needed:
                               nothing in them is private, and no private art is ever among them (D-009)
    POST /app/local-key        on this PC only: hands the page the API key (the desktop shell uses it too)
    POST /app/pair-code        on this PC only: a one-time link (and QR) that opens the app on the iPhone
    GET  /app/session          (key) the Bridge's name, which optional routes exist, and the wipe epoch

Security (D-51):
- Same origin only. bridge/hardening.py still refuses every request from a web page, except one this module vouches
  for (`same_origin_problem` is None): `Sec-Fetch-Site: same-origin` (or `none`, a typed URL), an `Origin` that is the
  Bridge's own, and a `Host` that is one of the Bridge's own names. The Host rule is what stops DNS rebinding
  (evil.example resolving to this PC looks same-origin to the browser): an IP address cannot be rebound, and any other
  name must be localhost, this PC's .local name, TAILSCALE_URL's host or listed in APP_ALLOWED_HOSTS.
- The key travels in the X-API-Key header, from the page's storage. Never a cookie: another site has nothing to ride on.
- A strict Content-Security-Policy on every /app response: no inline script or style, nothing from another origin,
  Trusted Types required (so an `innerHTML = string` throws in Chromium); the page renders mail, vision and journal
  text with textContent only.
- /app/local-key and /app/pair-code hand out the key or a token that buys it: loopback socket peers only, no
  forwarding headers (a local proxy such as `tailscale serve` makes a remote caller look local), a local Host name,
  and the page's own same-origin fetch (bridge/pairing.py's rules for /pair, with the page's Origin required).
- Delete All (DELETE /data) changes the wipe epoch, so every browser that held a key notices at its next
  /app/session, forgets the key and its caches, and has to pair again.

Logs: counts and kinds only. A static file's path is logged by the request log like any other path; file names are
fixed by the build, never user content.
"""
from __future__ import annotations

import hashlib
import ipaddress
import logging
import mimetypes
import secrets
import socket
from pathlib import Path
from typing import get_args
from urllib.parse import urlsplit

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, RedirectResponse, Response
from pydantic import BaseModel
from starlette.types import Scope

from . import __version__
from .features import AppContext
from .logging_setup import hash_ip, log_event
from .pairing import FORWARD_HEADERS, LOCAL_HOST_NAMES, LOOPBACK_HOSTS, NO_STORE, local_name
from .storage import StoreSpec

WEB_DIST = Path(__file__).resolve().parent.parent / "web" / "dist"
PREFIX = "/app"
MAX_FILES = 64  # the build makes about fifteen; more means the folder is not ours

CONTENT_SECURITY_POLICY = "; ".join([
    "default-src 'none'",
    "script-src 'self'",
    "style-src 'self'",
    "img-src 'self' blob:",  # blob: the art pack's images, fetched with the key and kept in memory only
    "media-src 'self' blob:",
    "font-src 'self'",
    "connect-src 'self'",
    "worker-src 'self'",
    "manifest-src 'self'",
    "base-uri 'none'",
    "form-action 'none'",
    "frame-ancestors 'none'",
    "require-trusted-types-for 'script'",
    "trusted-types 'none'",
])
SECURITY_HEADERS = {
    "Content-Security-Policy": CONTENT_SECURITY_POLICY,
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Cross-Origin-Opener-Policy": "same-origin",
    "Cross-Origin-Resource-Policy": "same-origin",
    "Permissions-Policy": "microphone=(self), camera=(), geolocation=(), payment=(), usb=()",
}
CONTENT_TYPES = {
    ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8",
    ".json": "application/json", ".webmanifest": "application/manifest+json", ".svg": "image/svg+xml", ".png": "image/png",
    ".ico": "image/x-icon", ".woff2": "font/woff2", ".txt": "text/plain; charset=utf-8",
}

SCHEMA = "CREATE TABLE IF NOT EXISTS companion_app (key TEXT PRIMARY KEY, value TEXT NOT NULL);"


class LocalKeyResponse(BaseModel):
    api_key: str
    bridge_name: str


class PairLink(BaseModel):
    kind: str  # lan | name | tailscale
    url: str  # .../app/#pair=<token>: the token is in the fragment, which browsers never send to a server
    secure: bool  # https: the microphone works there
    qr: list[str]  # rows of "0"/"1" modules, quiet zone included; the page draws them


class PairCodeResponse(BaseModel):
    expires_at: str
    links: list[PairLink]


class SessionResponse(BaseModel):
    bridge_name: str
    version: str
    epoch: str  # changes at every Delete All: a page holding an older one forgets its key
    features: dict[str, bool]


# ---- which hosts are ours (the DNS-rebinding rule) ----

def _header(scope: Scope, name: bytes) -> str | None:
    for key, value in scope.get("headers") or ():
        if key.lower() == name:
            return value.decode("latin-1")
    return None


def host_name(netloc: str) -> str:
    """The host part of a Host header or URL netloc, lower case, without port; an IPv6 literal without brackets."""
    netloc = netloc.strip().lower()
    if netloc.startswith("["):
        return netloc[1:].split("]", 1)[0]
    return netloc.rsplit(":", 1)[0] if ":" in netloc else netloc


def is_ip_literal(name: str) -> bool:
    try:
        ipaddress.ip_address(name)
    except ValueError:
        return False
    return True


class OwnHosts:
    """The names this Bridge answers to in a browser. IP literals always count: DNS rebinding needs a name."""

    def __init__(self, settings, mdns=local_name, hostname=socket.gethostname):
        names = {host_name(n) for n in LOCAL_HOST_NAMES}
        for found in (mdns(), hostname()):
            if found:
                names.add(found.strip().rstrip(".").lower())
        tailscale = getattr(settings, "tailscale_url", None)
        if tailscale:
            names.add(host_name(urlsplit(tailscale).netloc))
        names.update(h for h in getattr(settings, "app_hosts", ()) if h)
        names.discard("")
        self.names = frozenset(names)

    def allows(self, host_header: str | None) -> bool:
        if not host_header:
            return False
        name = host_name(host_header)
        return is_ip_literal(name) or name in self.names


def same_origin_problem(scope: Scope, hosts: OwnHosts) -> str | None:
    """Why this browser request is not the companion page talking to its own Bridge, or None when it is.
    bridge/hardening.py lets a browser request through only when this returns None (D-51)."""
    if scope.get("type") != "http":
        return "not_http"  # no websocket from a page
    host = _header(scope, b"host")
    if not hosts.allows(host):
        return "host"
    site = (_header(scope, b"sec-fetch-site") or "").strip().lower()
    if site not in ("same-origin", "none"):
        return "not_same_origin"  # cross-site, same-site, or a browser too old to say: refused
    origin = _header(scope, b"origin")
    if origin is not None:
        parts = urlsplit(origin.strip())
        # Scheme is not compared: behind `tailscale serve` the browser says https and the Bridge hears http.
        if parts.scheme not in ("http", "https") or parts.netloc.lower() != (host or "").strip().lower():
            return "origin"
    return None


def this_pc_problem(request: Request) -> str | None:
    """Why /app/local-key and /app/pair-code must not answer this request, or None. They hand out the key (or a token
    that buys it), so: the socket peer is this PC (never a header), nothing forwarded it (a local proxy such as
    `tailscale serve` makes a remote caller look like 127.0.0.1), the Host is a local name (DNS rebinding), and the
    caller is the page itself: a same-origin fetch whose Origin is that same local address."""
    peer = request.client.host if request.client else ""
    if peer not in LOOPBACK_HOSTS:
        return "not_loopback"
    if any(request.headers.get(h) for h in FORWARD_HEADERS):
        return "forwarded"
    host = (request.headers.get("host") or "").strip().lower()
    if host_name(host) not in {host_name(n) for n in LOCAL_HOST_NAMES}:
        return "host"
    if request.headers.get("sec-fetch-site", "").strip().lower() != "same-origin":
        return "not_same_origin"
    if request.headers.get("origin", "").strip().lower() != f"http://{host}":
        return "origin"
    return None


# ---- static files ----

class StaticFiles:
    """The built page, read once at startup: a fixed set of files, so a request can never name a path."""

    def __init__(self, root: Path):
        self.files: dict[str, tuple[bytes, str, str]] = {}
        if not root.is_dir():
            return
        base = root.resolve()
        for path in sorted(base.rglob("*")):
            if len(self.files) >= MAX_FILES:
                break
            if not path.is_file() or path.is_symlink() or any(part.startswith(".") for part in path.relative_to(base).parts):
                continue
            if base not in path.resolve().parents:
                continue
            kind = CONTENT_TYPES.get(path.suffix.lower()) or mimetypes.guess_type(path.name)[0]
            if kind is None:
                continue
            data = path.read_bytes()
            self.files[path.relative_to(base).as_posix()] = (data, kind, '"' + hashlib.sha256(data).hexdigest()[:32] + '"')

    def __bool__(self) -> bool:
        return "index.html" in self.files

    def response(self, name: str, request: Request) -> Response:
        found = self.files.get(name)
        if found is None:
            return JSONResponse({"error": "not_found"}, status_code=404, headers=SECURITY_HEADERS)
        data, kind, etag = found
        # Always revalidated: an updated Bridge must never run yesterday's page against today's routes.
        headers = {**SECURITY_HEADERS, "ETag": etag, "Cache-Control": "no-cache"}
        if name == "sw.js":
            headers["Service-Worker-Allowed"] = PREFIX + "/"
        if request.headers.get("if-none-match") == etag:
            return Response(status_code=304, headers=headers)
        return Response(content=data, media_type=kind, headers=headers)


# ---- the wipe epoch ----

def _new_epoch(conn) -> str:
    epoch = secrets.token_urlsafe(12)
    conn.execute("INSERT OR REPLACE INTO companion_app (key, value) VALUES ('epoch', ?)", (epoch,))
    return epoch


def _wipe(conn) -> int:
    """Delete All: nothing of the user's is kept here; the epoch is replaced so every browser signs itself out."""
    _new_epoch(conn)
    return 0


STORE = StoreSpec(name="companion_app", schema=SCHEMA, purge=lambda conn, now: 0, wipe=_wipe, count=lambda conn: 0)


def current_epoch(storage) -> str:
    rows = storage.query("SELECT value FROM companion_app WHERE key = 'epoch'")
    if rows:
        return rows[0][0]
    with storage._lock:  # noqa: SLF001 - one statement under the store's own lock
        return _new_epoch(storage._conn)  # noqa: SLF001


def qr_rows(text: str) -> list[str]:
    import segno

    return ["".join("1" if cell else "0" for cell in row) for row in segno.make(text, error="m").matrix_iter(scale=1, border=4)]


def features_of(app: FastAPI) -> dict[str, bool]:
    """Which optional routes this Bridge has, so the page shows only what exists and never probes for a 404."""
    paths = {getattr(route, "path", "") for route in app.routes}
    from .schemas import AudioRequest

    formats = get_args(AudioRequest.model_fields["audio_format"].annotation)
    return {
        "journal": "/journal" in paths,
        "weather": "/weather" in paths,
        "art": "/art/manifest" in paths,
        "approvals": "/approvals" in paths,
        "jobs": "/jobs" in paths,
        "hourly_clip": "/hourly/clip" in paths,
        "audio_16k": "pcm16_16k_mono" in formats,  # D-47; an older Bridge takes 24 kHz only
    }


def register(app: FastAPI, ctx: AppContext) -> None:
    logger = ctx.logger
    ctx.storage.register(STORE)
    hosts = ctx.state.get("app_own_hosts") or OwnHosts(ctx.settings)
    static = StaticFiles(ctx.state.get("app_dist") or WEB_DIST)
    # bridge/hardening.py (registered after every feature) asks this before refusing a browser request.
    ctx.state["app_same_origin_problem"] = lambda scope: same_origin_problem(scope, hosts)
    if not static:
        # Not an error of the running Bridge (it is not counted on /debug): the folder web/dist is missing.
        log_event(logger, "companion app not built: /app answers 503 (run `npm run build` in amika-watch-bridge/web)",
                  event="companion_app", mode="not_built")

    def refuse_remote(request: Request) -> JSONResponse | None:
        problem = this_pc_problem(request)
        if problem is None:
            return None
        log_event(logger, "companion app: this PC only", logging.WARNING, event="companion_app", error_kind=problem,
                  path=request.url.path, ip_hash=hash_ip(request.client.host if request.client else None))
        return JSONResponse({"error": "only_on_this_pc"}, status_code=403, headers={**NO_STORE, **SECURITY_HEADERS})

    @app.get(PREFIX, include_in_schema=False)
    async def app_root():
        return RedirectResponse(PREFIX + "/", status_code=307, headers=SECURITY_HEADERS)

    @app.post(PREFIX + "/local-key", response_model=LocalKeyResponse, include_in_schema=False)
    async def local_key(request: Request):
        if (refused := refuse_remote(request)) is not None:
            return refused
        guard = ctx.state.get("auth_guard")
        key = guard.pairing_key if guard is not None else ctx.settings.api_key
        log_event(logger, "companion app paired on this PC", event="paired", source="local_page")
        return JSONResponse(LocalKeyResponse(api_key=key, bridge_name=_name(ctx)).model_dump(), headers=NO_STORE)

    @app.post(PREFIX + "/pair-code", response_model=PairCodeResponse, include_in_schema=False)
    async def pair_code(request: Request):
        if (refused := refuse_remote(request)) is not None:
            return refused
        pairing = ctx.state.get("pairing")
        if pairing is None:
            return JSONResponse({"error": "pairing_unavailable"}, status_code=503, headers=NO_STORE)
        payload, expires = pairing.issue()  # one live token: the QR for the iPhone app at /pair is replaced by this one
        token = payload.rsplit("&t=", 1)[-1]
        tailscale = (getattr(ctx.settings, "tailscale_url", None) or "").rstrip("/")
        links = []
        for url in pairing.urls():
            name = host_name(urlsplit(url).netloc)
            kind = "tailscale" if tailscale and url.rstrip("/") == tailscale else "lan" if is_ip_literal(name) else "name"
            link = f"{url.rstrip('/')}{PREFIX}/#pair={token}"
            links.append(PairLink(kind=kind, url=link, secure=url.startswith("https://"), qr=qr_rows(link)))
        log_event(logger, "pair code shown", event="pair_issued", source="companion_app", count=len(links))
        return JSONResponse(PairCodeResponse(expires_at=expires.isoformat(timespec="seconds"), links=links).model_dump(),
                            headers=NO_STORE)

    @app.get(PREFIX + "/session", response_model=SessionResponse, dependencies=ctx.authed, include_in_schema=False)
    async def session():
        return JSONResponse(SessionResponse(bridge_name=_name(ctx), version=__version__, epoch=current_epoch(ctx.storage),
                                            features=features_of(app)).model_dump(), headers=NO_STORE)

    @app.get(PREFIX + "/", include_in_schema=False)
    async def app_page(request: Request):
        if not static:
            return JSONResponse({"error": "app_not_built"}, status_code=503, headers=SECURITY_HEADERS)
        return static.response("index.html", request)

    @app.get(PREFIX + "/{name:path}", include_in_schema=False)
    async def app_file(name: str, request: Request):
        return static.response(name, request)


def _name(ctx: AppContext) -> str:
    pairing = ctx.state.get("pairing")
    return (pairing.name if pairing is not None else "") or getattr(ctx.settings, "bridge_name", "") or "Amika Bridge"
