"""The first evening on his Mac, replayed against a running amika-brain: Ollama comes after her brain (the install
order), and he talks while her model is still reading her persona.

    python tools/first_evening.py --brain http://127.0.0.1:5202 --summary FILE

It reads her brain's own state (GET /api/evo/health: mind_state, warming_s, persona_read), sends Talks while she
is warming and times each answer, waits until she is ready, then times the first Talks after it. Prints a Markdown
report. Exits 1 when a Talk sent while she was warming was not answered at once (that is what the Bridge waited
20 s for on the lead's run 46991146148), or when she never became ready (run 47005251901: every load was refused
and she stayed "waiting", yet the step passed). The Intel Mac workflow runs it; no model or key of its own.
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import time
import uuid
from typing import Any, Optional

import aiohttp
import socketio

AT_ONCE_S = 2.0  # a Talk while she warms must be answered within this (her brain does not ask the model)
EVENING = [("[Context: Time 8:41pm, at home]", "Hey Amika, are you there?"),
           ("[Context: Time 8:42pm, at home, battery 64%]", "I just got home. Long day."),
           ("[Context: Time 8:44pm, at home]", "What should I cook tonight?")]


async def health(http: aiohttp.ClientSession, brain: str) -> dict[str, Any]:
    try:
        async with http.get(f"{brain}/api/evo/health", timeout=aiohttp.ClientTimeout(total=3)) as r:
            return await r.json()
    except (aiohttp.ClientError, asyncio.TimeoutError, ValueError):
        return {}


async def talk(brain: str, text: str, context: str, timeout_s: float = 300.0) -> dict[str, Any]:
    """One Talk as the Bridge sends it; when each event came, and how it ended."""
    sio = socketio.AsyncClient(reconnection=False)
    turn_id = f"evening-{uuid.uuid4().hex[:8]}"
    seen: dict[str, Any] = {}
    done = asyncio.Event()
    started = 0.0

    def on(event: str):
        async def handler(data: Any = None) -> None:
            if not isinstance(data, dict) or data.get("turn_id") != turn_id:
                return
            seen.setdefault(event + "_s", round(time.monotonic() - started, 2))
            if event == "error":
                seen["error"] = data.get("message")
            if event == "surface_done":
                seen["first_words"] = data.get("reply")
            if event == "end":
                done.set()
        return handler

    for event in ("begin", "surface_done", "deep_done", "error", "end"):
        sio.on(event, on(event))
    await sio.connect(brain, transports=["websocket"], wait_timeout=5)
    try:
        started = time.monotonic()
        await sio.emit("message", {"text": text, "turn_id": turn_id, "context": context, "channel": "voice", "voice": True})
        try:
            await asyncio.wait_for(done.wait(), timeout_s)
        except asyncio.TimeoutError:
            seen["error"] = f"no end in {timeout_s:.0f} s"
        if "error" not in seen:
            await sio.call("protect", {}, timeout=5)
            await sio.emit("speech_done", {"turn_id": turn_id})
    finally:
        await sio.disconnect()
    return {"said": text, **seen}


async def evening(brain: str, talks_while_warming: int = 3, wait_s: float = 900.0, poll_s: float = 0.5) -> dict[str, Any]:
    out: dict[str, Any] = {"states": [], "while_warming": [], "after_ready": []}
    began = time.monotonic()
    async with aiohttp.ClientSession() as http:
        last = None
        while time.monotonic() - began < wait_s:  # waiting (no Ollama yet) -> warming
            state = (await health(http, brain)).get("mind_state")
            if state != last:
                out["states"].append({"state": state, "at_s": round(time.monotonic() - began, 1)})
                last = state
            if state in ("warming", "ready"):
                break
            await asyncio.sleep(poll_s)
        if last == "warming":
            for i in range(talks_while_warming):
                row = await talk(brain, *reversed(EVENING[i % len(EVENING)]))
                row["state"] = (await health(http, brain)).get("mind_state")
                out["while_warming"].append(row)
        while time.monotonic() - began < wait_s:
            now = await health(http, brain)
            if now.get("mind_state") != last:
                last = now.get("mind_state")
                out["states"].append({"state": last, "at_s": round(time.monotonic() - began, 1)})
            if last == "ready":
                out["persona_read"] = now.get("persona_read")
                break
            await asyncio.sleep(poll_s)
        if last == "ready":
            for context, text in EVENING:
                out["after_ready"].append(await talk(brain, text, context))
    out["warming_seen"] = any(s["state"] == "warming" for s in out["states"])
    out["ready_seen"] = any(s["state"] == "ready" for s in out["states"])
    out["slow_while_warming"] = [row for row in out["while_warming"]
                                 if row.get("end_s") is None or row["end_s"] > AT_ONCE_S or row.get("error") != "warming"]
    return out


def report(out: dict[str, Any], talk_timeout_s: float) -> str:
    def n(v: Optional[float]) -> str:
        return "not measured" if v is None else f"{v:.2f}"

    lines = ["## The first evening: Ollama after her brain, Talks while she warms", "",
             "Her brain's states (GET /api/evo/health): " + ", ".join(f"{s['state']} at {s['at_s']} s" for s in out["states"]), ""]
    read = out.get("persona_read") or {}
    if read:
        lines.append(f"Warm-up: {read.get('seconds')} s in all (load {read.get('load_s')} s, persona read {read.get('read_s')} s "
                     f"for {read.get('tokens')} tokens, {read.get('ms_per_token')} ms per token).")
    lines += ["", "| when | he said | answered (end, s) | error | first words (s) | whole reply (s) |", "|---|---|---|---|---|---|"]
    for when, rows in (("while warming", out["while_warming"]), ("once ready", out["after_ready"])):
        for row in rows:
            lines.append(f"| {when} | {row['said']} | {n(row.get('end_s'))} | {row.get('error', '')} | "
                         f"{n(row.get('surface_done_s'))} | {n(row.get('end_s') if 'error' not in row else None)} |")
    if not out["warming_seen"]:
        lines.append("\nShe was never seen warming (the warm-up was over before the first look): the Talks while warming "
                     "were not measured.")
    first = next((row for row in out["after_ready"] if "error" not in row), None)
    if first is not None:
        within = first.get("end_s") is not None and first["end_s"] <= talk_timeout_s
        lines.append(f"\nFirst Talk once ready: whole reply in {n(first.get('end_s'))} s "
                     f"({'within' if within else 'OVER'} TALK_TIMEOUT_S {talk_timeout_s:g} s, before her voice).")
    if not out.get("ready_seen", True):
        lines.append("\n**FAILED: she never became ready (her brain's log says why).**")
    if out["slow_while_warming"]:
        lines.append(f"\n**FAILED: a Talk while she warmed was not answered \"warming\" within {AT_ONCE_S:g} s.**")
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="first_evening")
    parser.add_argument("--brain", default="http://127.0.0.1:5202")
    parser.add_argument("--talks", type=int, default=3)
    parser.add_argument("--wait", type=float, default=900.0)
    parser.add_argument("--talk-timeout", type=float, default=20.0, help="the Bridge's TALK_TIMEOUT_S to compare with")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    out = asyncio.run(evening(args.brain, args.talks, args.wait))
    text = report(out, args.talk_timeout)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=1)
    return 1 if out["slow_while_warming"] or not out["ready_seen"] else 0


if __name__ == "__main__":
    sys.exit(main())
