"""Bonjour advertising (spec 17.5). A fake Zeroconf: nothing goes on the network."""
from __future__ import annotations

from urllib.parse import unquote

import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import ConfigError, load_settings
from bridge.discovery import SERVICE_TYPE, Advertiser, instance_name, txt_record
from bridge.logging_setup import setup_logging
from bridge.storage import Storage
from conftest import API_KEY, NOW, read_log

URLS = ["http://192.168.1.20:8000", "http://amika-pc.local:8000", "https://amika-pc.tail1.ts.net"]


class FakeZeroconf:
    def __init__(self, fail: bool = False):
        self.fail, self.registered, self.unregistered, self.closed = fail, [], [], False

    def register_service(self, info, allow_name_change=False):
        if self.fail:
            raise OSError("no multicast")
        self.registered.append((info, allow_name_change))

    def unregister_service(self, info):
        self.unregistered.append(info)

    def close(self):
        self.closed = True


def make_app(settings, log_dir, zc):
    logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
    app = create_app(settings, logger=logger, now=lambda: NOW, storage=Storage(None), features=[])
    ctx = app.state.ctx
    ctx.state.update({"pairing_urls": lambda: list(URLS), "zeroconf_factory": lambda: zc, "bonjour_address": lambda: "192.168.1.20"})
    import bridge.discovery
    import bridge.pairing

    bridge.pairing.register(app, ctx)
    bridge.discovery.register(app, ctx)
    return app


def test_txt_record_has_name_and_urls_and_nothing_secret():
    txt = txt_record("Desk PC", URLS)
    assert txt["v"] == "1" and txt["n"] == "Desk PC"
    assert [unquote(u) for u in txt["u"].split(",")] == URLS
    assert API_KEY not in str(txt) and "t" not in txt


def test_txt_record_stays_within_one_entry():
    many = [f"http://host-{i}-{'x' * 40}.local:8000" for i in range(10)]
    txt = txt_record("PC", many)
    assert len(txt["u"]) <= 200 and txt["u"].split(",")[0] == many[0]


def test_instance_name_is_one_dns_label():
    assert instance_name("my.pc.lan") == "my pc lan"
    assert instance_name("") == "Amika Bridge" and len(instance_name("x" * 100)) == 63


def test_startup_advertises_and_shutdown_withdraws(settings, log_dir):
    zc = FakeZeroconf()
    app = make_app(settings, log_dir, zc)
    with TestClient(app):
        (info, rename), = zc.registered
        assert rename is True
        assert info.type == SERVICE_TYPE and info.port == settings.port
        assert info.parsed_addresses() == ["192.168.1.20"]
        props = {k.decode(): v.decode() for k, v in info.properties.items()}
        assert props["v"] == "1" and [unquote(u) for u in props["u"].split(",")] == URLS
        assert API_KEY.encode() not in b"".join(info.properties.values())
    assert zc.unregistered == [info] and zc.closed
    assert '"status": "advertised"' in read_log(log_dir)


def test_no_network_for_multicast_keeps_the_bridge_running(settings, log_dir):
    zc = FakeZeroconf(fail=True)
    app = make_app(settings, log_dir, zc)
    with TestClient(app) as client:
        assert client.get("/health").status_code == 200
    assert zc.closed and '"status": "failed"' in read_log(log_dir)


def test_bonjour_off_registers_nothing(log_dir):
    settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "BONJOUR": "off"})
    zc = FakeZeroconf()
    with TestClient(make_app(settings, log_dir, zc)):
        pass
    assert zc.registered == [] and "bonjour" not in make_app(settings, log_dir, zc).state.ctx.state


def test_bonjour_setting_is_validated(log_dir):
    base = {"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir)}
    assert load_settings(base).bonjour is True
    with pytest.raises(ConfigError):
        load_settings({**base, "BONJOUR": "maybe"})


def test_advertiser_without_an_address_still_registers(settings, log_dir):
    zc = FakeZeroconf()
    logger = setup_logging(log_dir, [], to_stdout=False)
    advertiser = Advertiser("PC", 8000, lambda: URLS, lambda: None, logger, lambda: zc)
    assert advertiser.start() and zc.registered[0][0].addresses == []
    advertiser.stop()
    advertiser.stop()  # twice is fine
    assert zc.closed


def test_discovery_is_registered_after_pairing():
    from bridge.features import FEATURES

    assert FEATURES.index("bridge.discovery") > FEATURES.index("bridge.pairing")


def test_contract_fixture_for_the_iphone():
    """Decoded by AmikaCore's BonjourBridge tests (UPDATE_FIXTURES=1 to regenerate)."""
    from test_contract import check

    check("bonjour_txt.json", {"service_name": "Desk PC", "txt": txt_record("Desk PC", URLS), "urls": URLS})
