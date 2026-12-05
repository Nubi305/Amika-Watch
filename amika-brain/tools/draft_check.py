"""Speculative decoding for her Intel mind (docs/briefs/fast-mind.md, step 4): does a small draft model make gemma3:4b
write faster on a CPU, with her own prompt?

    python tools/draft_check.py --plain http://127.0.0.1:8081 --draft http://127.0.0.1:8082 --rounds 4 --json FILE

Two llama-servers on one machine, the same main model (gemma3 4B, Q4_K_M): `--plain` alone, `--draft` with a small
draft model (`-md`). Her real prompt (OllamaMind.messages: her persona, the conversation so far, this moment's context
and his words; slot_check's Talks and Watch context), her temperature and reply length, streamed through each
server's /v1/chat/completions, the two servers in turn Talk by Talk (a slow stretch of the runner falls on both). Per
Talk: the first token, the first segment handed over (persona.SegmentStream: when her voice could start), the whole
reply, the writing speed and the draft's acceptance (llama-server's own `timings`). Each server reads her persona once
first (its own prompt cache, as Ollama's), not timed.

The bar for going on (her first sound, the fast-mind brief): the first segment handed at least 30% sooner with the
draft, median. Writing speed alone is reported, not judged. Not measured: her ears and voice (first_sound.py does
those, on Ollama), the user's Mac.
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys
import threading
import time
import urllib.request
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Iterator, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from amika_brain.ollama import ANSWER_TOKENS, Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona, SegmentStream  # noqa: E402
from slot_check import HISTORY_TALKS, NOW_CONTEXT  # noqa: E402

BAR = 0.30
SERVERS = ("plain", "draft")


def stream(url: str, body: dict, timeout_s: float = 600.0) -> Iterator[dict]:
    """llama-server's /v1/chat/completions, streamed: each `data:` chunk as a dict."""
    request = urllib.request.Request(url.rstrip("/") + "/v1/chat/completions", data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request, timeout=timeout_s) as response:  # noqa: S310 (loopback only)
        for raw in response:
            line = raw.decode("utf-8", "replace").strip()
            if not line.startswith("data:"):
                continue
            data = line[5:].strip()
            if data == "[DONE]":
                return
            yield json.loads(data)


def body_for(messages: list[dict], temperature: float, max_tokens: int = ANSWER_TOKENS) -> dict:
    return {"messages": messages, "stream": True, "temperature": temperature, "max_tokens": max_tokens,
            "cache_prompt": True, "timings_per_token": False}


def one_talk(url: str, body: dict, chunks=stream) -> dict[str, Any]:
    """One Talk on one server: times from the request, the reply, llama-server's timings."""
    started = time.perf_counter()
    first_token = handed = None
    text, timings = "", {}
    segments = SegmentStream(split_first=True)  # as shipped: her first sentence goes to her voice (first-word, D-226)
    for chunk in chunks(url, body):
        if chunk.get("timings"):
            timings = chunk["timings"]
        for choice in chunk.get("choices") or []:
            piece = (choice.get("delta") or {}).get("content") or ""
            if piece:
                now = time.perf_counter() - started
                first_token = now if first_token is None else first_token
                text += piece
                if handed is None and segments.feed(piece):
                    handed = now
    written = time.perf_counter() - started
    if handed is None and segments.finish():
        handed = written
    drafted, accepted = timings.get("draft_n"), timings.get("draft_n_accepted")
    return {"first_token_s": _r(first_token), "handed_s": _r(handed), "written_s": _r(written), "reply": text,
            "tokens": timings.get("predicted_n"), "tokens_per_s": _r(timings.get("predicted_per_second")),
            "prompt_tokens": timings.get("prompt_n"), "prompt_ms": _r(timings.get("prompt_ms")),
            "draft_n": drafted, "draft_accepted": accepted,
            "acceptance": _r(accepted / drafted) if drafted and accepted is not None else None}


