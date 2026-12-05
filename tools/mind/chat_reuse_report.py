"""The cross-turn KV reuse report: MindBench chat's two JSON files (without, then with reuse) as a per-turn table and
the lead's three bars. Proxy numbers (a GitHub macOS runner's CPU), not the phone.

    python3 tools/mind/chat_reuse_report.py chat-reuse0.json chat-reuse1.json

Bars: with reuse, turn 12's first token at most 1.5x turn 2's; greedy replies identical (each reply's hash); peak RSS
with reuse within 10% of without. A missing file (a mode stopped at its limit) is said, and its bars are not measured.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path


def load(path: str) -> dict | None:
    p = Path(path)
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def report(off: dict | None, on: dict | None) -> list[str]:
    out = ["proxy: a GitHub macOS runner's CPU, 2 threads; not the phone"]
    for name, d in (("without reuse", off), ("with reuse", on)):
        if d is None:
            out.append(f"{name}: no result (stopped at its limit or an error); not measured")
            continue
        out.append(f"{name}: n_ctx {d['n_ctx']}, KV buffers {d['budget']['kv']} bytes, KV held at the end "
                   f"{d['kv_held_bytes_at_end']} bytes, peak RSS {d['peak_rss_bytes']} bytes, load {d['load_s']} s, "
                   f"replies re-tokenizing differently {d['retokenize_mismatches']} of {len(d['turns'])}")
    out.append("")
    out.append("| turn | window | without: read | first token ms | prefill tok/s | with: use | kept | read | first token ms | prefill tok/s | same reply |")
    out.append("|---|---|---|---|---|---|---|---|---|---|---|")
    rows_off = {t["turn"]: t for t in (off or {}).get("turns", [])}
    rows_on = {t["turn"]: t for t in (on or {}).get("turns", [])}
    for n in sorted(set(rows_off) | set(rows_on)):
        a, b = rows_off.get(n), rows_on.get(n)
        same = "-" if a is None or b is None else ("yes" if a["reply_hash"] == b["reply_hash"] else "no")
        # A turn that builds her prefix times only the tokens after it as prefill: its rate would mislead, so "-".
        cell = lambda r, k: "-" if r is None or (k == "prefill_tps" and r["use"] == "built") else r[k]  # noqa: E731
        out.append(f"| {n} | {cell(a or b, 'window_turns')} | {cell(a, 'read_tokens')} | {cell(a, 'first_token_ms')} | "
                   f"{cell(a, 'prefill_tps')} | {cell(b, 'use')} | {cell(b, 'kept_tokens')} | {cell(b, 'read_tokens')} | "
                   f"{cell(b, 'first_token_ms')} | {cell(b, 'prefill_tps')} | {same} |")
    out.append("")
    out.extend(bars(off, on))
    return out


def bars(off: dict | None, on: dict | None) -> list[str]:
    out = []
    rows_on = {t["turn"]: t for t in (on or {}).get("turns", [])}
    if 2 in rows_on and 12 in rows_on:
        t2, t12 = rows_on[2]["first_token_ms"], rows_on[12]["first_token_ms"]
        ratio = t12 / t2 if t2 else float("inf")
        out.append(f"bar first token: turn 12 {t12:.0f} ms / turn 2 {t2:.0f} ms = {ratio:.2f}x (bar 1.5x): "
                   f"{'met' if ratio <= 1.5 else 'NOT met'}")
    else:
        out.append("bar first token: not measured (turn 2 or 12 missing with reuse)")
    if off and on and len(off["turns"]) == len(on["turns"]):
        differ = [a["turn"] for a, b in zip(off["turns"], on["turns"]) if a["reply_hash"] != b["reply_hash"]]
        out.append(f"bar greedy identical: {'met' if not differ else 'NOT met, turns ' + ', '.join(map(str, differ))}")
    else:
        out.append("bar greedy identical: not measured (a mode did not finish)")
    if off and on:
        ratio = on["peak_rss_bytes"] / off["peak_rss_bytes"]
        out.append(f"bar peak RSS: {on['peak_rss_bytes']} / {off['peak_rss_bytes']} bytes = {ratio:.3f}x (bar 1.10x): "
                   f"{'met' if ratio <= 1.10 else 'NOT met'}")
    else:
        out.append("bar peak RSS: not measured (a mode did not finish)")
    return out


if __name__ == "__main__":
    print("\n".join(report(load(sys.argv[1]), load(sys.argv[2]))))
