"""Pair by QR (docs/V15_DESIGN.md section 4, steal list #30).

The PC shows a QR code at `GET /pair` (only to a browser on this PC) and `python main.py --pair` prints it in the
terminal. The QR holds `amika://pair?v=1&n=<bridge name>&u=<url1>,<url2>&t=<token>`: the URLs the iPhone can try, and
a one-time 128-bit token valid for PAIRING_TTL_S (5 minutes). The API key is never in the QR. The iPhone sends the
token to `POST /pair/verify` and gets the key once; then the token is dead. Wrong tokens count toward the same
10-per-minute lockout as wrong API keys (bridge/auth.py).

Threats handled on `/pair` (the page hands out a token that buys the API key):
- another machine on the LAN or tailnet: only loopback clients, and `X-Forwarded-For` / `Forwarded` are never
  trusted; a request that carries them is refused, because a local proxy (e.g. `tailscale serve`) makes a remote
  caller look like 127.0.0.1;
- a web page open in the PC's browser: refused when it sends `Origin` or `Sec-Fetch-Site: cross-site`;
- DNS rebinding (evil.example resolving to 127.0.0.1): refused unless `Host` is localhost / 127.0.0.1 / [::1].
"""
from __future__ import annotations

import hmac
import html
import io
import logging
import secrets
import socket
import subprocess  # nosec B404: one fixed command, below (docs/SECURITY.md)
import sys
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Callable
from urllib.parse import quote

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse, PlainTextResponse
from pydantic import BaseModel, Field

from .auth import AuthFailure
from .features import AppContext
from .logging_setup import hash_ip, log_event

LOOPBACK_HOSTS = frozenset({"127.0.0.1", "::1"})
LOCAL_HOST_NAMES = frozenset({"localhost", "127.0.0.1", "[::1]", "::1"})
FORWARD_HEADERS = ("x-forwarded-for", "forwarded", "x-real-ip", "x-forwarded-host")
TOKEN_BYTES = 16  # 128 bits
PAYLOAD_VERSION = 1
NO_STORE = {"Cache-Control": "no-store", "Pragma": "no-cache", "X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer"}


class PairVerifyRequest(BaseModel):
    token: str = Field(min_length=1, max_length=128)
    device_name: str = Field(default="", max_length=64)


class PairVerifyResponse(BaseModel):
    api_key: str
    bridge_name: str
    urls: list[str]


@dataclass
class _Ticket:
    token: str
    expires_at: datetime


def build_payload(name: str, urls: list[str], token: str) -> str:
    """The QR text. Each part is percent-encoded so a comma or `&` in a name cannot split the fields."""
    joined = ",".join(quote(u, safe=":/[]") for u in urls)
    return f"amika://pair?v={PAYLOAD_VERSION}&n={quote(name, safe='')}&u={joined}&t={token}"


