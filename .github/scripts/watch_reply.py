#!/usr/bin/env python3
"""A reply dictated on the Watch, through the real iPhone app to a real Bridge (docs/briefs/watch-reply.md).

`serve` runs the Bridge's own app (bridge.app.create_app, OPENAMIKA_MODE=mock, DIGEST_MODE=live) under uvicorn, with
its mail feed on the hand-written Gmail fake of tests/mail_fakes.py: one made-up thread waits for a reply, and every
send the Bridge makes is recorded. Beside it, an observer on its own port is what the iPhone UI test (and `judge`)
read, and it stands in for the Watch's end of the link: the iPhone app, launched with the DEBUG switch, posts each
`reply_result` it sends the Watch there as well (WatchConnectivity between simulators does not work on the runner,
F-ci-64). Everyone and everything here is made up (D-009); the key is a made-up string, not a secret.

  python3 .github/scripts/watch_reply.py serve [--bridge-port 8765] [--observer-port 8766] [--workdir DIR]
  python3 .github/scripts/watch_reply.py judge [--observer http://127.0.0.1:8766]
  python3 .github/scripts/watch_reply.py outcome <xcodebuild log>     both UI tests ran and passed
  python3 .github/scripts/watch_reply.py must-fail <xcodebuild log>   switch off: both UI tests ran and FAILED

Observer routes: GET /gmail (sends the fake Gmail received), POST /watch and GET /watch (reply_result messages the
app sent the Watch), GET /replies (the Bridge's own "reply" log lines), GET /ready. The same three lists are written
twice a second to STATE_FILE, which the UI test reads (its runner has no plain-HTTP exception; the simulator reads
the Mac's /tmp, as ArtProofCheck does).
"""
from __future__ import annotations

import argparse
import asyncio
import json
import os
import re
import sys
import threading
import urllib.request
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
BRIDGE = ROOT / "amika-watch-bridge"

API_KEY = "watch-reply-made-up-key-0123456789abcdef"  # the UI test's WatchReplyUITests.bridgeKey: not a secret
THREAD = "t-watch-reply-dinner"
SENDER = "Robin Vale <robin@example.com>"
SUBJECT = "Dinner on Friday?"
UNKNOWN_THREAD = "t-watch-reply-gone"
# What the UI test injects (WatchReplyUITests): the "sent" case's text, which `judge` looks for in the fake Gmail.
SENT_TEXT = "Yes, Friday at 7 works. See you there!"
STATE_FILE = Path("/tmp/amika-watch-reply/state.json")  # PhoneWatchReplyUITests.stateFile


def _gmail_sends(google: Any) -> list[dict[str, Any]]:
    out = []
    for sent in list(google.sent):
        message = sent["message"]
        body = message.get_body(preferencelist=("plain",))
        out.append({"thread_id": sent["threadId"], "to": str(message["To"] or ""), "subject": str(message["Subject"] or ""),
                    "in_reply_to": str(message["In-Reply-To"] or ""), "references": str(message["References"] or ""),
                    "text": (body.get_content() if body is not None else "").strip()})
    return out


def _replies(log_dir: Path) -> list[dict[str, Any]]:
    lines = []
    for path in sorted(log_dir.glob("bridge.log*")):
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            if entry.get("event") in ("reply", "reply_retry"):
                lines.append({k: entry.get(k) for k in ("event", "thread_id", "source", "status")})
    return lines


