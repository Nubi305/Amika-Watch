"""Her phone's mind, speed by proxy (docs/briefs/phone-bakeoff.md, step 4): a GGUF file through llama.cpp's
llama-server on GitHub's arm64 macOS runner, CPU only, 2 threads; the iPhone itself is not measured.

    python tools/phone_speed.py turns --server http://127.0.0.1:8090 --label NAME --file F.gguf --pid PID \
        --log server.log --bench bench.json --json out.json [--summary FILE]
    python tools/phone_speed.py compare --base gemma3.json OTHER.json ... [--summary FILE]

`turns` is turn-shaped, as the phone would run her (docs/PHONE_FIRST.md): her real prompt (her persona, the example
exchanges, a conversation, this moment's context; OllamaMind.messages, rendered by the server's own chat template)
cut to tokens. The first PREFIX tokens (2,219: her persona prefix) are read once and saved (llama-server's slot save,
the phone's llama_state_seq_save_file); each turn restores them, reads NEW more tokens (250) and writes DECODE (32,
past the end of turn). Per turn: the restore, the first token after the request, llama-server's own prompt and
decode timings, and how many tokens it read (which must be NEW: anything more means the prefix was read again).
Then the file's size, the server's resident memory after the turns, llama.cpp's own buffer sizes at a 4K context,
and llama-bench's numbers (pp NEW and tg DECODE at depth PREFIX, read from --bench).

The phone by proxy: times × 0.59-0.63 (Geekbench 6 single-core, M1 → A19 Pro), speeds ÷ the same; labelled a proxy.
`compare` sets each file against the base (the phone's gemma3:4b file): a challenger is faster when its proxy first
token or its decode is at least 25% better.
"""
from __future__ import annotations

import argparse
import json
import re
import statistics
import subprocess
import sys
import time
import urllib.request
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Callable, Iterator, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

RATIO = (0.59, 0.63)  # phone time = runner time × this (GB6 single-core M1 / A19 Pro)
BAR = 0.25
PREFIX, NEW, DECODE = 2219, 250, 32


def post(url: str, path: str, body: dict, timeout_s: float = 900.0) -> dict:
    request = urllib.request.Request(url.rstrip("/") + path, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request, timeout=timeout_s) as response:  # noqa: S310 (loopback only)
        return json.loads(response.read() or b"{}")


def stream(url: str, body: dict, timeout_s: float = 900.0) -> Iterator[dict]:
    request = urllib.request.Request(url.rstrip("/") + "/completion", data=json.dumps({**body, "stream": True}).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request, timeout=timeout_s) as response:  # noqa: S310 (loopback only)
        for raw in response:
            line = raw.decode("utf-8", "replace").strip()
            if line.startswith("data:") and line[5:].strip() != "[DONE]":
                yield json.loads(line[5:].strip())


def her_messages(rounds: int = 3) -> list[dict]:
    """Her real prompt: persona, examples, a made-up conversation (slot_check's Talks, her replies made up), now."""
    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona
    from slot_check import HISTORY_TALKS, NOW_CONTEXT

    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama("http://127.0.0.1:1"), "unused", Persona(user_name="Sam", city="Larkhaven"),  # made up
                      clock=lambda: clock[0])
    history: list[tuple[str, str]] = []
    for r in range(rounds):
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r + i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            history.append((mind.user_content(text, context), '[casual_smile]"Mm, tell me more about that."'))
    last, context = history.pop()[0], ""
    return mind.messages(history, last, context, sent=last)


def prompt_tokens(url: str, messages: list[dict]) -> list[int]:
    text = post(url, "/apply-template", {"messages": messages})["prompt"]
    return post(url, "/tokenize", {"content": text, "add_special": True, "parse_special": True})["tokens"]