def lan_ipv4() -> str | None:
    """This PC's LAN address: the source address the OS would use to reach a LAN-ish address. No packet is sent
    (a UDP connect only picks a route)."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
            probe.connect(("192.168.0.1", 9))
            address = probe.getsockname()[0]
    except OSError:
        return None
    return None if address.startswith("127.") or address == "0.0.0.0" else address


MAC_LAN_INTERFACES = ("en0", "en1")


def mac_lan_ipv4s(run: Callable[..., subprocess.CompletedProcess] = subprocess.run,
                  platform: str = sys.platform) -> list[str]:
    """On a Mac, the Wi-Fi and Ethernet addresses (en0, en1), read with `/usr/sbin/ipconfig getifaddr`. lan_ipv4's route
    probe follows the default route, which a VPN takes over (a utun address the iPhone cannot reach); these come
    first so the iPhone tries the address it shares a network with. Elsewhere, or on any error: none."""
    if platform != "darwin":
        return []
    found: list[str] = []
    for interface in MAC_LAN_INTERFACES:
        try:
            result = run(["/usr/sbin/ipconfig", "getifaddr", interface],  # nosec B603: fixed arguments, no shell
                         capture_output=True, text=True, timeout=2)
        except (OSError, subprocess.SubprocessError):
            continue
        address = (result.stdout or "").strip()
        if result.returncode == 0 and address and not address.startswith("127.") and address != "0.0.0.0":
            found.append(address)
    return found


def local_name() -> str | None:
    name = socket.gethostname().strip().rstrip(".")
    if not name or name == "localhost":
        return None
    return name if name.endswith(".local") else f"{name.split('.')[0]}.local"


def bridge_urls(port: int, tailscale_url: str | None, lan: Callable[[], str | None] = lan_ipv4,
                mdns: Callable[[], str | None] = local_name,
                interfaces: Callable[[], list[str]] = mac_lan_ipv4s) -> list[str]:
    """In the order the iPhone should try them: the Mac's Wi-Fi/Ethernet addresses, then the routed LAN IP (which
    a VPN can turn into its own address), then the .local name, then Tailscale (design section 4)."""
    urls: list[str] = []
    for address in interfaces():
        urls.append(f"http://{address}:{port}")
    if address := lan():
        urls.append(f"http://{address}:{port}")
    if name := mdns():
        urls.append(f"http://{name}:{port}")
    if tailscale_url:
        urls.append(tailscale_url.rstrip("/"))
    return list(dict.fromkeys(urls))


class PairingService:
    """One live token at a time: showing the page again replaces the previous one."""

    def __init__(self, api_key: str | Callable[[], str], name: str, urls: Callable[[], list[str]], now: Callable[[], datetime], ttl_s: float):
        self._key = api_key
        self.name = name
        self._urls = urls
        self._now = now
        self._ttl = timedelta(seconds=ttl_s)
        self._ticket: _Ticket | None = None

    def issue(self) -> tuple[str, datetime]:
        """A new payload and when it expires."""
        ticket = _Ticket(secrets.token_urlsafe(TOKEN_BYTES), self._now() + self._ttl)
        self._ticket = ticket
        return build_payload(self.name, self.urls(), ticket.token), ticket.expires_at

    def urls(self) -> list[str]:
        return self._urls()

    def redeem(self, token: str) -> bool:
        """True once for the live, unexpired token; the token is dead afterwards whatever the outcome."""
        ticket = self._ticket
        if ticket is None:
            return False
        if self._now() >= ticket.expires_at:
            self._ticket = None
            return False
        if not hmac.compare_digest(token.encode(), ticket.token.encode()):
            return False
        self._ticket = None
        return True

    def verify_response(self) -> PairVerifyResponse:
        key = self._key() if callable(self._key) else self._key
        return PairVerifyResponse(api_key=key, bridge_name=self.name, urls=self.urls())


def local_browser_problem(request: Request) -> str | None:
    """Why `/pair` must not be served to this request, or None. Only the socket peer counts, never a header."""
    peer = request.client.host if request.client else ""
    if peer not in LOOPBACK_HOSTS:
        return "not_loopback"
    if any(request.headers.get(h) for h in FORWARD_HEADERS):
        return "forwarded"
    host = (request.headers.get("host") or "").strip().lower()
    host_name = host.rsplit(":", 1)[0] if not host.endswith("]") else host
    if host_name not in LOCAL_HOST_NAMES:
        return "host"
    if request.headers.get("origin") or request.headers.get("sec-fetch-site", "none") not in ("none", "same-origin"):
        return "cross_site"
    return None


def qr_svg(payload: str) -> str:
    import segno

    return segno.make(payload, error="m").svg_inline(scale=6, border=4, dark="#111", light="#fff", title="Amika pairing code")


def qr_text(payload: str) -> str:
    import segno

    out = io.StringIO()
    segno.make(payload, error="m").terminal(out=out, compact=True, border=2)
    return out.getvalue()


def terminal_block(service: PairingService) -> str:
    """What `python main.py --pair` prints: the QR as text, the URLs, the expiry. Never the token or the key."""
    payload, expires = service.issue()
    urls = "\n".join(f"  {u}" for u in service.urls()) or "  (no LAN address found; use manual entry)"
    return (f"\nScan with iPhone: Amika > Settings > Pair Bridge\n\n{qr_text(payload)}\n"
            f"Bridge: {service.name}\nThe iPhone will try:\n{urls}\n"
            f"Valid until {expires.strftime('%H:%M:%S')} (one use). Run again for a new code.\n")


def _page(service: PairingService, payload: str, expires: datetime, ttl_s: float) -> str:
    urls = "".join(f"<li><code>{html.escape(u)}</code></li>" for u in service.urls()) or "<li>No LAN address found</li>"
    refresh = max(int(ttl_s) - 15, 10)
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="{refresh}"><title>Pair Amika Bridge</title>
<style>body{{font-family:system-ui,sans-serif;max-width:32rem;margin:2rem auto;padding:0 1rem;color:#222}}
h1{{color:#d14d8f}}.qr svg{{width:100%;height:auto;max-width:22rem}}small{{color:#666}}</style></head>
<body><h1>Pair Amika Bridge</h1>
<p>On your iPhone: <b>Amika &gt; Settings &gt; Pair Bridge</b>, then point the camera here.</p>
<div class="qr">{qr_svg(payload)}</div>
<p>Bridge: <b>{html.escape(service.name)}</b></p><p>The iPhone will try, in order:</p><ul>{urls}</ul>
<p><small>One use, valid until {expires.strftime('%H:%M:%S')}. The page makes a new code by itself.
The API key is not in this code; the iPhone gets it once, after scanning.</small></p>
</body></html>"""


