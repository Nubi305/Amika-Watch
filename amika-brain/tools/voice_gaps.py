"""Does her voice stop between sentences, and does giving each segment to the Bridge as soon as it is written stop
that without costing her model or her first sound? (docs/VOICE.md, "No gaps between her sentences")

    python tools/voice_gaps.py --model gemma3:4b --rounds 8 --summary FILE --json FILE

Each Talk is one of two ways, in turn on the same runner (a Talk's way changes every Talk and every round, so a slow
stretch of the runner falls on both alike):
  old  as her brain is (shipped): her first segment goes to her voice when it is written (persona.SegmentStream, the Bridge's
       `surface_done`), the rest only once her whole reply is written (`deep_done`); her voice server makes the
       sentences one after another in the order the Bridge asks them (openamika_protocol/voice.py, a queue)
  new  tried and not shipped (docs/VOICE.md 2e, run 47347853827): each segment after her first goes to the Bridge
       as its own `deep_done` as soon as it is written, and the Bridge asks her voice for its sentences at once
Both ways use her real model (Ollama, streamed, with her persona and a typical Watch context: slot_check.NOW_CONTEXT)
and her real voice (Kokoro, ONNX on an Intel Mac), on one machine, sharing its CPU as on the Mac. The Bridge's
requests are one per sentence (the Bridge's own bridge/emotion.split_sentences of clean_spoken, readable ones only:
openamika_live `_voiced`), in her tone's tag (emotion.VOICE_MAP).

The Watch plays her sentences one after another from her first sound; a sentence not yet made when the one before has
played leaves a gap (seconds of silence). Per Talk: her first sound (from her model being asked), the model's first
token, its writing speed (tokens per second, Ollama's own count and time) and when her reply was written, her audio,
the gaps and their sum, and her "dead time" (first sound plus gaps: the silence in her answer). Bars, new against old
(the lead's, 2026-12-04): Talks with a gap over 0.1 s at most 1 in 24; worst gap at most 0.3 s; first sound median no
more than 0.2 s later; dead time median not longer (her voice beside her model must not slow it more than the gaps
save).

Not measured here: his ears (the same stage before either way, not changed), the hops between machines (Watch to
iPhone to Bridge and back) and the Watch's own playback. His lines and her replies are made up (slot_check).
"""
from __future__ import annotations

import argparse
import json
import queue
import re
import statistics
import sys
import threading
import time
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from amika_brain.emotion import VOICE_MAP  # noqa: E402
from amika_brain.ollama import Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona, Segment, SegmentStream, parse_reply, tagged  # noqa: E402
from amika_brain.voice import KOKORO_VOICE  # noqa: E402
from slot_check import HISTORY_TALKS, NOW_CONTEXT  # noqa: E402

sys.path.insert(0, str(ROOT.parent / "amika-watch-bridge"))
from bridge.emotion import clean_spoken, split_sentences  # noqa: E402

WAYS = ("old", "new")
RATE = 24_000
GAP_S = 0.1
READABLE = re.compile(r"[^\W_]")  # openamika_live _READABLE_RE


def voiced(text: str) -> list[str]:
    """The Bridge's voice requests for one segment (openamika_live `_voiced` of clean_spoken)."""
    return [s for s in split_sentences(clean_spoken(text)) if READABLE.search(s)]


class Bridge:
    """The Bridge's requests to her voice server: one per sentence, made one after another in the order asked."""

    def __init__(self, speaker: Any, t0: float) -> None:
        self.speaker, self.t0 = speaker, t0
        self.asked: "queue.Queue[Optional[tuple[str, str, float]]]" = queue.Queue()
        self.done: list[dict[str, Any]] = []
        self.thread = threading.Thread(target=self._serve, daemon=True)
        self.thread.start()

    def ask(self, segments: list[Segment]) -> None:
        now = time.perf_counter() - self.t0
        for segment in segments:
            for sentence in voiced(segment.text):
                self.asked.put((sentence, VOICE_MAP.get(segment.tone, "neutral1"), now))

    def _serve(self) -> None:
        while True:
            item = self.asked.get()
            if item is None:
                return
            sentence, tag, at = item
            began = time.perf_counter()
            audio = self.speaker.speak(sentence, KOKORO_VOICE, tag)
            self.done.append({"text": sentence, "asked_s": at, "took_s": time.perf_counter() - began,
                              "done_s": time.perf_counter() - self.t0, "audio_s": len(audio) / RATE})

    def close(self) -> list[dict[str, Any]]:
        self.asked.put(None)
        self.thread.join()
        return self.done


