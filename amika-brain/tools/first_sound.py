"""Her first sound, not only her first word: one spoken Talk through her real ears, mind and voice, on one machine.

    python tools/first_sound.py --model gemma3:4b --ear base.en --summary FILE --json FILE

For each Talk it times what happens after the Watch has decided he stopped (VoiceCapture: 1.5 s of silence and a
0.3 s tail, on the Watch, not measured here): his clip through her ears (faster-whisper, as the gateway's
/api/v1/asr runs it), her model writing her reply, and Kokoro speaking her first sentence (one request per sentence,
as the Bridge sends them). Kokoro starts in a thread at the moment the first sentence is handed over, while the model
is still writing the rest, as on the Mac (they share the CPU).

When is her first sentence handed over? Three ways, one per Talk in turn (`RELEASES`):
  segment  as shipped: her first segment once the next segment's tag has started (persona.SegmentStream), or her
           whole reply when it has one segment
  quote    her first segment as soon as its closing quote is written
  sentence her first sentence as soon as its end (. ! ? …) is written inside the first segment's quotes
The first sentence spoken is the Bridge's first (bridge/emotion.split_sentences) of what was handed over.

Not measured here: the hops between machines (Watch to iPhone to Bridge, the Bridge's sockets, its WAV resampling
and the relay back to the Watch). His lines are spoken by Kokoro itself (af_heart) for the clips.
"""
from __future__ import annotations

import argparse
import json
import re
import statistics
import sys
import threading
import time
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any, Callable, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from amika_brain.ollama import Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import _TAG, Persona, SegmentStream, parse_reply, tagged  # noqa: E402
from slot_check import HISTORY_TALKS, NOW_CONTEXT  # noqa: E402

RELEASES = ("segment", "quote", "sentence")
SENTENCE_END = re.compile(r"(?<=[.!?…])\s+|(?<=[。！？])")  # bridge/emotion.py _SENTENCE_END_RE
_OPEN, _CLOSE = "\"“「『", "\"”」』"


def first_sentence(text: str) -> str:
    parts = [s.strip() for s in SENTENCE_END.split(text or "") if s and s.strip()]
    return parts[0] if parts else ""


class Release:
    """Watches her reply as it is written and says, for one way of handing it over, when her first sentence is ready
    and what it is."""

    def __init__(self, how: str) -> None:
        if how not in RELEASES:
            raise ValueError(how)
        self.how, self.raw, self.reader = how, "", SegmentStream()

    def feed(self, delta: str) -> Optional[str]:
        self.raw += delta
        if self.how == "segment":
            fresh = self.reader.feed(delta)
            return first_sentence(fresh[0].text) if fresh else None
        tag = _TAG.search(self.raw)
        if tag is None:
            return None
        body = self.raw[tag.end():].lstrip()
        if not body or body[0] not in _OPEN:
            return None
        inside = body[1:]
        close = next((i for i, ch in enumerate(inside) if ch in _CLOSE), None)
        if self.how == "quote":
            if close is None:
                return None
            got = parse_reply(self.raw[:tag.end()] + body[:close + 2])
            return first_sentence(got[0].text) if got else None
        upto = inside if close is None else inside[:close]
        end = re.search(r"[.!?…](?=\s)|[。！？]", upto) or (re.search(r"[.!?…]$", upto) if close is not None else None)
        if end is None:
            return None
        got = parse_reply(f'[{tag.group(1)}]"{upto[:end.end()]}"')
        return first_sentence(got[0].text) if got else None

    def finish(self) -> Optional[str]:
        segments = parse_reply(self.raw)
        return first_sentence(segments[0].text) if segments else None


def one_talk(ear: Any, voice: Any, mind: OllamaMind, clip: bytes, history: list[tuple[str, str]], context: str,
             how: str) -> dict[str, Any]:
    """His clip heard, her reply written, her first sentence spoken; seconds from the start of each stage."""
    started = time.perf_counter()
    heard = ear.transcribe(clip)
    stt_s = time.perf_counter() - started
    release, spoken = Release(how), {}
    first_token = handed = None
    thread: Optional[threading.Thread] = None

    def speak(text: str, at: float) -> None:
        began = time.perf_counter()
        audio = voice.speak(text)
        spoken.update(text=text, handed_s=at, tts_s=time.perf_counter() - began,
                      sound_s=time.perf_counter() - t0, audio_s=len(audio) / 24_000)

    stats: dict[str, Any] = {}
    t0 = time.perf_counter()
    for delta in mind.stream(history, heard or "Hello.", context, threading.Event(), stats):
        now = time.perf_counter() - t0
        first_token = now if first_token is None else first_token
        if handed is None:
            ready = release.feed(delta)
            if ready:
                handed = now
                thread = threading.Thread(target=speak, args=(ready, now), daemon=True)
                thread.start()
        else:
            release.raw += delta
    written_s = time.perf_counter() - t0
    if handed is None:
        ready = release.finish()
        handed = written_s
        if ready:
            thread = threading.Thread(target=speak, args=(ready, handed), daemon=True)
            thread.start()
    if thread is not None:
        thread.join()
    reply = tagged(parse_reply(release.raw)) or '[casual_neutral]"Mm."'
    return {"release": how, "heard": heard, "stt_s": round(stt_s, 2), "first_token_s": _r(first_token),
            "handed_s": _r(handed), "tts_s": _r(spoken.get("tts_s")), "first_sound_s": _r(spoken.get("sound_s")),
            "written_s": round(written_s, 2), "first_sentence": spoken.get("text", ""), "audio_s": _r(spoken.get("audio_s")),
            "reply": reply, "reply_tokens": stats.get("eval_count")}


