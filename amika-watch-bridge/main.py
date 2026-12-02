"""Amika Watch Bridge entry point.

    uvicorn main:app --host 0.0.0.0 --port 8000 --no-access-log   (spec 6.2; uvicorn's own access log would print
                                                                  request paths, e.g. art file names)
    python main.py                                  (same, plus a clear message when the port is taken, spec 17.3)
    python main.py --pair                           (also prints the pairing QR code in this terminal)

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


LOOPBACK_SERVING_HOSTS = {"", "0.0.0.0", "::", "127.0.0.1", "::1", "localhost"}


def pair_in_terminal(argv: list[str], running: bool, fetch=None, out=sys.stdout, host: str | None = None) -> bool:
    """`--pair`: print the pairing QR code. If this process will serve, its own pairing service makes the code;
    if the Bridge is already running on the port, ask it (over loopback) for one. Returns False if it could not."""
    if "--pair" not in argv:
        return True
    if not running:
        from bridge.pairing import terminal_block

        print(terminal_block(app.state.ctx.state["pairing"]), file=out)
        return True
    host = settings.host if host is None else host
    if host not in LOOPBACK_SERVING_HOSTS:
        # /pair answers only over loopback, and a Bridge bound to one LAN address does not listen on 127.0.0.1.
        print(f"BRIDGE_HOST is {host}, so the pairing code (served only to this Mac, on 127.0.0.1) cannot be reached. "
              "Set BRIDGE_HOST=0.0.0.0, restart the Bridge and run --pair again.", file=sys.stderr)
        return False
    if fetch is None:
        import httpx

        def fetch(url: str) -> str:
            response = httpx.get(url, timeout=5, trust_env=False)
            response.raise_for_status()
            return response.text
    try:
        print(fetch(f"http://127.0.0.1:{settings.port}/pair.txt"), file=out)
        return True
    except Exception:
        print(f"Port {settings.port} is in use but no Bridge answered there; stop the other program first.", file=sys.stderr)
        return False


if __name__ == "__main__":
    busy = not port_free(settings.host, settings.port)
    if "--pair" in sys.argv:
        ok = pair_in_terminal(sys.argv, running=busy)
        if busy:
            raise SystemExit(0 if ok else 2)
    if busy:
        print(f"Port {settings.port} is already in use. Stop the other program, or set BRIDGE_PORT in .env "
              f"(and the same port in the iPhone app's Settings).", file=sys.stderr)
        raise SystemExit(2)
    import uvicorn

    uvicorn.run(app, host=settings.host, port=settings.port, log_level="warning")
