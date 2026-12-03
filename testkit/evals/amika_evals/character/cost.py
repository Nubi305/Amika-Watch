"""What her persona costs to read (docs/CHARACTER.md, "What the longer persona costs"): for each persona, `runs` times,
the model is unloaded, then her real warm-up (OllamaMind._warm_now: load, then read her character and the example
exchanges once) is timed, and one turn after it shows how much each turn reads on top (the moment block and his words).

Ollama's own counts: `prompt_eval_count` is the tokens it read, `prompt_eval_duration` how long that took. On a GitHub
runner's CPU the seconds are relative only (his Mac's are not these).
"""
from __future__ import annotations

import statistics
import threading
import time
from datetime import datetime
from pathlib import Path
from typing import Callable, Optional

from . import harness

TURN = "Hey. I'm home. What a day."
TURN_CONTEXT = "[Context: time 2026-11-18T19:40:00-08:00; timezone America/Los_Angeles; he is talking to you through his Apple Watch]"


def unload(ollama, model: str) -> None:
    """keep_alive 0: Ollama drops the model, and with it everything it had read."""
    ollama.load(model, "0")


def one(ollama, model: str, variant: "harness.Variant", num_ctx: int) -> dict:
    from amika_brain.ollama import OllamaMind
    from amika_brain.persona import Persona

    persona = Persona(**({"folder": variant.folder} if variant.folder else {}), user_name=harness.USER_NAME, city=harness.CITY)
    mind = OllamaMind(ollama, model, persona, num_ctx=num_ctx, clock=lambda: datetime.fromisoformat(harness.DEFAULT_NOW))
    unload(ollama, model)
    mind._warm_now(threading.Event(), lambda line: None)
    read = dict(mind.persona_read)
    stats: dict = {}
    started = time.perf_counter()
    for _ in mind.stream([], TURN, TURN_CONTEXT, threading.Event(), stats):
        pass
    return {"warm_tokens": read.get("tokens"), "load_s": read.get("load_s"), "read_s": read.get("read_s"),
            "warm_s": read.get("seconds"), "examples": len(persona.examples),
            "turn_tokens_read": stats.get("prompt_eval_count"), "turn_read_s": round(float(stats.get("prompt_eval_duration") or 0) / 1e9, 2),
            "turn_s": round(time.perf_counter() - started, 2)}


def measure(ollama, variants: list[str], work: Path, *, model: str = harness.HER_MODEL, num_ctx: int = 4096, runs: int = 3,
            progress: Optional[Callable[[str, dict], None]] = None) -> dict:
    out: dict = {"model": model, "runs": runs, "personas": {}}
    for name in variants:
        variant = harness.load_variant(name, work)
        rows = []
        for _ in range(runs):
            rows.append(one(ollama, model, variant, num_ctx))
            if progress:
                progress(name, rows[-1])
        mean = {key: round(statistics.fmean(r[key] for r in rows if r[key] is not None), 2)
                for key in ("warm_tokens", "load_s", "read_s", "warm_s", "turn_tokens_read", "turn_read_s")
                if any(r[key] is not None for r in rows)}
        out["personas"][name] = {"rows": rows, "mean": mean}
    unload(ollama, model)
    return out


def markdown(result: dict) -> str:
    lines = [f"## What her persona costs to read ({result['model']}, {result['runs']} cold starts each)", "",
             "| persona | examples | tokens read at start | load s | read s | turn reads (tokens) | turn read s |", "|---|---|---|---|---|---|---|"]
    for name, data in result["personas"].items():
        m, rows = data["mean"], data["rows"]
        spread = lambda key: "/".join(str(r[key]) for r in rows)
        lines.append(f"| {name} | {rows[0]['examples']} | {m.get('warm_tokens')} | {spread('load_s')} | {spread('read_s')} | "
                     f"{m.get('turn_tokens_read')} | {spread('turn_read_s')} |")
    return "\n".join(lines) + "\n"