def serve(bridge_port: int, observer_port: int, workdir: Path, state_file: Path = STATE_FILE) -> None:
    sys.path[:0] = [str(BRIDGE), str(BRIDGE / "tests")]
    import uvicorn
    from cryptography.fernet import Fernet
    from mail_fakes import FakeGoogle, FakeOllama, gmsg, gthread, record, router

    from bridge.app import create_app
    from bridge.config import load_settings
    from bridge.logging_setup import setup_logging
    from bridge.messages import build_live_feed

    workdir.mkdir(parents=True, exist_ok=True)
    received = datetime.now(timezone.utc) - timedelta(minutes=40)
    google = FakeGoogle([gthread(THREAD, gmsg("m-dinner-1", SENDER, SUBJECT, "Are we still on for dinner on Friday at 7?",
                                               received, message_id="<m-dinner-1@mail.example.com>"))])
    env = {"BRIDGE_API_KEY": API_KEY, "BRIDGE_HOST": "127.0.0.1", "BRIDGE_PORT": str(bridge_port), "BONJOUR": "off",
           "BRIDGE_LOG_DIR": str(workdir / "logs"), "BRIDGE_DB_PATH": str(workdir / "bridge.db"), "BACKUP_DIR": str(workdir / "backups"),
           "WATCHDOG_STALL_S": "0", "OPENAMIKA_MODE": "mock", "DIGEST_MODE": "live", "BRIDGE_TOKEN_KEY": Fernet.generate_key().decode(),
           "GMAIL_CLIENT_ID": "watch-reply-client", "GMAIL_CLIENT_SECRET": "watch-reply-secret", "OUTLOOK_CLIENT_ID": "watch-reply-outlook"}
    settings = load_settings(env)
    logger = setup_logging(settings.log_dir, [API_KEY, settings.bridge_token_key], to_stdout=True)
    app = create_app(settings, logger=logger)
    ctx = app.state.ctx

    async def no_wait(_seconds: float) -> None:
        return None

    feed = build_live_feed(ctx, http_transport=router(google, None), ollama_transport=FakeOllama().transport(), sleep=no_wait)
    ctx.state["digest_feed"] = feed
    feed.tokens.save("gmail", record(ctx.now(), account="me@example.com", expires_in=7 * 86400))

    watch: list[dict[str, Any]] = []
    lock = threading.Lock()

    class Observer(BaseHTTPRequestHandler):
        def _send(self, status: int, body: Any) -> None:
            data = json.dumps(body, sort_keys=True).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self) -> None:  # noqa: N802 (http.server's name)
            with lock:
                routes = {"/gmail": lambda: _gmail_sends(google), "/watch": lambda: list(watch),
                          "/replies": lambda: _replies(settings.log_dir), "/ready": lambda: {"ok": True}}
                answer = routes.get(self.path.split("?")[0])
                self._send(200, answer()) if answer else self._send(404, {"error": "no such route"})

        def do_POST(self) -> None:  # noqa: N802
            if self.path != "/watch":
                return self._send(404, {"error": "no such route"})
            try:
                body = json.loads(self.rfile.read(int(self.headers.get("Content-Length") or 0)) or b"{}")
            except ValueError:
                return self._send(400, {"error": "not json"})
            with lock:
                watch.append(body)
            print(f"WATCH-REPLY the app told the Watch: {json.dumps(body, sort_keys=True)}", flush=True)
            self._send(200, {"ok": True})

        def log_message(self, *_args: Any) -> None:
            return None

    observer = ThreadingHTTPServer(("127.0.0.1", observer_port), Observer)
    threading.Thread(target=observer.serve_forever, daemon=True, name="observer").start()

    def mirror() -> None:
        state_file.parent.mkdir(parents=True, exist_ok=True)
        while True:
            with lock:
                state = {"gmail": _gmail_sends(google), "watch": list(watch), "replies": _replies(settings.log_dir)}
            part = state_file.with_suffix(".part")
            part.write_text(json.dumps(state, sort_keys=True), encoding="utf-8")
            part.replace(state_file)  # whole or not at all
            threading.Event().wait(0.5)

    threading.Thread(target=mirror, daemon=True, name="mirror").start()
    print(f"WATCH-REPLY Bridge on 127.0.0.1:{bridge_port}, observer on 127.0.0.1:{observer_port}, thread {THREAD}", flush=True)
    uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=bridge_port, log_level="warning", lifespan="on")).run()


def _get(observer: str, path: str) -> Any:
    with urllib.request.urlopen(f"{observer}{path}", timeout=10) as response:  # noqa: S310 (127.0.0.1 only)
        return json.loads(response.read())


