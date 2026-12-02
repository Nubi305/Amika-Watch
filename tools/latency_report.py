"""Latency lab report and CI gate (docs/PERF.md).

    python tools/latency_report.py lab.json [more.json ...]            # markdown tables
    python tools/latency_report.py ci.json --check perf/budget.json    # exit 1 on a regression past the budget

Input: the JSON AmikaSim writes. Every table carries the link model and the fake services' assumed delays, and
the words "simulated, not measured on devices": no number here comes from a real Watch, iPhone or OpenAmika.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

HOPS = [
    ("uplinkTailMs", "Watch->iPhone tail"),
    ("lanUpMs", "LAN up"),
    ("sttMs", "STT"),
    ("brainMs", "brain"),
    ("ttsMs", "TTS"),
    ("bridgeOtherMs", "Bridge+HTTP"),
    ("lanDownMs", "LAN down"),
    ("downlinkMs", "iPhone->Watch to 1st sample"),
]


def percentile(values: list[float], pct: float) -> float:
    """Nearest-rank percentile; nan for no values."""
    if not values:
        return math.nan
    ordered = sorted(values)
    rank = max(1, math.ceil(pct / 100 * len(ordered)))
    return ordered[rank - 1]


def fmt(ms: float) -> str:
    return "-" if math.isnan(ms) else f"{ms:,.0f}"


def by_length(result: dict) -> dict[float, list[dict]]:
    groups: dict[float, list[dict]] = {}
    for run in result["runs"]:
        groups.setdefault(float(run["utteranceS"]), []).append(run)
    return dict(sorted(groups.items()))


def summarize(result: dict) -> dict[float, dict]:
    out = {}
    for length, runs in by_length(result).items():
        totals = [r["totalMs"] for r in runs if r.get("totalMs") is not None]
        hops = {key: percentile([r[key] for r in runs if r.get(key) is not None], 50) for key, _ in HOPS}
        out[length] = {"n": len(runs), "hangs": len(runs) - len(totals), "p50": percentile(totals, 50),
                       "p95": percentile(totals, 95), "max": max(totals) if totals else math.nan, "hops": hops,
                       "retransmits": sum(r.get("upRetransmits", 0) + r.get("downRetransmits", 0) for r in runs),
                       "stalls": sum(r.get("stalls", 0) for r in runs),
                       # Played but never reached her last chunk: "Speaking..." until Stop (review B2).
                       "unfinished": sum(1 for r in runs if r.get("totalMs") is not None and r.get("replyFinished") is False),
                       # One utterance sent to the Bridge more than once (review B1).
                       "doubled": sum(1 for r in runs if (r.get("bridgeCalls") or 0) > 1),
                       # Chunks of her voice skipped as lost, and those of them that had come in time (re-review B1).
                       "skipped": sum(r.get("voiceSkipped") or 0 for r in runs),
                       "skipped_in_time": sum(r.get("skippedInTime") or 0 for r in runs)}
    return out


def watch_line(policy: dict) -> str:
    """Which Watch the lab simulated (review non-blocking 5)."""
    skip = policy.get("watchGapSkip")
    tick = policy.get("watchTickSeconds")
    when = " once her queued voice ran out" if policy.get("watchSkipsWhenDry") else " from when it shows"
    parts = [f"skips a voice gap after {skip} s{when}" if skip else "never skips a voice gap",
             f"runs on a {tick} s timer" if tick else "acts only when a chunk arrives",
             "reads audio_total_chunks and asks for every missing chunk, a lost final too" if policy.get("watchKnowsTotal")
             else "asks only for the lowest hole"]
    return ", ".join(parts)


def report(result: dict, title: str) -> str:
    meta = result["meta"]
    policy = meta["policy"]
    lines = [f"### {title}", "",
             f"*{meta['note']}.* Endpoint `{meta['endpoint']}`, profile `{meta['profile']['name']}`, seed {meta['seed']}.",
             f"- Link model (assumed): {meta['profileSummary']}",
             f"- Fake OpenAmika delays (assumed): {meta['assumedDelays']}",
             f"- iPhone relay: re-check every {policy.get('phoneTickSeconds') or 'chunk arrival only'}"
             f"{' s' if policy.get('phoneTickSeconds') else ''}, resends her voice on `chunk_missing`: "
             f"{'yes' if policy['phoneRetransmitsReply'] else 'no'}, asks for an upload gap "
             + (f"once it is {policy['gapRequestAfter']} s old" if policy.get("gapRequestAfter") else "after 2 s with no chunk (spec 22.3)")
             + (", drops chunks for a finished turn" if policy.get("phoneRemembersFinished") else ""),
             f"- Watch: {watch_line(policy)}",
             "",
             "Stop speaking -> first audio sample on the Watch, in ms:", "",
             "| utterance | runs | never played | never finished | sent twice | p50 | p95 | max | "
             + " | ".join(name + " p50" for _, name in HOPS) + " | voice skipped (chunks) | cut in time |",
             "|---" * (10 + len(HOPS)) + "|"]
    for length, s in summarize(result).items():
        lines.append(f"| {length:g} s | {s['n']} | {s['hangs']} | {s['unfinished']} | {s['doubled']} | "
                     f"{fmt(s['p50'])} | {fmt(s['p95'])} | {fmt(s['max'])} | "
                     + " | ".join(fmt(s["hops"][key]) for key, _ in HOPS) + f" | {s['skipped']} | {s['skipped_in_time']} |")
    return "\n".join(lines) + "\n"


def check(result: dict, budget: dict) -> list[str]:
    """Problems with this run against the budget; empty = pass."""
    name = result["meta"]["profile"]["name"]
    entry = budget["profiles"].get(name)
    if entry is None:
        return [f"no budget for profile {name}"]
    pct, extra = budget["tolerance_pct"], budget["tolerance_ms"]
    problems = []
    summary = summarize(result)
    for length_key, limit in entry["p50_ms"].items():
        s = summary.get(float(length_key))
        if s is None:
            problems.append(f"{name}: no runs for {length_key} s")
            continue
        allowed = limit * (1 + pct / 100) + extra
        if math.isnan(s["p50"]) or s["p50"] > allowed:
            problems.append(f"{name} {length_key} s: p50 {fmt(s['p50'])} ms > {allowed:,.0f} ms "
                            f"(budget {limit:,.0f} + {pct}% + {extra} ms)")
    never = sum(s["hangs"] for s in summary.values())
    unfinished = sum(s["unfinished"] for s in summary.values())
    hangs = never + unfinished  # a reply that never finishes is a hang too (review B2)
    if hangs > entry.get("max_hangs", 0):
        problems.append(f"{name}: {hangs} hangs: {never} never played, {unfinished} never finished "
                        f"(allowed {entry.get('max_hangs', 0)})")
    doubled = sum(s["doubled"] for s in summary.values())
    if doubled:
        problems.append(f"{name}: {doubled} utterances sent to the Bridge twice (review B1)")
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("results", nargs="+")
    parser.add_argument("--check", help="budget JSON; exit 1 if any result is past it")
    args = parser.parse_args(argv)
    results = [(path, json.loads(Path(path).read_text(encoding="utf-8"))) for path in args.results]
    for path, result in results:
        print(report(result, Path(path).stem))
    if not args.check:
        return 0
    budget = json.loads(Path(args.check).read_text(encoding="utf-8"))
    problems = [p for _, result in results for p in check(result, budget)]
    print(f"Budget: p50 may exceed the stored value by {budget['tolerance_pct']}% + {budget['tolerance_ms']} ms.")
    for problem in problems:
        print("REGRESSION:", problem)
    print("PASS" if not problems else "FAIL")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
