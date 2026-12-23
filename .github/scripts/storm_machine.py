#!/usr/bin/env python3
"""crash-storm: this Mac's own speed on the small mind, with no app around it, printed beside the bar's turn times so a
slow Mac and a slow app can be told apart (the lead, 2026-12-22).

    storm_machine.py --bench LLAMA_BENCH --model FILE --when before

llama-bench of the llama.cpp release the app pins, CPU only and with the app's own thread count (MindPolicy.threads:
4, but one core left free, so 2 on GitHub's 3-core Mac; 4 there gave no speed in 300 s, run 51017382830), with 512 tokens before it: about 1,300 tokens in
all, under a minute at the slowest reading speed seen (with 2,219 before it, it did not end in 300 s). Prints one line:
    STORM-MACHINE when=before threads=2 prompt-tps=310.5 reply-tps=22.1
or STORM-NOT-MEASURED machine: why (exit 0: the bar then says the Mac's speed is not known).

Without --threads that is the count her mind runs with here, and the bar judges her turns beside this first line. A second
line says so with the cores (measured again only when --threads asked for another count; it is still the macOS build, not
the simulator's, with no app beside it): the one to hold her `STAGE wrote ... tps=` lines against:
    STORM-MACHINE-APP when=before threads=2 cores=3 prompt-tps=160.2 reply-tps=24.0
or STORM-NOT-MEASURED machine at the app's threads: why.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys

DEPTH, PROMPT, REPLY = 512, 250, 64  # tokens already read, a new message with its context, a reply: the same every time


def app_threads(cores: int | None) -> int:
    """MindPolicy.threads on a cool phone: 4, with one core left to the screen."""
    return max(1, min((cores or 5) - 1, 4))


def speeds(text: str) -> tuple[float, float]:
    """(prompt, reply) tokens a second from llama-bench's JSON."""
    rows = json.loads(text)
    prompt = next(float(r["avg_ts"]) for r in rows if r["n_prompt"] and not r["n_gen"])
    reply = next(float(r["avg_ts"]) for r in rows if r["n_gen"] and not r["n_prompt"])
    if prompt <= 0 or reply <= 0:
        raise ValueError("a speed of 0")
    return prompt, reply


def bench(a: argparse.Namespace, threads: int) -> tuple[float, float]:
    done = subprocess.run([a.bench, "-m", a.model, "-t", str(threads), "-ngl", "0", "-dev", "none", "-p", str(PROMPT),
                           "-n", str(REPLY), "-d", str(DEPTH), "-r", "1", "-o", "json"],
                          capture_output=True, text=True, timeout=600, check=True)
    return speeds(done.stdout)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bench", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--threads", type=int, help="her mind's own count when not given")
    ap.add_argument("--when", default="before")
    ap.add_argument("--cores", type=int, default=os.cpu_count() or 0, help="this machine's cores (tests give one)")
    a = ap.parse_args(argv)
    a.threads = a.threads or app_threads(a.cores)
    failed = (OSError, subprocess.SubprocessError, ValueError, KeyError, StopIteration)
    try:
        prompt, reply = bench(a, a.threads)
    except failed as error:
        print(f"STORM-NOT-MEASURED machine: llama-bench gave no speed ({type(error).__name__})")
        return 0
    print(f"STORM-MACHINE when={a.when} threads={a.threads} prompt-tps={prompt:.1f} reply-tps={reply:.1f}")
    if a.cores < 1:
        print("STORM-NOT-MEASURED machine at the app's threads: this machine's core count is not known")
        return 0
    mine = app_threads(a.cores)
    try:
        prompt, reply = (prompt, reply) if mine == a.threads else bench(a, mine)
    except failed as error:
        print(f"STORM-NOT-MEASURED machine at the app's threads: llama-bench gave no speed ({type(error).__name__})")
        return 0
    print(f"STORM-MACHINE-APP when={a.when} threads={mine} cores={a.cores} prompt-tps={prompt:.1f} reply-tps={reply:.1f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
