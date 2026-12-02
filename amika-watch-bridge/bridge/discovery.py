"""Bonjour / mDNS advertising of the Bridge as `_amika._tcp` (spec 17.5: Bonjour first, QR second, manual third).

The TXT record says what the iPhone needs to find the Bridge, and nothing secret:
    v=1, n=<bridge name>, u=<url1>,<url2> (the same URL list, encoded the same way, as the pairing QR)
The API key still comes from the QR (`/pair/verify`) or manual entry. Turn it off with BONJOUR=off.
"""
from __future__ import annotations

import logging
import socket
from typing import Any, Callable
from urllib.parse import quote

from fastapi import FastAPI

from .features import AppContext
from .logging_setup import log_event

SERVICE_TYPE = "_amika._tcp.local."
TXT_VERSION = "1"
MAX_TXT_VALUE = 200  # a TXT entry is at most 255 bytes including the key


def txt_record(name: str, urls: list[str]) -> dict[str, str]:
    """The TXT properties. URLs that would overflow one TXT entry are left out (the QR still has them all)."""
    kept: list[str] = []
    for url in urls:
        candidate = ",".join(kept + [quote(url, safe=":/[]")])
        if len(candidate) > MAX_TXT_VALUE:
            break
        kept.append(quote(url, safe=":/[]"))
    return {"v": TXT_VERSION, "n": name[:63], "u": ",".join(kept)}


def instance_name(name: str) -> str:
    """A DNS-SD instance label: at most 63 bytes, no dots (they would read as a domain separator)."""
    label = (name or "Amika Bridge").replace(".", " ").strip()[:63]
    return label or "Amika Bridge"


class Advertiser:
    """Registers and unregisters the service. `zeroconf_factory` lets tests run without a network."""

    def __init__(self, name: str, port: int, urls: Callable[[], list[str]], address: Callable[[], str | None],
                 logger: logging.Logger, zeroconf_factory: Callable[[], Any] | None = None):
        self.name, self.port = name, port
        self._urls, self._address, self._logger = urls, address, logger
        self._factory = zeroconf_factory
        self._zc: Any = None
        self._info: Any = None

    def build_info(self) -> Any:
        from zeroconf import ServiceInfo

        address = self._address()
        addresses = [socket.inet_aton(address)] if address else []
        host = socket.gethostname().split(".")[0] or "amika-bridge"
        return ServiceInfo(SERVICE_TYPE, f"{instance_name(self.name)}.{SERVICE_TYPE}", port=self.port,
                           properties=txt_record(self.name, self._urls()), addresses=addresses, server=f"{host}.local.")

    def start(self) -> bool:
        """True if advertised. A failure (no network, port 5353 taken) is logged and the Bridge keeps running."""
        try:
            if self._factory is None:
                from zeroconf import Zeroconf

                self._zc = Zeroconf()
            else:
                self._zc = self._factory()
            self._info = self.build_info()
            self._zc.register_service(self._info, allow_name_change=True)
        except Exception as exc:  # never stop the Bridge over discovery
            log_event(self._logger, "bonjour unavailable", logging.WARNING, event="bonjour", status="failed",
                      error_kind=type(exc).__name__)
            self.stop()
            return False
        log_event(self._logger, "bonjour advertised", event="bonjour", status="advertised")
        return True

    def stop(self) -> None:
        zc, info = self._zc, self._info
        self._zc = self._info = None
        if zc is None:
            return
        try:
            if info is not None:
                zc.unregister_service(info)
        finally:
            zc.close()


def register(app: FastAPI, ctx: AppContext) -> None:
    settings = ctx.settings
    if not getattr(settings, "bonjour", True):
        return
    from .pairing import bridge_urls, lan_ipv4

    pairing = ctx.state.get("pairing")
    name = pairing.name if pairing is not None else (getattr(settings, "bridge_name", "") or socket.gethostname())
    urls = pairing.urls if pairing is not None else (lambda: bridge_urls(settings.port, getattr(settings, "tailscale_url", None)))
    advertiser = Advertiser(name, settings.port, urls, ctx.state.get("bonjour_address") or lan_ipv4, ctx.logger,
                            ctx.state.get("zeroconf_factory"))
    ctx.state["bonjour"] = advertiser
    app.add_event_handler("startup", advertiser.start)
    app.add_event_handler("shutdown", advertiser.stop)
