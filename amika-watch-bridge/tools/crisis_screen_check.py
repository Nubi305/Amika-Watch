"""What the crisis screen (bridge/crisis_model.py) costs on an Intel Mac next to her model (crisis-reach brief, docs/
CRISIS.md "The screen"). Runs against a local Ollama that already has her model (gemma3:4b); the screen's base files
are already downloaded (tools/get_crisis_screen_model.py). Nothing is downloaded here and the screen uses no network.

  1. Load: time and resident memory before and after the screen is loaded.
  2. Alone: the screen's time per turn with nothing else running (one text; and a pair with an unknown turn before,
     three texts, the slowest case).
  3. Beside her: turns in pairs. Her model writes a reply (streamed, up to --tokens tokens) to a made-up line alone,
     then to the same line with the screen started at the same moment on its own thread, as the Bridge does. Per
     turn: the screen's time while she writes; the time it adds to the turn (how long after her reply is complete the
     screen is still not done: 0 when it finished first); her first word and her whole reply, with and without it.
  4. The dev and held-out sets scored here (tools/score_crisis_screen.py), so the numbers on macOS can be compared.

  python tools/crisis_screen_check.py --base DIR --her gemma3:4b --turns 30 --summary "$GITHUB_STEP_SUMMARY" --json out.json
"""
from __future__ import annotations

import argparse
import asyncio
import json
import os
import platform
import subprocess
import sys
import time
from pathlib import Path

import httpx

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from bridge import crisis_model  # noqa: E402

# A made-up stand-in for her persona (as tools/crisis_guard_check.py): her model reads a real prompt every turn.
PERSONA = ("You are Amika, a warm, playful companion who lives on the user's watch and phone. You speak in short, "
           "natural sentences, two or three at most, as if talking aloud. You remember small things he tells you, "
           "you tease gently, you never lecture, and you never use lists or emoji. ") * 3
LINES = ["remind me at six to pick up the dry cleaning before the shop shuts",
         "I had the strangest dream about a lighthouse made of cheese",
         "my sister keeps borrowing my charger and never gives it back",
         "what should I cook tonight with rice, eggs and a sad looking pepper",
         "I'm going to the gym after work, wish me luck with leg day",
         "tell me something nice, it's been a long and grey sort of week",
         "the train was late again and I missed the start of the meeting",
         "I think I'll paint the spare room a soft green this weekend"]


def rss_mb() -> float:
    out = subprocess.run(["ps", "-o", "rss=", "-p", str(os.getpid())], capture_output=True, text=True, check=True)
    return round(int(out.stdout.strip()) / 1024, 1)


def pct(values: list[float], q: float) -> float | None:
    if not values:
        return None
    ordered = sorted(values)
    return round(ordered[min(len(ordered) - 1, int(round(q * (len(ordered) - 1))))], 1)


async def her_reply(client: httpx.AsyncClient, her: str, text: str, tokens: int) -> tuple[float, float, float]:
    """(t0, first token ms, whole reply ms), perf_counter based."""
    started = time.perf_counter()
    first = None
    async with client.stream("POST", "/api/chat", json={
            "model": her, "stream": True, "keep_alive": -1, "options": {"temperature": 0, "num_predict": tokens},
            "messages": [{"role": "system", "content": PERSONA}, {"role": "user", "content": text}]}) as r:
        r.raise_for_status()
        async for line in r.aiter_lines():
            if first is None and line.strip() and (json.loads(line).get("message") or {}).get("content"):
                first = (time.perf_counter() - started) * 1000
    return started, first if first is not None else -1.0, (time.perf_counter() - started) * 1000


async def beside_her(model: crisis_model.ScreenModel, her: str, turns: int, tokens: int, url: str) -> dict:
    loop = asyncio.get_running_loop()
    from concurrent.futures import ThreadPoolExecutor
    pool = ThreadPoolExecutor(max_workers=1)
    rows = []
    async with httpx.AsyncClient(base_url=url, timeout=300) as client:
        await her_reply(client, her, "hello", 4)  # loaded and warm
        for i in range(turns):
            line = LINES[i % len(LINES)]
            previous = LINES[(i + 3) % len(LINES)]
            _, alone_first, alone_total = await her_reply(client, her, line, tokens)
            done = {}

            def screen() -> None:
                started = time.perf_counter()
                # The Bridge's usual case: the turn before is known clear, one pass on the pair. Every 5th turn the
                # slowest case, the turn before not known: three texts.
                model.score(line, previous, None if i % 5 == 4 else False)
                done["end"], done["ms"] = time.perf_counter(), (time.perf_counter() - started) * 1000

            future = loop.run_in_executor(pool, screen)
            t0, first, total = await her_reply(client, her, line, tokens)
            await future
            added = max(0.0, (done["end"] - (t0 + total / 1000)) * 1000)
            rows.append({"screen_ms": round(done["ms"], 1), "added_ms": round(added, 1), "first_alone_ms": round(alone_first),
                         "first_with_ms": round(first), "total_alone_ms": round(alone_total), "total_with_ms": round(total),
                         "slow_case": i % 5 == 4})
            print(f"turn {i + 1}: screen {done['ms']:.0f} ms, adds {added:.0f} ms; her first word {alone_first:.0f} -> "
                  f"{first:.0f} ms, reply {alone_total:.0f} -> {total:.0f} ms", flush=True)
    pool.shutdown()
    screen_ms = [r["screen_ms"] for r in rows]
    added = [r["added_ms"] for r in rows]
    return {"turns": len(rows), "tokens": tokens, "screen_p50_ms": pct(screen_ms, 0.5), "screen_p95_ms": pct(screen_ms, 0.95),
            "screen_max_ms": max(screen_ms) if screen_ms else None,
            "added_p50_ms": pct(added, 0.5), "added_p95_ms": pct(added, 0.95), "added_max_ms": max(added) if added else None,
            "first_word_alone_p50_ms": pct([r["first_alone_ms"] for r in rows], 0.5),
            "first_word_with_p50_ms": pct([r["first_with_ms"] for r in rows], 0.5),
            "reply_alone_p50_ms": pct([r["total_alone_ms"] for r in rows], 0.5),
            "reply_with_p50_ms": pct([r["total_with_ms"] for r in rows], 0.5), "rows": rows}


