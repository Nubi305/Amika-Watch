"""phone-meaning round 2, item 1: does a meaning fill cost her first sound? (Linux harness; the phone: not measured.)

Her turn: the phone's pinned mind (PhoneModels/phone_models.json "mind", gemma-3-4b-it Q4_K_M, SHA-256 checked) run by
llama.cpp (llama-cpp-python) on this machine's cores, one made-up message a turn. Timed: his message handed over to
her first sentence written (the text her voice would start on; her voice itself is not run here, so "first sound" is
her first sentence written, plus a voice time not measured here, the same in every way) and to her first token.

Three ways, in alternating blocks (each block runs all three, the order turning each block):
  alone     no meaning work.
  gated     a fill runs in a thread beside her the whole time, as MeaningNear.fill does: one window at a time, and
            only while no turn is marked (ScreenFirstGate.turn); a window running when the turn starts finishes (the
            Swift encoder gives way at its next layer, finer than this harness's window).
  ungated   the same fill, never giving way (what the gate prevents).
The fill reads the recovered encoder (bridge/meaning_model.MeaningModel.recovered: the screen's file + the meaning
factors) on made-up rows, numpy on one thread (OPENBLAS_NUM_THREADS=1, as the Swift encoder runs on Linux).
Bar (the lead): gated no worse than alone by 5% at p50.

    OPENBLAS_NUM_THREADS=1 python tools/meaning_fill_turn.py --mind GGUF --screen SCREEN.bin --factors F.bin
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import statistics
import sys
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from bridge.meaning_model import MeaningModel  # noqa: E402

MIND_SHA256 = "882e8d2db44d"  # the first 12 of phone_models.json's mind file
MESSAGES = ["I had the worst commute today, the train just sat outside the station.",
            "Guess what, my sister finally booked her flight to come visit.",
            "Can you remind me what I said about the dentist last week?",
            "I'm thinking of making soup tonight, any ideas?",
            "Work was fine. Bit tired. The new manager talks a lot.",
            "My knee is sore again after running this morning.",
            "We watched that film you mentioned, it was a bit slow.",
            "I can't decide whether to repaint the hallway green or grey."]
SENTENCE_END = re.compile(r"[.!?](?:\s|$)")


def made_up_rows(n: int) -> list[str]:
    parts = ["my sister", "the dentist", "our dog", "work", "the gym", "my knee", "the garden", "rent", "the car"]
    acts = ["is on Tuesdays", "costs too much", "starts at half eight", "was moved to Friday", "needs a new filter",
            "is near the station", "went well", "gets cancelled a lot"]
    return [f"{parts[i % len(parts)]} {acts[(i // len(parts)) % len(acts)]} (note {i})" for i in range(n)]


class Fill(threading.Thread):
    def __init__(self, model: MeaningModel, rows: list[str], gated: bool, turn: threading.Event):
        super().__init__(daemon=True)
        self.model, self.rows, self.gated, self.turn = model, rows, gated, turn
        self.stop = threading.Event()
        self.windows = 0

    def run(self) -> None:
        i = 0
        while not self.stop.is_set():
            if self.gated and self.turn.is_set():
                time.sleep(0.002)
                continue
            for ids in self.model.windows(self.rows[i % len(self.rows)]):
                self.model.encoder([ids])
                self.windows += 1
            i += 1


def one_turn(llm, message: str, turn: threading.Event) -> tuple[float, float]:
    turn.set()
    start = time.perf_counter()
    first_token = first_sentence = None
    text = ""
    try:
        for chunk in llm.create_chat_completion(messages=[{"role": "user", "content": message}], max_tokens=48,
                                                temperature=0.0, stream=True):
            delta = chunk["choices"][0]["delta"].get("content") or ""
            if not delta:
                continue
            now = time.perf_counter() - start
            first_token = first_token if first_token is not None else now
            text += delta
            if first_sentence is None and SENTENCE_END.search(text):
                first_sentence = now
        return first_token or float("nan"), first_sentence if first_sentence is not None else time.perf_counter() - start
    finally:
        turn.clear()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mind", type=Path, required=True)
    ap.add_argument("--screen", type=Path, required=True)
    ap.add_argument("--factors", type=Path, required=True)
    ap.add_argument("--blocks", type=int, default=8)
    ap.add_argument("--threads", type=int, default=os.cpu_count())
    args = ap.parse_args()
    with args.mind.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    if not digest.startswith(MIND_SHA256):
        print(f"not measured: {args.mind} is not the pinned mind file ({digest[:12]})")
        return 1
    from llama_cpp import Llama
    llm = Llama(model_path=str(args.mind), n_ctx=1024, n_threads=args.threads, verbose=False)
    model = MeaningModel.recovered(args.screen, args.factors)
    rows = made_up_rows(2000)
    turn = threading.Event()
    one_turn(llm, "Hello.", turn)  # warm up: the first call loads pages
    ways = ["alone", "gated", "ungated"]
    times: dict[str, list[tuple[float, float]]] = {w: [] for w in ways}
    windows: dict[str, int] = {w: 0 for w in ways}
    gaps: dict[str, int] = {w: 0 for w in ways}
    k = 0
    for block in range(args.blocks):
        order = ways[block % 3:] + ways[:block % 3]
        for way in order:
            fill = Fill(model, rows, gated=(way == "gated"), turn=turn) if way != "alone" else None
            if fill:
                fill.start()
                time.sleep(1.0)  # the fill is under way when he speaks
            before = fill.windows if fill else 0
            times[way].append(one_turn(llm, MESSAGES[k % len(MESSAGES)], turn))
            during = (fill.windows - before) if fill else 0
            gaps[way] += during
            if fill:
                time.sleep(0.5)
                fill.stop.set()
                fill.join()
                windows[way] += fill.windows
        k += 1
    out = {"threads": args.threads, "blocks": args.blocks, "turns_a_way": args.blocks, "ways": {}}
    for way in ways:
        ft = [t[0] for t in times[way]]
        fs = [t[1] for t in times[way]]
        out["ways"][way] = {"first_sentence_p50_s": round(statistics.median(fs), 3),
                            "first_token_p50_s": round(statistics.median(ft), 3),
                            "first_sentence_max_s": round(max(fs), 3),
                            "fill_windows_read_in_all": windows[way],
                            "fill_windows_read_during_turns": gaps[way]}
    alone = out["ways"]["alone"]["first_sentence_p50_s"]
    for way in ("gated", "ungated"):
        out["ways"][way]["first_sentence_p50_vs_alone"] = f"{100 * (out['ways'][way]['first_sentence_p50_s'] / alone - 1):+.1f}%"
    print(json.dumps(out, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