def verdict(gmail: list[dict[str, Any]], watch: list[dict[str, Any]], replies: list[dict[str, Any]]) -> list[str]:
    """What is wrong with one run, from what the observer saw (empty: both paths passed)."""
    problems = []
    sends = [s for s in gmail if s["thread_id"] == THREAD and SENT_TEXT in s["text"]]
    if len(sends) != 1:
        problems.append(f"the fake Gmail got {len(sends)} sends of the Watch's reply in {THREAD} (1 expected): {gmail}")
    elif not (sends[0]["in_reply_to"] and sends[0]["subject"].startswith("Re:") and "robin@example.com" in sends[0]["to"]):
        problems.append(f"the send is not a reply in the thread: {sends[0]}")
    if len(gmail) != len(sends):
        problems.append(f"the fake Gmail got something besides the one reply: {gmail}")
    if not any(r["event"] == "reply" and r["thread_id"] == THREAD and r["status"] == "sent" for r in replies):
        problems.append(f"the Bridge did not log the reply as sent: {replies}")
    if not any(r["thread_id"] == UNKNOWN_THREAD and r["status"] == "unknown_thread" for r in replies):
        problems.append(f"the Bridge did not log the refused reply: {replies}")
    by_id: dict[str, list[dict[str, Any]]] = {}
    for message in watch:
        by_id.setdefault(str(message.get("id")), []).append(message)
    expect = {"wr-sent": (True, ""), "wr-unknown": (False, "no longer in the digest"), "wr-unconfirmed": (False, "confirm"),
              "wr-down": (False, "Bridge offline")}
    for ask_id, (success, words) in expect.items():
        got = by_id.get(ask_id, [])
        if not got:
            problems.append(f"the Watch was told nothing for {ask_id}")
        elif any(m.get("type") != "reply_result" or m.get("success") is not success or words not in str(m.get("error", "")) for m in got):
            problems.append(f"the Watch was told the wrong thing for {ask_id}: {got}")
    return problems


TESTS = ("testA_SentInTheThreadOnceAndRefusalsSayNotSent", "testB_BridgeDownTellsTheWatchNotSent")


def test_results(log: str) -> dict[str, str]:
    """Test name -> "passed" / "failed" / "skipped", from xcodebuild's `Test Case '-[Target.Class name]' ...` lines."""
    return dict(re.findall(r"Test Case '-\[\S+ (\w+)\]' (passed|failed|skipped)", log))


def outcome(log: str, wanted: str) -> list[str]:
    """What is wrong with one phase: each UI test must have run and ended `wanted`. The switch-off phase must also show
    the assertion that catches a reply that never arrived, so it failed for that reason and not another."""
    seen = test_results(log)
    problems = [f"{name}: {seen.get(name, 'did not run')}, wanted {wanted}" for name in TESTS if seen.get(name) != wanted]
    if wanted == "failed" and "the Watch was told nothing for wr-sent" not in log:
        problems.append("the log does not hold 'the Watch was told nothing for wr-sent': it failed for another reason")
    return problems


def judge(observer: str) -> int:
    gmail, watch, replies = _get(observer, "/gmail"), _get(observer, "/watch"), _get(observer, "/replies")
    print(f"WATCH-REPLY fake Gmail sends: {json.dumps(gmail, sort_keys=True)}")
    print(f"WATCH-REPLY told the Watch: {json.dumps(watch, sort_keys=True)}")
    print(f"WATCH-REPLY Bridge reply log: {json.dumps(replies, sort_keys=True)}")
    problems = verdict(gmail, watch, replies)
    for problem in problems:
        print(f"WATCH-REPLY FAIL {problem}")
    print("WATCH-REPLY PASS: the Watch's reply reached the fake Gmail in its thread once; refusals told the Watch 'Not sent'"
          if not problems else "WATCH-REPLY FAILED")
    return 1 if problems else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    s = sub.add_parser("serve")
    s.add_argument("--bridge-port", type=int, default=8765)
    s.add_argument("--observer-port", type=int, default=8766)
    s.add_argument("--workdir", type=Path, default=Path(os.environ.get("RUNNER_TEMP", "/tmp")) / "watch-reply")
    s.add_argument("--state-file", type=Path, default=STATE_FILE)
    j = sub.add_parser("judge")
    j.add_argument("--observer", default="http://127.0.0.1:8766")
    for name in ("outcome", "must-fail"):
        sub.add_parser(name).add_argument("log", type=Path)
    args = parser.parse_args(argv)
    if args.command in ("outcome", "must-fail"):
        wanted = "passed" if args.command == "outcome" else "failed"
        problems = outcome(args.log.read_text(encoding="utf-8", errors="replace"), wanted)
        for problem in problems:
            print(f"WATCH-REPLY FAIL {problem}")
        print(f"WATCH-REPLY {args.command}: " + ("as it must be" if not problems else "NOT as it must be"))
        return 1 if problems else 0
    if args.command == "serve":
        serve(args.bridge_port, args.observer_port, args.workdir, args.state_file)
        return 0
    return judge(args.observer)


if __name__ == "__main__":
    raise SystemExit(main())
