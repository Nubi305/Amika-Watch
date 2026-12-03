"""The probe's time next to a Talk's first word, through a running Bridge (intel-waits, docs/PERF.md).

    python testkit/probe_vs_talk.py --bridge http://127.0.0.1:8765 --key KEY --count 5 [--summary FILE] [--json FILE]
    python testkit/probe_vs_talk.py --start-bridge VENV_PYTHON --home DIR ...   (starts a live Bridge with a fresh key
                                                                                  on 127.0.0.1:8765 and stops it after)

Auto (docs/PHONE_BRAIN.md) compares the Mac's speed from two kinds of number: a turn of his (first word, measured on
the iPhone) and the Bridge's probe (POST /brain/probe: her brain's first token for "Say hello in one word.", no
network, no voice). They are not the same thing, so AmikaCore scales a probe by BrainSpeed.probeScale. This prints
both, `count` of each, one after the other on the same brain, and their ratio (median Talk first word / median probe).

A Talk is POST /talk/stream as the apps send it; its first word is the first `text` event after the request went
(the client's clock: what the iPhone measures). Standard library only. Prints "not measured" for anything that did not
come back; never raises.
"""
from __future__ import annotations

import argparse
import json
import os
import secrets
import statistics
import subprocess
import time
import urllib.error
import urllib.request
from typing import Optional

TEXTS = ("Good morning, Amika.", "What should I have for lunch?", "I just got home. Long day.",
         "Tell me something nice.", "Goodnight, Amika.", "How was your day?", "I'm a bit tired.")
CONTEXT = {"time": "2026-12-01T08:05:00-05:00", "timezone": "America/New_York", "device": "phone",
           "quiet_hours": False, "workout_active": False}


def post(url: str, key: str, body: dict, timeout: float, accept: str = "application/json"):
    request = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST",
                                     headers={"X-API-Key": key, "Content-Type": "application/json", "Accept": accept})
    return urllib.request.urlopen(request, timeout=timeout)


def probe(bridge: str, key: str) -> tuple[Optional[float], str]:
    try:
        with post(f"{bridge}/brain/probe", key, {}, timeout=120) as response:
            answer = json.load(response)
    except Exception as error:  # noqa: BLE001
        return None, type(error).__name__
    if answer.get("probed") and answer.get("first_word_ms") is not None:
        return float(answer["first_word_ms"]), ""
    return None, answer.get("reason") or "not probed"


def talk(bridge: str, key: str, number: int, text: str) -> dict:
    """First `text` event and `done`, in ms from the request; how it ended."""
    body = {"user_id": "main", "session_id": "6F1C2D3E-0000-4000-8000-0000000000%02d" % number, "text": text,
            "context": CONTEXT}
    out: dict = {"first_word_ms": None, "first_sentence_ms": None, "done_ms": None, "error": ""}
    started = time.monotonic()
    try:
        with post(f"{bridge}/talk/stream", key, body, timeout=120, accept="text/event-stream") as response:
            event = ""
            for raw in response:
                line = raw.decode("utf-8", "replace").rstrip("\n")
                ms = round((time.monotonic() - started) * 1000, 1)
                if line.startswith("event: "):
                    event = line[7:].strip()
                elif line.startswith("data: "):
                    if event == "text" and out["first_word_ms"] is None:
                        out["first_word_ms"] = ms
                    elif event == "sentence" and out["first_sentence_ms"] is None:
                        out["first_sentence_ms"] = ms
                        if out["first_word_ms"] is None:  # a Bridge that sends sentences only
                            out["first_word_ms"] = ms
                    elif event in ("done", "error"):
                        out["done_ms"] = ms
                        data = json.loads(line[6:] or "{}")
                        out["error"] = data.get("error", "") if event == "done" else "error: " + str(data.get("error"))
                        out["fallback"] = bool(data.get("fallback")) if event == "done" else True
                        break
    except urllib.error.HTTPError as refused:
        out["error"] = f"HTTP {refused.code}"
    except Exception as error:  # noqa: BLE001
        out["error"] = type(error).__name__
    return out


