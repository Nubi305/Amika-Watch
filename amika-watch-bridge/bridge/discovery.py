"""Bonjour / mDNS (spec 17.5): the Bridge advertises `_amika._tcp` on BRIDGE_PORT so the iPhone finds it without an
IP address typed in (AmikaPhone/Info.plist lists the same service type in NSBonjourServices).

On by default; BONJOUR=off turns it off. Nothing is advertised when the Bridge listens on loopback only, or when the
PC has no LAN address. The record carries no secret: the instance name "Amika Bridge", the port, the PC's LAN IPv4
address and TXT {version, api}. The API key is still needed for everything but /health.

python-zeroconf (pinned in requirements.txt) does the multicast. It starts in the app's lifespan, in the background
so a slow network does not hold up startup, and is withdrawn on shutdown. A failure is logged and the Bridge keeps
running: the iPhone can still be given the address by hand. Tests use a fake Zeroconf; on a real LAN this is
**not measured** (no LAN in the build container).
"""
from __future__ import annotations

import asyncio
import hashlib
import ipaddress
import logging
import socket
from contextlib import asynccontextmanager, suppress
from typing import Any, Callable

from fastapi import FastAPI

from . import __version__
from .features import AppContext, add_lifespan
from .logging_setup import log_event

SERVICE_TYPE = "_amika._tcp.local."
INSTANCE = "Amika Bridge"  # no host or user name: the record is visible to everyone on the network
WILDCARD_HOSTS = {"", "0.0.0.0", "::"}


def primary_ipv4() -> str | None:
    """The address of the interface that holds the default route. A UDP connect sends no packet."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
            probe.connect(("10.254.254.254", 1))
            address = probe.getsockname()[0]
    except OSError:  # no route, or no socket at all (e.g. the process is out of file handles)
        return None
    return None if address.startswith("127.") or address == "0.0.0.0" else address


def advertised_addresses(host: str, primary: Callable[[], str | None] = primary_ipv4) -> list[str]:
    """[] when the Bridge cannot be reached from the LAN (loopback only, or no LAN address)."""
    if host.strip() in WILDCARD_HOSTS:
        address = primary()
        return [address] if address else []
    try:
        ip = ipaddress.ip_address(host.strip())
    except ValueError:
        return []  # a host name: let the user type it in
    return [] if ip.is_loopback or ip.version != 4 else [str(ip)]


def server_name(hostname: str) -> str:
    """A host name for the SRV record that does not collide with the PC's own `<name>.local`, nor show it."""
    return f"amika-bridge-{hashlib.sha256(hostname.encode()).hexdigest()[:6]}.local."


def service_info(port: int, addresses: list[str], hostname: str | None = None) -> Any:
    from zeroconf import ServiceInfo

    properties = {"version": __version__, "api": "1"}
    if addresses:
        # Pairing (iPhone "On this Wi-Fi", AmikaCore BonjourBridge): the URL to use, built only from the address and
        # port this record already advertises, so it reveals nothing new.
        properties["u"] = f"http://{addresses[0]}:{port}"
    return ServiceInfo(SERVICE_TYPE, f"{INSTANCE}.{SERVICE_TYPE}", port=port, properties=properties,
                       server=server_name(hostname or socket.gethostname()), parsed_addresses=addresses)


def default_zeroconf() -> Any:  # pragma: no cover - opens real multicast sockets; the tests use a fake
    from zeroconf import IPVersion
    from zeroconf.asyncio import AsyncZeroconf

    return AsyncZeroconf(ip_version=IPVersion.V4Only)


class BonjourAdvertiser:
    def __init__(self, ctx: AppContext, factory: Callable[[], Any] = default_zeroconf,
                 primary: Callable[[], str | None] = primary_ipv4):
        self.ctx = ctx
        self.factory = factory
        self.primary = primary
        self.zeroconf: Any = None
        self.info: Any = None

    def _status(self, status: str, level: int = logging.INFO, **fields: object) -> None:
        self.ctx.state["bonjour"] = status
        log_event(self.ctx.logger, f"bonjour {status}", level, event="bonjour", status=status, port=self.ctx.settings.port,
                  **fields)

    async def start(self) -> None:
        settings = self.ctx.settings
        if not settings.bonjour:
            self.ctx.state["bonjour"] = "off"
            return
        try:
            addresses = advertised_addresses(settings.host, self.primary)
        except Exception as exc:  # a raising lookup must not end the task silently and leave /debug on "starting"
            self._status("failed", logging.WARNING, error_kind=type(exc).__name__)
            return
        if not addresses:
            self._status("local_only")  # loopback-only Bridge, or no LAN: nothing the iPhone could reach
            return
        try:
            self.zeroconf = self.factory()
            self.info = service_info(settings.port, addresses)
            await self.zeroconf.async_register_service(self.info, allow_name_change=True)
        except Exception as exc:
            self._status("failed", logging.WARNING, error_kind=type(exc).__name__)
            await self.stop()
            return
        self._status("advertising")

    async def stop(self) -> None:
        zeroconf, info, self.zeroconf, self.info = self.zeroconf, self.info, None, None
        if zeroconf is None:
            return
        with suppress(Exception):
            if info is not None and self.ctx.state.get("bonjour") == "advertising":
                await zeroconf.async_unregister_service(info)
        with suppress(Exception):
            await zeroconf.async_close()


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.state["bonjour"] = "starting" if ctx.settings.bonjour else "off"

    @asynccontextmanager
    async def advertise(_app: FastAPI):
        advertiser = BonjourAdvertiser(ctx, **ctx.state.get("bonjour_options", {}))
        ctx.state["bonjour_advertiser"] = advertiser
        task = asyncio.create_task(advertiser.start())
        try:
            yield
        finally:
            if not task.done():
                task.cancel()
                with suppress(asyncio.CancelledError):
                    await task
            await advertiser.stop()
            if ctx.settings.bonjour:
                ctx.state["bonjour"] = "stopped"

    add_lifespan(app, advertise)
