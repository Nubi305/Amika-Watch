"""Her first sound, not only her first word: one spoken Talk through her real ears, mind and voice, on one machine,
with and without her model reading ahead in the quiet before it.

    python tools/first_sound.py --model gemma3:4b --ear base.en --summary FILE --json FILE

For each Talk it times what happens after the Watch has decided he stopped (VoiceCapture: 1.5 s of silence and a
0.3 s tail, on the Watch, not measured here): his clip through her ears (faster-whisper, as the gateway's
/api/v1/asr runs it), her model writing her reply, and Kokoro speaking her first sentence (one request per sentence,
as the Bridge sends them). Her first segment goes to her voice when the brain gives it out (persona.SegmentStream: at
its closing quote, Intel run 47118876145), and Kokoro starts in a thread then, while the model is still writing the
rest, as on the Mac (they share the CPU).

Before each Talk, one of three ways in turn (`WAYS`), as her brain reads ahead (OllamaMind.preread, brain.py
`_read_ahead`) in the quiet after her reply:
  none    no reading ahead (as before it)
  before  the reading ahead finished before he spoke (he listened, thought, then spoke)
  during  he spoke `--lead` seconds after it started: as his clip reaches her ears it is stopped (the gateway's
          activity hook does that), and his Talk goes to the model at once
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

from amika_brain.ollama import MindError, Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona, SegmentStream, parse_reply, tagged  # noqa: E402
from slot_check import HISTORY_TALKS, NOW_CONTEXT  # noqa: E402

WAYS = ("none", "before", "during")
LEAD_S = 2.0
SENTENCE_END = re.compile(r"(?<=[.!?…])\s+|(?<=[。！？])")  # bridge/emotion.py _SENTENCE_END_RE


def first_sentence(text: str) -> str:
    parts = [s.strip() for s in SENTENCE_END.split(text or "") if s and s.strip()]
    return parts[0] if parts else ""


def _secs(ns: Any) -> Optional[float]:
    return round(ns / 1e9, 2) if isinstance(ns, (int, float)) and ns else None


def one_talk(ear: Any, voice: Any, mind: OllamaMind, clip: bytes, history: list[tuple[str, str]], context: str,
             way: str = "none", last_context: str = "", lead_s: float = LEAD_S) -> dict[str, Any]:
    """Reading ahead (`way`), then his clip heard, her reply written, her first sentence spoken; seconds from the
    start of each stage."""
    if way not in WAYS:
        raise ValueError(way)
    ahead: dict[str, Any] = {}
    reader: Optional[threading.Thread] = None
    ahead_stop = threading.Event()

    def read_ahead() -> None:
        began = time.perf_counter()
        try:
            mind.preread(history, last_context or context, ahead_stop, ahead)
        except MindError:
            ahead["failed"] = True
        ahead["took_s"] = round(time.perf_counter() - began, 2)

    if way == "before":
        read_ahead()
    elif way == "during":
        reader = threading.Thread(target=read_ahead, daemon=True)
        reader.start()
        time.sleep(lead_s)
        ahead_stop.set()  # his clip reaches her ears: the gateway's activity hook stops it
    started = time.perf_counter()
    heard = ear.transcribe(clip)
    stt_s = time.perf_counter() - started
    reader_stopped_s = None
    if reader is not None:
        reader.join()
        reader_stopped_s = round(time.perf_counter() - started, 2)
    segments, spoken = SegmentStream(), {}
    first_token = handed = None
    thread: Optional[threading.Thread] = None
    raw: list[str] = []

    def speak(text: str, at: float) -> None:
        began = time.perf_counter()
        audio = voice.speak(text)
        spoken.update(text=text, handed_s=at, tts_s=time.perf_counter() - began,
                      sound_s=time.perf_counter() - t0, audio_s=len(audio) / 24_000)

    def hand(text: str, at: float) -> threading.Thread:
        out = threading.Thread(target=speak, args=(first_sentence(text), at), daemon=True)
        out.start()
        return out

    stats: dict[str, Any] = {}
    t0 = time.perf_counter()
    for delta in mind.stream(history, heard or "Hello.", context, threading.Event(), stats):
        now = time.perf_counter() - t0
        first_token = now if first_token is None else first_token
        raw.append(delta)
        if handed is None:
            fresh = segments.feed(delta)
            if fresh:
                handed, thread = now, hand(fresh[0].text, now)
    written_s = time.perf_counter() - t0
    if handed is None:
        fresh = segments.finish()
        handed = written_s
        if fresh:
            thread = hand(fresh[0].text, handed)
    if thread is not None:
        thread.join()
    reply = tagged(parse_reply("".join(raw))) or '[casual_neutral]"Mm."'
    return {"way": way, "ahead_s": ahead.get("took_s"), "ahead_read_s": _secs(ahead.get("prompt_eval_duration")),
            "ahead_failed": bool(ahead.get("failed")), "ahead_stopped_s": reader_stopped_s,
            "heard": heard, "stt_s": round(stt_s, 2), "first_token_s": _r(first_token), "read_s": _secs(stats.get("prompt_eval_duration")),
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
        clip_of: Callable[[str], bytes] = lambda text: b"", lead_s: float = LEAD_S) -> list[dict[str, Any]]:
    """`rounds` rounds of HISTORY_TALKS; within a round each Talk has one way (`WAYS`) in turn, and the next round
    starts one way on, so every way meets every place in the conversation once in three rounds."""
    rows = []
    clips = {text: clip_of(text) for text in HISTORY_TALKS}
    for r in range(rounds):
        history: list[tuple[str, str]] = []
        base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r)
        last = ""
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = base + timedelta(minutes=i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            way = WAYS[(i + r) % len(WAYS)]
            row = one_talk(ear, voice, mind, clips[text], history, context, way, last, lead_s)
            history.append((row["heard"] or text, row["reply"]))
            last = context
            rows.append({"round": r + 1, "talk": i + 1, "said": text, "clip_s": _seconds(clips[text]), **row})
    return rows


def _med(rows: list[dict[str, Any]], key: Callable[[dict[str, Any]], Any]) -> Optional[float]:
    got = [v for v in (key(r) for r in rows) if v is not None]
    return round(statistics.median(got), 2) if got else None


def report(out: dict[str, Any]) -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    rows = out["rows"]
    lines = ["## Her first sound, with and without reading ahead", "",
             f"{out['model']}, ears {out['ear']}, voice {out['voice']}; her first segment handed to her voice at its closing "
             f"quote. Seconds; her reply's times count from when his words were heard. Reading ahead: none; before (it "
             f"finished before he spoke); during (he spoke {out.get('lead_s', LEAD_S)} s after it started, and it was "
             "stopped as his clip reached her ears). Before all of it the Watch waits 1.5 s of silence and a 0.3 s tail "
             "(not measured here).", "",
             "| round | Talk | reading ahead | its time | ears | first token | prompt read | first sentence handed | "
             "voice for it | first sound | reply written | first sentence |", "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['round']} | {r['talk']} | {r['way']} | {n(r['ahead_s'])} | {n(r['stt_s'])} | {n(r['first_token_s'])} | "
                     f"{n(r['read_s'])} | {n(r['handed_s'])} | {n(r['tts_s'])} | {n(r['first_sound_s'])} | {n(r['written_s'])} | "
                     f"{r['first_sentence'][:60]} |")
    lines += ["", "| reading ahead | Talks | its time | ears | first token | prompt read | ears + first token | first sound | "
              "ears + first sound |", "|---|---|---|---|---|---|---|---|---|"]
    whole: dict[str, Optional[float]] = {}
    for way in WAYS:
        mine = [r for r in rows if r["way"] == way]
        whole[way] = _med(mine, lambda r: None if r.get("first_sound_s") is None else r["stt_s"] + r["first_sound_s"])
        lines.append(f"| {way} | {len(mine)} | {n(_med(mine, lambda r: r.get('ahead_s')))} | {n(_med(mine, lambda r: r['stt_s']))} | "
                     f"{n(_med(mine, lambda r: r['first_token_s']))} | {n(_med(mine, lambda r: r['read_s']))} | "
                     f"{n(_med(mine, lambda r: None if r['first_token_s'] is None else r['stt_s'] + r['first_token_s']))} | "
                     f"{n(_med(mine, lambda r: r['first_sound_s']))} | {n(whole[way])} |")
    if whole["none"] is not None and whole["before"] is not None and whole["during"] is not None:
        lines += ["", f"Ears + first sound, medians: reading ahead finished {round(whole['none'] - whole['before'], 2)} s sooner "
                  f"than none; a Talk during it {round(whole['during'] - whole['none'], 2)} s later than none (negative: sooner)."]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="first_sound")
    parser.add_argument("--ollama", default="http://127.0.0.1:11434")
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--ear", default="base.en")
    parser.add_argument("--rounds", type=int, default=3)
    parser.add_argument("--lead", type=float, default=LEAD_S, help="during: seconds from the reading ahead to his clip")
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
           "warm_up": dict(mind.persona_read), "lead_s": args.lead,
           "rows": run(ear, voice, mind, clock, args.rounds, clip_of, args.lead)}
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