def segment_stream() -> SegmentStream:
    """Her reply read as her brain reads it (brain.py `_segments`): her first sentence given out as soon as it is whole."""
    try:
        return SegmentStream(split_first=True)
    except TypeError:  # before the first-word brief: at her closing quote
        return SegmentStream()


def play(done: list[dict[str, Any]]) -> dict[str, Any]:
    """The Watch playing her sentences one after another from the first one made."""
    if not done:
        return {"first_sound_s": None, "gaps": [], "audio_end_s": None}
    play_end, gaps = done[0]["done_s"] + done[0]["audio_s"], []
    for row in done[1:]:
        gaps.append(max(0.0, row["done_s"] - play_end))
        play_end = max(row["done_s"], play_end) + row["audio_s"]
    return {"first_sound_s": done[0]["done_s"], "gaps": gaps, "audio_end_s": play_end}


def one_talk(voice: Any, mind: OllamaMind, history: list[tuple[str, str]], text: str, context: str,
             way: str) -> dict[str, Any]:
    """Her reply written and spoken, `way` old or new, as her brain and the Bridge do it (brain.py `_run`)."""
    if way not in WAYS:
        raise ValueError(way)
    stop, stats, raw = threading.Event(), {}, []
    reader, said, given, surfaced = segment_stream(), [], 1, False
    t0 = time.perf_counter()
    bridge = Bridge(voice, t0)
    first_token = None

    def written(fresh: list[Segment], more: bool) -> None:
        nonlocal surfaced, given
        said.extend(fresh)
        if not surfaced and said and (more or len(said) > 1):
            bridge.ask(said[:1])  # surface_done: her first segment, while the rest is being written
            surfaced = True
        if way == "new" and surfaced and more and len(said) > given:
            bridge.ask(said[given:])  # a deep_done of its own, as soon as it is written
            given = len(said)

    for delta in mind.stream(history, text, context, stop, stats):
        first_token = time.perf_counter() - t0 if first_token is None else first_token
        raw.append(delta)
        fresh = reader.feed(delta)
        if fresh:
            written(fresh, True)
    written(reader.finish(), False)
    written_s = time.perf_counter() - t0
    if not said:
        said = parse_reply("".join(raw)) or [Segment("Mm.", "casual_neutral")]
    bridge.ask(said[given:] if surfaced else said)  # the last deep_done (or her whole reply as one surface_done)
    done = bridge.close()
    heard = play(done)
    tokens, eval_ns = stats.get("eval_count"), stats.get("eval_duration")
    gaps = heard["gaps"]
    return {"way": way, "said": text, "reply": tagged(said), "sentences": len(done),
            "first_token_s": _r(first_token), "written_s": _r(written_s), "reply_tokens": tokens,
            "tokens_per_s": _r(tokens / (eval_ns / 1e9)) if tokens and eval_ns else None,
            "first_sound_s": _r(heard["first_sound_s"]), "audio_s": _r(sum(r["audio_s"] for r in done)),
            "audio_end_s": _r(heard["audio_end_s"]), "gap_s": _r(sum(gaps)), "gap_worst_s": _r(max(gaps, default=0.0)),
            "dead_s": _r((heard["first_sound_s"] or 0.0) + sum(gaps)) if done else None,
            "tts_median_s": _r(statistics.median([r["took_s"] for r in done])) if done else None}