def windows(tokens: list[int], prefix: int, new: int, turns: int) -> tuple[list[int], list[list[int]]]:
    """The prefix, and `turns` different NEW-token parts after it (cycling through what is left)."""
    if len(tokens) < prefix + new:
        raise SystemExit(f"her prompt is {len(tokens)} tokens: fewer than {prefix} + {new}")
    rest = tokens[prefix:]
    step = max(1, (len(rest) - new) // max(1, turns - 1)) if len(rest) > new else 1
    parts = []
    for k in range(turns):
        start = min(k * step, len(rest) - new)
        parts.append(rest[start:start + new])
    return tokens[:prefix], parts


def one_turn(url: str, prompt: list[int], decode: int, chunks: Callable[..., Iterator[dict]] = stream) -> dict:
    started = time.perf_counter()
    first, timings = None, {}
    for chunk in chunks(url, {"prompt": prompt, "n_predict": decode, "cache_prompt": True, "ignore_eos": True,
                              "temperature": 0.0, "samplers": ["top_k"], "top_k": 1}):
        if chunk.get("timings"):
            timings = chunk["timings"]
        if first is None and not chunk.get("stop"):
            first = time.perf_counter() - started
    return {"first_token_s": _r(first), "whole_s": _r(time.perf_counter() - started),
            "read_tokens": timings.get("prompt_n"), "read_ms": _r(timings.get("prompt_ms")),
            "read_per_s": _r(timings.get("prompt_per_second")), "decoded": timings.get("predicted_n"),
            "decode_per_s": _r(timings.get("predicted_per_second")), "cached": timings.get("cache_n")}


def slot(url: str, action: str, name: str) -> float:
    started = time.perf_counter()
    post(url, f"/slots/0?action={action}", {"filename": name})
    return round(time.perf_counter() - started, 3)


def run_turns(url: str, prefix: list[int], parts: list[list[int]], decode: int, turn=one_turn,
              slots: Callable[[str, str, str], float] = slot) -> dict:
    warm = turn(url, prefix, 1)  # the prefix read once (her persona), then saved as the phone saves it
    saved: Optional[float]
    try:
        saved = slots(url, "save", "prefix.bin")
    except OSError as error:  # an older server, or the model's cache cannot be saved: the plain prompt cache then
        print(f"slot save failed ({error}): each turn uses llama-server's prompt cache instead", file=sys.stderr)
        saved = None
    rows = []
    for k, part in enumerate(parts):
        restore = None
        if saved is not None:
            try:
                restore = slots(url, "restore", "prefix.bin")
            except OSError as error:
                print(f"slot restore failed ({error})", file=sys.stderr)
        row = turn(url, prefix + part, decode)
        row["restore_s"] = restore
        row["turn_first_token_s"] = _r((row["first_token_s"] or 0) + (restore or 0)) if row["first_token_s"] else None
        rows.append({"turn": k + 1, **row})
    return {"prefix_read": warm, "save_s": saved, "turns": rows}


# --- memory and llama-bench -------------------------------------------------------------------------------------

def rss_mb(pid: int) -> Optional[float]:
    try:
        out = subprocess.run(["ps", "-o", "rss=", "-p", str(pid)], capture_output=True, text=True, check=True).stdout
        return round(int(out.split()[0]) / 1024, 1)
    except (subprocess.CalledProcessError, ValueError, IndexError):
        return None


BUFFER = re.compile(r"(?P<what>\S+)\s+(?P<kind>model buffer|KV buffer|compute buffer|RS buffer|output buffer)\s+size\s*=\s*(?P<mb>[\d.]+)\s*MiB")


def buffers(log_text: str) -> dict[str, float]:
    """llama.cpp's own buffer sizes from its load log: weights (by device), KV cache, recurrent state, compute."""
    out: dict[str, float] = {}
    for match in BUFFER.finditer(log_text):
        key = f"{match['kind']} ({match['what'].rstrip(':')})"
        out[key] = round(out.get(key, 0.0) + float(match["mb"]), 1)
    return out


def bench_numbers(rows: list[dict]) -> dict[str, Any]:
    """llama-bench -o json: the prompt read (n_prompt) and the decode (n_gen) rows, tokens/s at their depth."""
    out: dict[str, Any] = {}
    for row in rows:
        kind = "pp" if row.get("n_prompt") and not row.get("n_gen") else "tg" if row.get("n_gen") else None
        if kind:
            n = row.get("n_prompt") if kind == "pp" else row.get("n_gen")
            out[f"{kind}{n}@d{row.get('n_depth', 0)}"] = {"per_s": _r(row.get("avg_ts")), "sd": _r(row.get("stddev_ts")),
                                                         "threads": row.get("n_threads"), "build": row.get("build_commit")}
    return out


# --- the judge's numbers ----------------------------------------------------------------------------------------

def summarize(result: dict) -> dict[str, Any]:
    turns = result["turns"]
    first = _med(turns, "turn_first_token_s")
    decode = _med(turns, "decode_per_s")
    reread = [t["turn"] for t in turns if t.get("read_tokens") not in (None, result["new"])]
    return {"first_token_s": first, "decode_per_s": decode, "read_per_s": _med(turns, "read_per_s"),
            "restore_s": _med(turns, "restore_s"), "turns": len(turns), "prefix_read_again": reread,
            "proxy_first_token_s": None if first is None else [round(first * r, 2) for r in RATIO],
            "proxy_decode_per_s": None if decode is None else [round(decode / r, 1) for r in reversed(RATIO)]}


def compare(base: dict, other: dict) -> dict[str, Any]:
    b, o = base["summary"], other["summary"]
    lower = None if not b["first_token_s"] or o["first_token_s"] is None else round(1 - o["first_token_s"] / b["first_token_s"], 3)
    faster = None if not b["decode_per_s"] or o["decode_per_s"] is None else round(o["decode_per_s"] / b["decode_per_s"] - 1, 3)
    met = None if lower is None and faster is None else bool((lower or 0) >= BAR or (faster or 0) >= BAR)
    return {"label": other["label"], "first_token_lower": lower, "decode_faster": faster, "speed_bar": met}


def table(results: list[dict]) -> str:
    lines = ["| file | size (GB) | RSS after turns (MB) | KV + compute at 4K (MiB) | first token, runner (s) | decode, runner (tok/s) "
             "| first token, phone proxy (s) | decode, phone proxy (tok/s) | llama-bench pp/tg at depth (tok/s) | prefix read again |",
             "|---|---|---|---|---|---|---|---|---|---|"]
    for r in results:
        s = r["summary"]
        kv = sum(v for k, v in r.get("buffers", {}).items() if not k.startswith("model buffer"))
        bench = ", ".join(f"{k} {v['per_s']}" for k, v in (r.get("bench") or {}).items()) or "not measured"
        proxy_ft = "–".join(str(x) for x in s["proxy_first_token_s"] or []) or "not measured"
        proxy_dec = "–".join(str(x) for x in s["proxy_decode_per_s"] or []) or "not measured"
        lines.append(f"| {r['label']} | {r['size_bytes'] / 1e9:.2f} | {r.get('rss_mb')} | {round(kv, 1)} | {s['first_token_s']} "
                     f"| {s['decode_per_s']} | {proxy_ft} | {proxy_dec} | {bench} | {s['prefix_read_again'] or 'no'} |")
    return "\n".join(lines) + "\n"


def _r(v: Optional[float]) -> Optional[float]:
    return None if v is None else round(float(v), 3)


def _med(rows: list[dict], key: str) -> Optional[float]:
    got = [r[key] for r in rows if r.get(key) is not None]
    return round(statistics.median(got), 3) if got else None


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    turns = sub.add_parser("turns")
    turns.add_argument("--server", required=True)
    turns.add_argument("--label", required=True)
    turns.add_argument("--file", required=True)
    turns.add_argument("--pid", type=int)
    turns.add_argument("--log")
    turns.add_argument("--bench", help="llama-bench -o json output for this file")
    turns.add_argument("--turns", type=int, default=6)
    turns.add_argument("--prefix", type=int, default=PREFIX)
    turns.add_argument("--new", type=int, default=NEW)
    turns.add_argument("--decode", type=int, default=DECODE)
    turns.add_argument("--json", required=True)
    turns.add_argument("--summary")
    cmp = sub.add_parser("compare")
    cmp.add_argument("--base", required=True)
    cmp.add_argument("others", nargs="*")
    cmp.add_argument("--summary")
    args = parser.parse_args(argv)
    if args.command == "turns":
        tokens = prompt_tokens(args.server, her_messages())
        prefix, parts = windows(tokens, args.prefix, args.new, args.turns)
        result: dict[str, Any] = {"label": args.label, "file": Path(args.file).name, "size_bytes": Path(args.file).stat().st_size,
                                  "prompt_tokens": len(tokens), "prefix": args.prefix, "new": args.new, "decode": args.decode,
                                  **run_turns(args.server, prefix, parts, args.decode)}
        result["rss_mb"] = rss_mb(args.pid) if args.pid else None
        result["buffers"] = buffers(Path(args.log).read_text(errors="replace")) if args.log else {}
        result["bench"] = bench_numbers(json.loads(Path(args.bench).read_text())) if args.bench and Path(args.bench).exists() else {}
        result["summary"] = summarize(result)
        Path(args.json).write_text(json.dumps(result, indent=1))
        text = f"### {args.label}\n\n" + table([result])
        print(text)
        print(json.dumps(result["summary"]))
        if args.summary:
            with open(args.summary, "a", encoding="utf-8") as out:
                out.write(text + "\n")
        return 0
    base = json.loads(Path(args.base).read_text())
    others = [json.loads(Path(p).read_text()) for p in args.others]
    text = "## Phone proxy speed (arm64 runner, CPU, 2 threads; times × 0.59–0.63 for the phone: a proxy)\n\n"
    text += table([base, *others]) + "\n| against " + base["label"] + " | first token lower | decode faster | ≥ 25% |\n|---|---|---|---|\n"
    for other in others:
        c = compare(base, other)
        text += f"| {c['label']} | {c['first_token_lower']} | {c['decode_faster']} | {c['speed_bar']} |\n"
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as out:
            out.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