def _seconds(wav: bytes) -> Optional[float]:
    import io
    import wave

    try:
        with wave.open(io.BytesIO(wav)) as w:
            return round(w.getnframes() / w.getframerate(), 2)
    except (wave.Error, EOFError):
        return None


def _r(v: Optional[float]) -> Optional[float]:
    return None if v is None else round(v, 2)


def run(ear: Any, voice: Any, mind: OllamaMind, clock: list, rounds: int = 3,
        clip_of: Callable[[str], bytes] = lambda text: b"") -> list[dict[str, Any]]:
    """`rounds` rounds of HISTORY_TALKS; within a round each Talk is handed over one way, in turn, so every way meets
    every place in the conversation once in three rounds."""
    rows = []
    clips = {text: clip_of(text) for text in HISTORY_TALKS}
    for r in range(rounds):
        history: list[tuple[str, str]] = []
        base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r)
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = base + timedelta(minutes=i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            how = RELEASES[(i + r) % len(RELEASES)]
            row = one_talk(ear, voice, mind, clips[text], history, context, how)
            history.append((row["heard"] or text, row["reply"]))
            rows.append({"round": r + 1, "talk": i + 1, "said": text, "clip_s": _seconds(clips[text]), **row})
    return rows


def report(out: dict[str, Any]) -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    rows = out["rows"]
    lines = ["## Her first sound: one spoken Talk through her ears, mind and voice", "",
             f"{out['model']}, ears {out['ear']}, voice {out['voice']}. Seconds; her reply's times count from when his "
             "words were heard. Before all of it the Watch waits 1.5 s of silence and a 0.3 s tail (not measured here).", "",
             "| round | Talk | handed over | his clip (s) | ears (s) | first token | first sentence handed | voice for it | "
             "first sound | reply written | first sentence |", "|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['round']} | {r['talk']} | {r['release']} | {n(r['clip_s'])} | {n(r['stt_s'])} | {n(r['first_token_s'])} | "
                     f"{n(r['handed_s'])} | {n(r['tts_s'])} | {n(r['first_sound_s'])} | {n(r['written_s'])} | "
                     f"{r['first_sentence'][:60]} |")
    lines += ["", "| handed over | Talks | ears | first token | first sentence handed | voice for it | first sound | "
              "ears + first sound | reply written |", "|---|---|---|---|---|---|---|---|---|"]
    for how in RELEASES:
        mine = [r for r in rows if r["release"] == how]

        def med(key: str) -> Any:
            got = [r[key] for r in mine if r.get(key) is not None]
            return round(statistics.median(got), 2) if got else None
        whole = [r["stt_s"] + r["first_sound_s"] for r in mine if r.get("first_sound_s") is not None]
        lines.append(f"| {how} | {len(mine)} | {n(med('stt_s'))} | {n(med('first_token_s'))} | {n(med('handed_s'))} | "
                     f"{n(med('tts_s'))} | {n(med('first_sound_s'))} | "
                     f"{n(round(statistics.median(whole), 2) if whole else None)} | {n(med('written_s'))} |")
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="first_sound")
    parser.add_argument("--ollama", default="http://127.0.0.1:11434")
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--ear", default="base.en")
    parser.add_argument("--rounds", type=int, default=3)
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    from amika_brain.ears import Ear
    from amika_brain.hardware import physical_cores
    from amika_brain.voice import kokoro_torch_installed, load_kokoro
    from openamika_protocol.models import wav_bytes

    voice, ear = load_kokoro(), Ear(args.ear)
    voice.speak("Ready.")  # the first call warms up, as her voice server's does at start
    clip_of = lambda text: wav_bytes(voice.speak(text))  # noqa: E731
    ear.transcribe(clip_of("Hello."))
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(args.ollama, timeout_s=600), args.model, Persona(user_name="Sam", city="Larkhaven"),
                      num_ctx=args.num_ctx, keep_alive="-1", clock=lambda: clock[0])
    mind.num_thread = physical_cores()
    mind._warm_now(threading.Event(), lambda _line: None)
    out = {"model": args.model, "ear": args.ear, "voice": "Kokoro " + ("PyTorch" if kokoro_torch_installed() else "ONNX"),
           "warm_up": dict(mind.persona_read), "rows": run(ear, voice, mind, clock, args.rounds, clip_of)}
    text = report(out)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
