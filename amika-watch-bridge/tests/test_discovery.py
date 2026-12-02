"""Bonjour _amika._tcp (spec 17.5). No socket is opened: Zeroconf is faked; ServiceInfo is the real library object."""
import asyncio
import dataclasses
import socket

import pytest

from bridge import __version__
from bridge.discovery import (SERVICE_TYPE, BonjourAdvertiser, advertised_addresses, primary_ipv4, server_name,
                              service_info)
from conftest import read_log


class FakeZeroconf:
    def __init__(self, fail_with=None):
        self.registered, self.unregistered, self.closed, self.fail_with = [], [], False, fail_with

    async def async_register_service(self, info, allow_name_change=False):
        if self.fail_with:
            raise self.fail_with
        self.registered.append((info, allow_name_change))

    async def async_unregister_service(self, info):
        self.unregistered.append(info)

    async def async_close(self):
        self.closed = True


@pytest.fixture
def bonjour_ctx(make_client, settings):
    client = make_client(settings=dataclasses.replace(settings, bonjour=True, port=8123))
    return client, client.app.state.ctx


def test_service_record_has_the_type_port_address_and_no_secret():
    info = service_info(8123, ["192.168.1.20"], hostname="Rodnys-Gaming-PC")
    assert info.type == SERVICE_TYPE == "_amika._tcp.local."
    assert info.name == "Amika Bridge._amika._tcp.local." and info.port == 8123
    assert info.parsed_addresses() == ["192.168.1.20"]
    assert info.properties == {b"version": __version__.encode(), b"api": b"1", b"u": b"http://192.168.1.20:8123"}
    assert "rodny" not in info.server.lower() and info.server.endswith(".local.")
    assert server_name("pc-a") != server_name("pc-b") and server_name("pc-a") == server_name("pc-a")


@pytest.mark.parametrize("host, primary, expected", [
    ("0.0.0.0", "192.168.1.20", ["192.168.1.20"]),
    ("0.0.0.0", None, []),
    ("192.168.1.30", "192.168.1.20", ["192.168.1.30"]),
    ("127.0.0.1", "192.168.1.20", []),
    ("::1", "192.168.1.20", []),
    ("my-pc.local", "192.168.1.20", []),
])
def test_advertised_addresses(host, primary, expected):
    assert advertised_addresses(host, lambda: primary) == expected


def test_primary_address_never_is_loopback():
    address = primary_ipv4()  # no packet: a UDP connect only picks the route
    assert address is None or not address.startswith("127.")
    socket.inet_aton(address or "0.0.0.0")


def test_no_socket_at_all_means_no_address(monkeypatch):
    def no_sockets(*args, **kwargs):
        raise OSError("socket limit reached")

    monkeypatch.setattr(socket, "socket", no_sockets)
    assert primary_ipv4() is None


def test_an_address_lookup_that_raises_is_a_logged_failure_not_a_dead_task(bonjour_ctx, log_dir):
    client, ctx = bonjour_ctx
    made = []

    def broken():
        raise OSError("no route")

    asyncio.run(BonjourAdvertiser(ctx, factory=lambda: made.append(1), primary=broken).start())
    assert made == [] and ctx.state["bonjour"] == "failed"  # not stuck on "starting" in /debug
    assert '"status": "failed"' in read_log(log_dir) and '"error_kind": "OSError"' in read_log(log_dir)


def test_advertises_on_start_and_withdraws_on_stop(bonjour_ctx, log_dir):
    client, ctx = bonjour_ctx
    fake = FakeZeroconf()
    advertiser = BonjourAdvertiser(ctx, factory=lambda: fake, primary=lambda: "192.168.1.20")
    asyncio.run(advertiser.start())
    (info, rename), = fake.registered
    assert rename is True and info.port == 8123 and info.parsed_addresses() == ["192.168.1.20"]
    assert ctx.state["bonjour"] == "advertising"
    asyncio.run(advertiser.stop())
    assert fake.unregistered == [info] and fake.closed
    assert '"event": "bonjour", "status": "advertising", "port": 8123' in read_log(log_dir)


def test_off_and_loopback_advertise_nothing(make_client, settings):
    for changed, status in (({"bonjour": False}, "off"), ({"bonjour": True, "host": "127.0.0.1"}, "local_only")):
        client = make_client(settings=dataclasses.replace(settings, **changed))
        ctx = client.app.state.ctx
        made = []
        asyncio.run(BonjourAdvertiser(ctx, factory=lambda: made.append(1), primary=lambda: "192.168.1.20").start())
        assert made == [] and ctx.state["bonjour"] == status


def test_a_failure_is_logged_and_the_bridge_keeps_running(bonjour_ctx, auth, log_dir):
    client, ctx = bonjour_ctx
    fake = FakeZeroconf(fail_with=OSError("multicast not allowed"))
    asyncio.run(BonjourAdvertiser(ctx, factory=lambda: fake, primary=lambda: "192.168.1.20").start())
    assert ctx.state["bonjour"] == "failed" and fake.closed and fake.unregistered == []
    assert '"error_kind": "OSError"' in read_log(log_dir)
    assert client.get("/debug", headers=auth).json()["bonjour"] == "failed"


def test_lifespan_starts_and_stops_bonjour(bonjour_ctx, auth):
    client, ctx = bonjour_ctx
    fake = FakeZeroconf()
    ctx.state["bonjour_options"] = {"factory": lambda: fake, "primary": lambda: "10.0.0.7"}
    with client:
        for _ in range(100):  # it starts in the background, so startup is not held up
            if fake.registered:
                break
            client.get("/health")
        assert fake.registered and client.get("/debug", headers=auth).json()["bonjour"] == "advertising"
    assert fake.unregistered and fake.closed and ctx.state["bonjour"] == "stopped"


def test_default_settings_turn_bonjour_on():
    from bridge.config import load_settings

    assert load_settings({"BRIDGE_API_KEY": "k" * 40}).bonjour is True


def test_contract_fixture_for_the_iphone():
    """Pairing: AmikaCore's BonjourBridge decodes this TXT record (UPDATE_FIXTURES=1 to regenerate)."""
    from test_contract import check

    info = service_info(8000, ["192.168.1.20"], hostname="pc")
    txt = {k.decode(): v.decode() for k, v in info.properties.items()}
    check("bonjour_txt.json", {"service_name": "Amika Bridge", "txt": {**txt, "version": "1.0.0"}, "urls": ["http://192.168.1.20:8000"]})
