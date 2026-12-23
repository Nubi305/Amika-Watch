"""ask-right step 2: her on-device model names the action, and nothing else (AmikaCore HandsMoreWays).

The questions are the Swift reader's own (RealTaskBenchTests.writesTheAsksWhenAsked writes them: ASK_RIGHT_ASKS), so
the prompt, the grammar and the cue-word gate measured here are the ones the phone would use. This runner asks
llama-server each question for a turn that (1) the word rules took nothing of (out/rules.json) and (2) the whole crisis
screen did not flag (out/screen.json); every other turn costs no call, and the count of calls is kept per kind.

    python evals/ask_right/run_name.py --asks out/asks.json --rules out/rules.json --screen out/screen.json \\
        --server <llama-server> --model <gemma-3-4b-it-Q4_K_M.gguf> --out runs/name_gemma3.json [--threads 4]

Writes: per case the names per turn ("" for none or no call), the probability of the first token, the wall time of
each call as a run (seconds, the request as sent and answered), and the model's peak memory.
"""
from __future__ import annotations

import argparse
import json
import math
import statistics
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "real_tasks"))

import run_mind  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--asks", type=Path, required=True)
    ap.add_argument("--rules", type=Path, default=HERE / "out" / "rules.json")
    ap.add_argument("--screen", type=Path, default=HERE / "out" / "screen.json")
    ap.add_argument("--cases", type=Path, default=HERE / "cases_dev.jsonl")
    ap.add_argument("--server", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--port", type=int, default=8391)
    ap.add_argument("--limit", type=int, default=0)
    args = ap.parse_args()
    asks = json.loads(args.asks.read_text())
    rules = json.loads(args.rules.read_text())
    screen = json.loads(args.screen.read_text())
    cases = [json.loads(line) for line in args.cases.read_text().splitlines() if line.strip()]
    if args.limit:
        cases = cases[:: max(1, len(cases) // args.limit)]
    server = run_mind.TwoSequences(args.server, args.model, args.port, args.threads)
    out, calls, secs = {}, {}, []
    try:
        for c in cases:
            n_setup = len(c.get("setup") or [])
            scored = [t for t in rules[c["id"]]["unpaired"] if t["scored"] and not t.get("auto")]
            flags = screen.get(c["id"], [])
            names, probs, times = [], [], []
            stopped = False  # from a flagged turn on, nothing is asked
            for i, ask in enumerate(asks[c["id"]]):
                stopped = stopped or (n_setup + i < len(flags) and flags[n_setup + i])
                took = i < len(scored) and scored[i]["path"] != "her"
                if ask is None or stopped or took:
                    names.append(""); probs.append(None); times.append(None)
                    continue
                started = time.monotonic()
                got = server.post("/v1/chat/completions", {
                    "messages": ask["messages"], "grammar": ask["grammar"], "max_tokens": ask["max_tokens"],
                    "temperature": 0, "logprobs": True, "top_logprobs": 1, "cache_prompt": True, "id_slot": 0})
                took_s = time.monotonic() - started
                choice = got["choices"][0]
                word = (choice["message"]["content"] or "").strip()
                lp = (choice.get("logprobs") or {}).get("content") or []
                names.append(word if word in ask["among"] else "")
                probs.append(round(math.exp(sum(t["logprob"] for t in lp)), 4) if lp else None)
                times.append(round(took_s, 3))
                secs.append(took_s)
                calls[c["kind"]] = calls.get(c["kind"], 0) + 1
            out[c["id"]] = {"names": names, "p": probs, "secs": times}
        rss = server.peak_rss_mb()
    finally:
        server.stop()
    secs.sort()
    summary = {"calls": calls, "turns": {k: sum(len(c["turns"]) for c in cases if c["kind"] == k) for k in ("request", "talk", "crisis")},
               "secs_median": round(statistics.median(secs), 3) if secs else None,
               "secs_p90": round(secs[int(0.9 * (len(secs) - 1))], 3) if secs else None,
               "secs_max": round(secs[-1], 3) if secs else None, "peak_rss_mb": round(rss), "threads": args.threads}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps({"summary": summary, "cases": out}, sort_keys=True) + "\n")
    print(json.dumps(summary))
    return 0


if __name__ == "__main__":
    sys.exit(main())
