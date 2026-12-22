#!/usr/bin/env python3
"""crash-storm: this Mac's own speed on the small mind, with no app around it, printed beside the bar's turn times so a
slow Mac and a slow app can be told apart (the lead, 2026-12-22).

    storm_machine.py --bench LLAMA_BENCH --model FILE --threads 4 --when before

llama-bench of the llama.cpp release the app pins, CPU only and with the app's own thread count (MindGovernor's 4),
after a prompt of her persona's size. Prints one line:
    STORM-MACHINE when=before threads=4 prompt-tps=310.5 reply-tps=22.1
or STORM-NOT-MEASURED machine: why (exit 0: the bar then says the Mac's speed is not known).
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys

DEPTH, PROMPT, REPLY = 2219, 250, 64  # tokens: her persona prefix, a new message with its context, a reply


def speeds(text: str) -> tuple[float, float]:
    """(prompt, reply) tokens a second from llama-bench's JSON."""
    rows = json.loads(text)
    prompt = next(float(r["avg_ts"]) for r in rows if r["n_prompt"] and not r["n_gen"])
    reply = next(float(r["avg_ts"]) for r in rows if r["n_gen"] and not r["n_prompt"])
    if prompt <= 0 or reply <= 0:
        raise ValueError("a speed of 0")
    return prompt, reply


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bench", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--when", default="before")
    a = ap.parse_args(argv)
    try:
        done = subprocess.run([a.bench, "-m", a.model, "-t", str(a.threads), "-ngl", "0", "-dev", "none", "-p", str(PROMPT),
                               "-n", str(REPLY), "-d", str(DEPTH), "-r", "2", "-o", "json"],
                              capture_output=True, text=True, timeout=300, check=True)
        prompt, reply = speeds(done.stdout)
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, StopIteration) as error:
        print(f"STORM-NOT-MEASURED machine: llama-bench gave no speed ({type(error).__name__})")
        return 0
    print(f"STORM-MACHINE when={a.when} threads={a.threads} prompt-tps={prompt:.1f} reply-tps={reply:.1f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