def run(urls: dict[str, str], mind: OllamaMind, clock: list, rounds: int, talk=one_talk) -> list[dict[str, Any]]:
    """`rounds` rounds of HISTORY_TALKS; each Talk goes to both servers, the order flipped every Talk. Each server
    keeps its own conversation (what it said), as her brain would."""
    histories: dict[str, list[tuple[str, str]]] = {name: [] for name in urls}
    rows = []
    for r in range(rounds):
        for name in urls:
            histories[name] = []
        base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r)
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = base + timedelta(minutes=i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            order = list(urls) if (i + r) % 2 == 0 else list(reversed(list(urls)))
            for name in order:
                messages = mind.messages(histories[name], text, context)
                row = talk(urls[name], body_for(messages, float(mind.temperature)))
                histories[name].append((mind.user_content(text, context), row["reply"] or '[casual_neutral]"Mm."'))
                rows.append({"round": r + 1, "talk": i + 1, "server": name, **row})
    return rows


def warm(urls: dict[str, str], mind: OllamaMind, talk=one_talk) -> None:
    """Each server reads her persona once (its prompt cache), as her brain's warm-up does with Ollama."""
    for url in urls.values():
        talk(url, body_for(mind.messages([], "Hi.", "[Context: at home]"), float(mind.temperature), max_tokens=1))


def _r(v: Optional[float]) -> Optional[float]:
    return None if v is None else round(float(v), 3)


def _med(rows: list[dict[str, Any]], key: str) -> Optional[float]:
    got = [r[key] for r in rows if r.get(key) is not None]
    return round(statistics.median(got), 3) if got else None


def judge(rows: list[dict[str, Any]]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    for name in SERVERS:
        mine = [r for r in rows if r["server"] == name]
        out[name] = {"talks": len(mine), **{k: _med(mine, k) for k in ("first_token_s", "handed_s", "written_s",
                                                                       "tokens_per_s", "tokens", "prompt_tokens", "acceptance")}}
    plain, draft = out["plain"], out["draft"]
    out["handed_lower"] = (None if not plain["handed_s"] or draft["handed_s"] is None
                           else round(1 - draft["handed_s"] / plain["handed_s"], 3))
    out["speedup"] = (None if not plain["tokens_per_s"] or draft["tokens_per_s"] is None
                      else round(draft["tokens_per_s"] / plain["tokens_per_s"], 3))
    out["bar"] = None if out["handed_lower"] is None else out["handed_lower"] >= BAR
    return out


def report(out: dict[str, Any]) -> str:
    j = out["judged"]

    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    lines = [f"### Speculative decoding: {out['main']} with and without the draft {out['draft_model']} ({out['label'] or 'one pass'})",
             "", "| server | Talks | first token (s) | first segment handed (s) | written (s) | tokens/s | reply tokens | "
             "prompt tokens read | draft accepted |", "|---|---|---|---|---|---|---|---|---|"]
    for name in SERVERS:
        s = j[name]
        lines.append(f"| {name} | {s['talks']} | {n(s['first_token_s'])} | {n(s['handed_s'])} | {n(s['written_s'])} | "
                     f"{n(s['tokens_per_s'])} | {n(s['tokens'])} | {n(s['prompt_tokens'])} | {n(s['acceptance'])} |")
    verdict = {True: "met", False: "missed", None: "not measured"}[j["bar"]]
    lines += ["", f"Medians. First segment handed {n(j['handed_lower'])} lower with the draft (bar {BAR}: {verdict}); "
              f"writing speed x{n(j['speedup'])}. Not measured: her ears and voice, the user's Mac."]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="draft_check")
    parser.add_argument("--plain", required=True, help="llama-server without a draft model")
    parser.add_argument("--draft", required=True, help="llama-server with the draft model")
    parser.add_argument("--main", default="gemma-3-4b-it Q4_K_M")
    parser.add_argument("--draft-model", default="")
    parser.add_argument("--rounds", type=int, default=4)
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama("http://127.0.0.1:1"), "unused", Persona(user_name="Sam", city="Larkhaven"),
                      num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    urls = {"plain": args.plain, "draft": args.draft}
    warm(urls, mind)
    rows = run(urls, mind, clock, args.rounds)
    out = {"main": args.main, "draft_model": args.draft_model, "label": args.label, "rows": rows, "judged": judge(rows)}
    text = report(out)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        Path(args.json).write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