def register(app: FastAPI, ctx: AppContext) -> None:
    settings = ctx.settings
    ttl = float(getattr(settings, "pairing_ttl_s", 300))
    name = getattr(settings, "bridge_name", "") or socket.gethostname() or "Amika Bridge"
    urls_fn = ctx.state.get("pairing_urls") or (lambda: bridge_urls(settings.port, getattr(settings, "tailscale_url", None)))
    guard = ctx.state.get("auth_guard")
    key = (lambda: guard.pairing_key) if guard is not None else settings.api_key  # follows key rotation (bridge/keys.py)
    service = PairingService(key, name, urls_fn, ctx.now, ttl)
    ctx.state["pairing"] = service
    logger = ctx.logger

    def refuse(request: Request) -> JSONResponse | None:
        problem = local_browser_problem(request)
        if problem is None:
            return None
        log_event(logger, "pair page refused", logging.WARNING, event="pair_refused", error_kind=problem,
                  ip_hash=hash_ip(request.client.host if request.client else None))
        return JSONResponse({"error": "pair_only_on_this_pc"}, status_code=403, headers=NO_STORE)

    @app.get("/pair", response_class=HTMLResponse, include_in_schema=False)
    async def pair_page(request: Request):
        if (refused := refuse(request)) is not None:
            return refused
        payload, expires = service.issue()
        log_event(logger, "pair code shown", event="pair_issued", source="page")
        return HTMLResponse(_page(service, payload, expires, ttl), headers=NO_STORE)

    @app.get("/pair.txt", response_class=PlainTextResponse, include_in_schema=False)
    async def pair_text(request: Request):
        """For `python main.py --pair` while the Bridge is already running."""
        if (refused := refuse(request)) is not None:
            return refused
        log_event(logger, "pair code shown", event="pair_issued", source="terminal")
        return PlainTextResponse(terminal_block(service), headers=NO_STORE)

    @app.get("/pair/local", include_in_schema=False)
    async def pair_local(request: Request):
        """For an Amika app on this same computer (the Mac app, D-52): the pairing link as JSON, so the app pairs
        without a camera and without the user typing the key. Same one-time token as the QR, same loopback-only
        rule as /pair, and never for a browser: a request with any Sec-Fetch-Site header is refused."""
        if (refused := refuse(request)) is not None:
            return refused
        if request.headers.get("sec-fetch-site") is not None:
            log_event(logger, "pair page refused", logging.WARNING, event="pair_refused", error_kind="browser",
                      ip_hash=hash_ip(request.client.host if request.client else None))
            return JSONResponse({"error": "pair_only_on_this_pc"}, status_code=403, headers=NO_STORE)
        payload, expires = service.issue()
        log_event(logger, "pair code shown", event="pair_issued", source="local_app")
        return JSONResponse({"link": payload, "expires_at": expires.isoformat()}, headers=NO_STORE)

    @app.post("/pair/verify", response_model=PairVerifyResponse)
    async def pair_verify(body: PairVerifyRequest, request: Request):
        ip = request.client.host if request.client else "?"
        guard = ctx.state["auth_guard"]
        if guard.is_blocked(ip):
            raise AuthFailure(429, "too_many_attempts")
        if not service.redeem(body.token):
            try:
                guard.record_failure(ip, request.url.path)
            except AuthFailure as failure:
                if failure.status == 429:
                    raise
            return JSONResponse({"error": "invalid_token"}, status_code=401, headers=NO_STORE)
        # device_name is the user's own label for the phone; it is neither stored nor logged.
        log_event(logger, "paired", event="paired", source="qr")
        return JSONResponse(service.verify_response().model_dump(), headers=NO_STORE)
