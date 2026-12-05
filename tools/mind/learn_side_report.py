"""The learn call beside her conversation: MindBench chat's JSON files as per-turn tables and the lead's bars.

    python3 tools/mind/learn_side_report.py today.json side.json side-learn.json [side-ctx-learn.json]

today: reuse on, no side sequence, no learn call (today's engine with reuse). side: reuse on, side sequence, no learn
call (the read-tokens baseline). side-learn: reuse on, side sequence, a learn call after each turn but the last.
Bars: her next turn's read tokens with learn calls equal side's on every turn; peak RSS of side-learn within 5% of
today's. side-ctx-learn (optional): the learn call in a small context of its own (--side-ctx N) instead of a
second sequence, her context left with one; the same bars against side and today, and its replies against side's.
The ratio is printed to 4 places: 1.0504x is over 1.05x and is not shown as 1.050x. Proxy numbers (a GitHub macOS
runner's CPU), not the phone. A missing file is said; its bars are not measured.
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path


def load(path: str) -> dict | None:
    p = Path(path)
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def report(today: dict | None, side: dict | None, learn: dict | None, sized: dict | None = None,
           sized_given: bool = False) -> list[str]:
    out = ["proxy: a GitHub macOS runner's CPU, 2 threads; not the phone"]
    runs = [("today (reuse, no side sequence)", today), ("side sequence, no learn call", side),
            ("side sequence, learn call after each turn", learn)]
    if sized_given or sized is not None:
        runs.append((f"side context {sized.get('side_ctx', '?') if sized else '?'}, learn call after each turn", sized))
    for name, d in runs:
        if d is None:
            out.append(f"{name}: no result (stopped at its limit or an error); not measured")
            continue
        out.append(f"{name}: n_ctx {d['n_ctx']}, KV buffers {d['budget']['kv']} bytes, peak RSS {d['peak_rss_bytes']} bytes")
    out.append("")
    out.append("| turn | side: read | side: first token ms | learn: use | learn: read | learn: first token ms | learn call ms | learn call read | in side seq | same reply |")
    out.append("|---|---|---|---|---|---|---|---|---|---|")
    a = {t["turn"]: t for t in (side or {}).get("turns", [])}
    b = {t["turn"]: t for t in (learn or {}).get("turns", [])}
    for n in sorted(set(a) | set(b)):
        x, y = a.get(n), b.get(n)
        cell = lambda r, k: "-" if r is None or k not in r else r[k]  # noqa: E731
        same = "-" if x is None or y is None else ("yes" if x["reply_hash"] == y["reply_hash"] else "no")
        out.append(f"| {n} | {cell(x, 'read_tokens')} | {cell(x, 'first_token_ms')} | {cell(y, 'use')} | "
                   f"{cell(y, 'read_tokens')} | {cell(y, 'first_token_ms')} | {cell(y, 'learn_ms')} | {cell(y, 'learn_read')} | "
                   f"{cell(y, 'learn_side')} | {same} |")
    out.append("")
    out.extend(bars(today, side, learn))
    if sized_given or sized is not None:
        out.append("")
        out.append("side context: the learn call in a context of its own")
        out.append("| turn | read | first token ms | learn call ms | learn call read | in side context | same reply as side |")
        out.append("|---|---|---|---|---|---|---|")
        for y in (sized or {}).get("turns", []):
            x = a.get(y["turn"])
            same = "-" if x is None else ("yes" if x["reply_hash"] == y["reply_hash"] else "no")
            out.append(f"| {y['turn']} | {y['read_tokens']} | {y['first_token_ms']} | {y.get('learn_ms', '-')} | "
                       f"{y.get('learn_read', '-')} | {y.get('learn_side', '-')} | {same} |")
        out.extend("side context: " + line for line in bars(today, side, sized))
        if side and sized:
            differ = [y["turn"] for x, y in zip(side["turns"], sized["turns"]) if x["reply_hash"] != y["reply_hash"]]
            out.append("side context: every reply the same as side's: "
                       + ("yes" if not differ and len(side["turns"]) == len(sized["turns"]) else
                          "NO, turns " + ", ".join(map(str, differ))))
    return out


def bars(today: dict | None, side: dict | None, learn: dict | None) -> list[str]:
    out = []
    if side and learn and len(side["turns"]) == len(learn["turns"]):
        differ = [x["turn"] for x, y in zip(side["turns"], learn["turns"]) if x["read_tokens"] != y["read_tokens"]]
        out.append("bar read tokens after a learn call equal no learn call: "
                   + ("met" if not differ else "NOT met, turns " + ", ".join(map(str, differ))))
        firsts = lambda d: [t["first_token_ms"] for t in d["turns"][1:]]  # noqa: E731
        if firsts(side) and firsts(learn):
            out.append(f"first token, median of turns 2 on: no learn call {statistics.median(firsts(side)):.0f} ms, "
                       f"after a learn call {statistics.median(firsts(learn)):.0f} ms")
        learns = [t["learn_ms"] for t in learn["turns"] if "learn_ms" in t]
        if learns:
            out.append(f"learn call: median {statistics.median(learns):.0f} ms over {len(learns)} calls, "
                       f"in the side sequence {sum(1 for t in learn['turns'] if t.get('learn_side'))} of {len(learns)}")
    else:
        out.append("bar read tokens after a learn call equal no learn call: not measured (a run did not finish)")
    if today and learn:
        ratio = learn["peak_rss_bytes"] / today["peak_rss_bytes"]
        out.append(f"bar peak RSS: {learn['peak_rss_bytes']} / {today['peak_rss_bytes']} bytes = {ratio:.4f}x (bar 1.05x): "
                   f"{'met' if ratio <= 1.05 else 'NOT met'}")
    else:
        out.append("bar peak RSS: not measured (a run did not finish)")
    return out


if __name__ == "__main__":
    sized_path = sys.argv[4] if len(sys.argv) > 4 else None
    print("\n".join(report(load(sys.argv[1]), load(sys.argv[2]), load(sys.argv[3]),
                            load(sized_path) if sized_path else None, sized_given=sized_path is not None)))