def run(voice: Any, mind: OllamaMind, clock: list, rounds: int = 8, ways: tuple[str, ...] = WAYS) -> list[dict[str, Any]]:
    """`rounds` rounds of HISTORY_TALKS, each Talk old or new in turn, the next round starting on the other way (so each
    way meets each place in the conversation as often). The conversation goes on with whatever she said, either way.
    `ways` ("old",): every Talk as her brain is shipped (the fast-mind bake-off's gaps per model)."""
    rows = []
    for r in range(rounds):
        history: list[tuple[str, str]] = []
        base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r)
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = base + timedelta(minutes=i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            way = ways[(i + r) % len(ways)]
            row = one_talk(voice, mind, history, text, context, way)
            history.append((text, row["reply"] or '[casual_neutral]"Mm."'))
            rows.append({"round": r + 1, "talk": i + 1, **row})
    return rows


def _r(v: Optional[float]) -> Optional[float]:
    return None if v is None else round(v, 3)


def _med(rows: list[dict[str, Any]], key: str) -> Optional[float]:
    got = [r[key] for r in rows if r.get(key) is not None]
    return round(statistics.median(got), 3) if got else None


def judge(rows: list[dict[str, Any]]) -> dict[str, Any]:
    by = {w: [r for r in rows if r["way"] == w] for w in WAYS if any(r["way"] == w for r in rows)}
    out: dict[str, Any] = {}
    for w, mine in by.items():
        out[w] = {"talks": len(mine), "sentences": _med(mine, "sentences"),
                  "talks_with_gap": sum(1 for r in mine if (r["gap_worst_s"] or 0) > GAP_S),
                  "gap_worst_s": max((r["gap_worst_s"] or 0 for r in mine), default=None),
                  **{k: _med(mine, k) for k in ("first_token_s", "tokens_per_s", "written_s", "first_sound_s", "gap_s",
                                                "dead_s", "audio_s", "audio_end_s", "tts_median_s")}}
    if set(out) != set(WAYS):
        return out  # one way only: its numbers, no bars (they are new against old)
    old, new = out["old"], out["new"]
    worse = (lambda a, b: None if a is None or b is None else round(b - a, 3))
    out["new_minus_old"] = {k: worse(old[k], new[k]) for k in ("first_sound_s", "dead_s", "tokens_per_s", "written_s")}
    n = new["talks"] or 1
    out["bars"] = {
        "gaps": new["talks_with_gap"] <= max(1, round(n / 24)),
        "worst_gap": (new["gap_worst_s"] or 0.0) <= 0.3,
        "first_sound": out["new_minus_old"]["first_sound_s"] is not None and out["new_minus_old"]["first_sound_s"] <= 0.2,
        "dead_time": out["new_minus_old"]["dead_s"] is not None and out["new_minus_old"]["dead_s"] <= 0.0,
    }
    out["passed"] = all(out["bars"].values())
    return out


def report(out: dict[str, Any]) -> str:
    j = out["judged"]
    ways = [w for w in WAYS if w in j]
    lines = [f"### Gaps between her sentences: {out['model']}, {out['voice']}, {' and '.join(ways)}{' in turn' if len(ways) > 1 else ''} "
             f"({out['label'] or 'one pass'})",
             "", "| way | Talks | sentences | Talks with a gap over 0.1 s | worst gap (s) | gaps per Talk (s) | first token (s) | "
             "model tokens/s | written (s) | first sound (s) | dead time (s) | her audio (s) | one sentence made (s) |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for w in ways:
        s = j[w]
        lines.append(f"| {w} | {s['talks']} | {s['sentences']} | {s['talks_with_gap']} | {s['gap_worst_s']} | {s['gap_s']} | "
                     f"{s['first_token_s']} | {s['tokens_per_s']} | {s['written_s']} | {s['first_sound_s']} | {s['dead_s']} | "
                     f"{s['audio_s']} | {s['tts_median_s']} |")
    if "new_minus_old" not in j:
        return "\n".join(lines + ["", "One way only (as shipped): no bars. Not measured: his ears, the hops, the Watch's playback."])
    d = j["new_minus_old"]
    lines += ["", f"Medians; new minus old: first sound {d['first_sound_s']} s, dead time {d['dead_s']} s, model "
              f"{d['tokens_per_s']} tokens/s, written {d['written_s']} s.",
              f"Bars: {j['bars']}. Passed: {j['passed']}. Not measured: his ears, the hops, the Watch's playback."]
    return "\n".join(lines)


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="voice_gaps")
    parser.add_argument("--ollama", default="http://127.0.0.1:11434")
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--rounds", type=int, default=8, help="rounds of 6 Talks; 8 rounds: 24 Talks each way")
    parser.add_argument("--ways", choices=("both", "old"), default="both",
                        help="old: every Talk as shipped (the fast-mind bake-off); both: old and new in turn")
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    from amika_brain.hardware import physical_cores
    from amika_brain.voice import kokoro_torch_installed, load_kokoro

    voice = load_kokoro()
    voice.speak("Ready.")  # the first call warms up, as her voice server's does at start
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(args.ollama, timeout_s=600), args.model, Persona(user_name="Sam", city="Larkhaven"),
                      num_ctx=args.num_ctx, keep_alive="-1", clock=lambda: clock[0])
    mind.num_thread = physical_cores()
    mind._warm_now(threading.Event(), lambda _line: None)
    rows = run(voice, mind, clock, args.rounds, WAYS if args.ways == "both" else ("old",))
    out = {"model": args.model, "voice": "Kokoro " + ("PyTorch" if kokoro_torch_installed() else "ONNX"),
           "label": args.label, "threads": mind.num_thread, "rows": rows}
    out["judged"] = judge(rows)
    text = report(out)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n\n")
    if args.json:
        Path(args.json).write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
