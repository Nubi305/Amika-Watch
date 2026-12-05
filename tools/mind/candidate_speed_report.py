"""Her mind's candidates on the phone's engine, speed on the macOS proxy (docs/briefs/mind-next.md).

Each file is MindBench chat's JSON for one GGUF (a made-up 14-turn chat as BrainSession lays it out, greedy, 32
tokens, 2 threads, CPU): the first is the base (gemma-3-4b-it Q4_K_M), the others are set against it.

    python3 tools/mind/candidate_speed_report.py gemma3=chat-gemma3.json gemma4-e2b=chat-e2b.json ...

Per file: first token, median over turns 2-14 (turn 1 builds her prefix); decode tok/s, median over turns; peak RSS;
load. "No worse" (mind-next's bar): first token median at most 5% above the base's, decode median at least 95% of the
base's (5%: a GitHub runner's CPU drifts between processes, F-mind run 47528450478). A proxy: not the phone.
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

TOLERANCE = 0.05


def summary(d: dict) -> dict:
    turns = d["turns"]
    later = [t["first_token_ms"] for t in turns if t["turn"] >= 2]
    decode = [t["decode_tps"] for t in turns if t["generated"] > 1 and t["decode_tps"] > 0]
    return {
        "first_token_ms": statistics.median(later) if later else None,
        "decode_tps": statistics.median(decode) if decode else None,
        "peak_rss_bytes": d.get("peak_rss_bytes"),
        "load_s": d.get("load_s"),
        "turns": len(turns),
    }


def no_worse(base: dict, s: dict) -> bool | None:
    if None in (base["first_token_ms"], base["decode_tps"], s["first_token_ms"], s["decode_tps"]):
        return None
    return s["first_token_ms"] <= base["first_token_ms"] * (1 + TOLERANCE) and s["decode_tps"] >= base["decode_tps"] * (1 - TOLERANCE)


def report(entries: list[tuple[str, dict | None]]) -> list[str]:
    out = ["proxy: a GitHub macOS runner's CPU (arm64), 2 threads, MindLlamaEngine b13004; not the phone", "",
           "| GGUF | first token ms (median, turns 2-14) | decode tok/s (median) | peak RSS MB | load s | vs base: first token | decode | no worse |",
           "|---|---|---|---|---|---|---|---|"]
    base = None
    for name, d in entries:
        if d is None:
            out.append(f"| {name} | not measured (no result: stopped at its limit or an error) | | | | | | |")
            continue
        s = summary(d)
        if base is None:
            base = s
        ft = f"{s['first_token_ms'] / base['first_token_ms']:.2f}x" if s["first_token_ms"] and base["first_token_ms"] else "-"
        dc = f"{s['decode_tps'] / base['decode_tps']:.2f}x" if s["decode_tps"] and base["decode_tps"] else "-"
        verdict = "base" if s is base else {True: "yes", False: "NO", None: "not measured"}[no_worse(base, s)]
        rss = f"{s['peak_rss_bytes'] / 1e6:.0f}" if s["peak_rss_bytes"] else "-"
        out.append(f"| {name} | {s['first_token_ms']} | {s['decode_tps']} | {rss} | {s['load_s']} | {ft} | {dc} | {verdict} |")
    return out


def main(argv: list[str]) -> int:
    entries = []
    for arg in argv:
        name, _, path = arg.partition("=")
        p = Path(path)
        entries.append((name, json.loads(p.read_text(encoding="utf-8")) if p.exists() else None))
    print("\n".join(report(entries)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
