"""Amika Watch Bridge entry point.

    uvicorn main:app --host 0.0.0.0 --port 8000     (spec 6.2)
    python main.py                                  (same, plus a clear message when the port is taken, spec 17.3)

Routes live in bridge/app.py (docs/DECISIONS.md D-10).
"""
from __future__ import annotations

import socket
import sys

from bridge.app import create_app
from bridge.config import ConfigError, load_settings


def port_free(host: str, port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
        try:
            probe.bind((host, port))
        except OSError:
            return False
    return True


def _build():
    try:
        return load_settings()
    except ConfigError as error:
        print(error, file=sys.stderr)
        raise SystemExit(2) from None


settings = _build()
app = create_app(settings)

if __name__ == "__main__":
    if not port_free(settings.host, settings.port):
        print(f"Port {settings.port} is already in use. Stop the other program, or set BRIDGE_PORT in .env "
              f"(and the same port in the iPhone app's Settings).", file=sys.stderr)
        raise SystemExit(2)
    import uvicorn

    uvicorn.run(app, host=settings.host, port=settings.port, log_level="warning")