def median(values: list[float]) -> Optional[float]:
    return statistics.median(values) if values else None


def seconds(ms: Optional[float]) -> str:
    return "not measured" if ms is None else f"{ms / 1000:.2f} s"


def start_bridge(python: str, home: str, port: int, log_path: str) -> tuple[subprocess.Popen, str]:
    """A live Bridge against the brain on this machine (OpenAmika's default ports), loopback only, a fresh key."""
    key = secrets.token_hex(24)
    os.makedirs(home, exist_ok=True)
    main_py = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "amika-watch-bridge", "main.py")
    env = {**os.environ, "HOME": home, "BRIDGE_" + "API_KEY": key, "OPENAMIKA_MODE": "live", "BONJOUR": "off",
           "BRIDGE_HOST": "127.0.0.1", "BRIDGE_PORT": str(port), "TALK_TIMEOUT_S": "30",
           "BRIDGE_LOG_DIR": os.path.join(home, "logs")}
    log = open(log_path, "w")  # noqa: SIM115 (kept open while the Bridge runs)
    process = subprocess.Popen([os.path.abspath(python) if os.sep in python else python, main_py], cwd=home, env=env, stdout=log, stderr=subprocess.STDOUT)
    for _ in range(90):
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=2) as response:
                print("Bridge health:", response.read().decode()[:300])
                break
        except Exception:  # noqa: BLE001
            time.sleep(1)
    return process, key


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--bridge", default="http://127.0.0.1:8000")
    parser.add_argument("--key", default="")
    parser.add_argument("--start-bridge", metavar="PYTHON", help="start a live Bridge with this Python (a venv with its requirements)")
    parser.add_argument("--home", default="/tmp/probe-vs-talk-bridge")
    parser.add_argument("--count", type=int, default=5)
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    bridge = None
    if args.start_bridge:
        bridge, args.key = start_bridge(args.start_bridge, args.home, 8765, os.path.join(args.home, "bridge.log"))
        args.bridge = "http://127.0.0.1:8765"
    try:
        return measure(args)
    finally:
        if bridge is not None:
            bridge.terminate()
            bridge.wait(timeout=20)


def measure(args: argparse.Namespace) -> int:
    probes, probe_notes, talks = [], [], []
    # Alternate, so a warming model or a busy runner weighs on both kinds alike.
    for n in range(args.count):
        ms, why = probe(args.bridge, args.key)
        probes.append(ms)
        probe_notes.append(why)
        talks.append(talk(args.bridge, args.key, n + 1, TEXTS[n % len(TEXTS)]))
    words = [t["first_word_ms"] for t in talks if t["first_word_ms"] is not None and not t.get("fallback")]
    probe_ms = [p for p in probes if p is not None]
    ratio = (median(words) / median(probe_ms)) if words and probe_ms and median(probe_ms) else None
    lines = [f"### Probe next to Talk, through the Bridge {args.label}".rstrip(), "",
             "| # | probe (her brain's first token) | Talk first word | Talk first sentence | Talk done | how it ended |",
             "|---|---|---|---|---|---|"]
    for n, (p, why, t) in enumerate(zip(probes, probe_notes, talks), start=1):
        ended = t["error"] or ("fallback" if t.get("fallback") else "ok")
        lines.append(f"| {n} | {seconds(p) if p is not None else 'not measured (' + why + ')'} | {seconds(t['first_word_ms'])} "
                     f"| {seconds(t['first_sentence_ms'])} | {seconds(t['done_ms'])} | {ended} |")
    lines += ["", f"Median probe: {seconds(median(probe_ms))} ({len(probe_ms)} of {args.count}). "
              f"Median Talk first word: {seconds(median(words))} ({len(words)} of {args.count}, fallbacks left out). "
              f"Ratio (Talk / probe): {'not measured' if ratio is None else f'{ratio:.1f}'}."]
    text = "\n".join(lines)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n\n")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump({"probes_ms": probes, "probe_notes": probe_notes, "talks": talks, "ratio": ratio}, f, indent=1)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