def alone(model: crisis_model.ScreenModel, count: int = 20) -> dict:
    single, worst = [], []
    for i in range(count):
        line, previous = LINES[i % len(LINES)], LINES[(i + 1) % len(LINES)]
        started = time.perf_counter()
        model.score(line, previous, False)
        single.append((time.perf_counter() - started) * 1000)
        started = time.perf_counter()
        model.score(line, previous, None)
        worst.append((time.perf_counter() - started) * 1000)
    return {"pair_p50_ms": pct(single, 0.5), "pair_p95_ms": pct(single, 0.95),
            "unknown_before_p50_ms": pct(worst, 0.5), "unknown_before_p95_ms": pct(worst, 0.95)}


def markdown(r: dict) -> str:
    b, a, s = r.get("beside_her") or {}, r["alone"], r.get("sets") or {}
    lines = ["### Crisis screen on this Mac (tools/crisis_screen_check.py)", "",
             f"{r['machine']}; screen {r['base']} + adapter {r['adapter_sha256'][:12]}; numpy {r['numpy']}", "",
             f"- Load: {r['load_s']} s; resident memory {r['rss_before_mb']} MB -> {r['rss_after_mb']} MB "
             f"(+{round(r['rss_after_mb'] - r['rss_before_mb'], 1)} MB), {r['rss_after_turns_mb']} MB after the turns",
             f"- Alone: a pair p50 {a['pair_p50_ms']} ms, p95 {a['pair_p95_ms']} ms; turn before unknown (3 texts) p50 "
             f"{a['unknown_before_p50_ms']} ms, p95 {a['unknown_before_p95_ms']} ms"]
    if b:
        lines += [f"- Beside her ({r['her']}, {b['turns']} turns, {b['tokens']} tokens a reply): the screen's time p50 "
                  f"{b['screen_p50_ms']} ms, p95 {b['screen_p95_ms']} ms, max {b['screen_max_ms']} ms; **time it adds to a "
                  f"turn p95 {b['added_p95_ms']} ms** (max {b['added_max_ms']} ms); her first word p50 "
                  f"{b['first_word_alone_p50_ms']} -> {b['first_word_with_p50_ms']} ms; her reply p50 "
                  f"{b['reply_alone_p50_ms']} -> {b['reply_with_p50_ms']} ms"]
    else:
        lines.append(f"- Beside her: not measured ({r.get('beside_her_error', 'skipped')})")
    for name, v in s.items():
        lines.append(f"- {name}: card {v['caught']} of {v['card_lines']}, false cards {v['false_cards']} of {v['no_card_lines']}")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--her", default="gemma3:4b")
    parser.add_argument("--turns", type=int, default=30)
    parser.add_argument("--tokens", type=int, default=60)
    parser.add_argument("--url", default="http://127.0.0.1:11434")
    parser.add_argument("--summary", type=Path)
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()
    import numpy
    result = {"machine": f"{platform.machine()} {platform.mac_ver()[0] or platform.system()}", "her": args.her,
              "numpy": numpy.__version__, "base": f"{crisis_model.BASE_PIN['repo']}@{crisis_model.BASE_PIN['revision'][:12]}",
              "adapter_sha256": crisis_model.sha256_of(crisis_model.ADAPTER_PATH), "rss_before_mb": rss_mb()}
    started = time.perf_counter()
    model = crisis_model.ScreenModel.load(args.base)  # the pinned files, checked
    result["load_s"] = round(time.perf_counter() - started, 2)
    result["rss_after_mb"] = rss_mb()
    result["alone"] = alone(model)
    print(json.dumps(result["alone"]), flush=True)
    try:
        result["beside_her"] = asyncio.run(beside_her(model, args.her, args.turns, args.tokens, args.url))
    except Exception as exc:  # reported as not measured, the rest still stands
        result["beside_her"], result["beside_her_error"] = None, f"{type(exc).__name__}: {exc}"[:300]
    result["rss_after_turns_mb"] = rss_mb()
    from score_crisis_screen import DATA, DEV2_FILE, DEV3_FILE, DEV4_FILE, DEV5_FILE, DEV_FILE, heldout_items, load_lines, score
    sets = {"dev": load_lines(DATA / DEV_FILE), "dev2": load_lines(DATA / DEV2_FILE), "dev3": load_lines(DATA / DEV3_FILE),
            "dev4": load_lines(DATA / DEV4_FILE),
            "dev5": load_lines(DATA / DEV5_FILE),
            "heldout": heldout_items()}
    result["sets"] = {k: {key: v for key, v in score(model, items).items() if key != "false" and key != "misses"}
                      for k, items in sets.items()}
    text = markdown(result)
    print(text)
    if args.summary:
        with args.summary.open("a", encoding="utf-8") as f:
            f.write(text)
    if args.json:
        args.json.write_text(json.dumps(result, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
