"""Bonjour with the real python-zeroconf, not the fake (review B1 of claude/v15-pairing at a8c3032).

The sync zeroconf API called from a handler on the app's event loop deadlocks there (register_service waits on its
own loop), times out after about 10 s and aborts startup. The fake in test_discovery.py cannot show that, so this
test starts the app with the real library: startup must finish quickly and /health must answer, whatever the
network allows. Multicast may be refused on a build machine; then the advertiser says "failed" and the Bridge still
runs, which is the other half of the contract.
"""
from __future__ import annotations

import time

import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import load_settings
from bridge.logging_setup import setup_logging
from bridge.storage import Storage
from conftest import API_KEY

pytest.importorskip("zeroconf")


def test_real_zeroconf_does_not_block_startup(log_dir, tmp_path):
    settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "BONJOUR": "on",
                              "BRIDGE_HOST": "0.0.0.0", "BRIDGE_PORT": "18767", "BACKUP_DIR": str(tmp_path / "b")})
    app = create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), storage=Storage(None))
    started = time.monotonic()
    with TestClient(app) as client:
        assert time.monotonic() - started < 5, "startup blocked by Bonjour"
        assert client.get("/health").status_code == 200
        ctx = app.state.ctx
        deadline = time.monotonic() + 8
        while ctx.state.get("bonjour") == "starting" and time.monotonic() < deadline:
            time.sleep(0.05)
        assert ctx.state.get("bonjour") in {"advertising", "failed", "local_only"}
    assert time.monotonic() - started < 15, "shutdown blocked by Bonjour"
