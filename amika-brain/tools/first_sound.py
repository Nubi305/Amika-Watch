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

The reading ahead goes in pieces (OllamaMind.preread_piece_tokens; `--piece-tokens 0`: one request, as before Intel
run 47172521947 showed a stopped request still read its whole prompt) and `--num-batch` sets llama-server's batch
(a load option: every call carries it, her persona's read too, which `warm_up` times). "stop landed" is when the
reading ahead's thread returned after the stop (the client's side; llama-server's own end is in its log).

After her first sentence the rest of her reply is voiced too, one sentence after another as her voice server's queue
does, to tell when the reading ahead begins against the end of her audio on the Watch: her brain starts it once her
voice has been quiet for `preread_idle_s` (1 s), and the Watch plays her sentences one after another from her first
sound (the hops and the Watch's own playback are not measured here).

Listen-ahead (`--listen both`, docs/briefs/listen-ahead.md): her first sound from his last word, two ways in
alternating blocks of two rounds (old then new, then new then old; compared only within a block, F-mind-06):
  old     the Watch's confirmed end: his clip reaches her ears 1.8 s after his last word (WATCH_WAIT_S)
  new     the iPhone's provisional end: her ears and mind start `--guess` seconds after his last word (the pause set's
          median, tools/pause_set.py), and her voice is held until the confirmed end (1.8 s); the hold is counted
And in new rounds a fourth way, `dropped`: a speculative turn on the first half of his line (her ears, then her mind
for `--went-on` seconds: the pause set's median from a provisional start to his going on), stopped as the Bridge's
hang-up stops it, and his whole Talk at once (the worst case: in life his second half lies between). In "during" his
clip reaches her ears `1.8 - guess` seconds sooner in new rounds, so the reading ahead is stopped that much earlier.
A new round has two Talks of each of "none" and "dropped". `--nice-new N`: in new rounds her model's server runs at
niceness N (old rounds at 0; `sudo renice`), so his ears come before a dropped turn's read that llama-server goes on
with (it does not stop a read under way, D-175; Intel run 47477661178: ears after a drop 7.72 s against 0.69 s).

Not measured here: the hops between machines (Watch to iPhone to Bridge, the Bridge's sockets, its WAV resampling
and the relay back to the Watch). His lines are spoken by Kokoro itself (af_heart) for the clips.
"""
from __future__ import annotations

import argparse
import json
import re
import statistics
import subprocess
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
from slot_check import HISTORY_TALKS, NOW_CONTEXT, NOW_RECALL  # noqa: E402

WAYS = ("none", "before", "during")
# next (--ways next): he answers as soon as her last reply's audio ends. Her last reply's later sentences are made again
# in her voice, one after another as her voice server's queue makes them, while the Watch plays them from the moment
# her reply was written; his words reach her ears after her audio, his clip and the Watch's 1.5 s silence and 0.3 s
# tail. The reading ahead starts at `start`: "voice" (her brain today: once her voice has been quiet PREREAD_IDLE_S)
# or "written" (as soon as her reply is written, beside her voice), and is stopped as his words reach her ears.
ALL_WAYS = WAYS + ("next", "dropped")
WATCH_WAIT_S = 1.8
GUESS_S = 0.55  # listen-ahead: his last word to her ears, the pause set's median (tools/pause_set.py: 0.544 s)
WENT_ON_S = 0.8  # listen-ahead: a provisional start to his going on, the pause set's median (0.8 s)
LISTENS = ("old", "new")
LEAD_S = 2.0
PREREAD_IDLE_S = 1.0  # AmikaBrain's default: quiet this long after her voice before it reads ahead
# persona/now.md before the first-word brief (--tail old): what changes and what she remembers after her clock, the reading ahead only
# up to the clock line (OllamaMind.preread_whole False), her first segment at its closing quote
OLD_NOW = """[Known now, not said by him; use it only if it answers him]
(Your own day, only if he asks: {today} {scene})
{context_settled}
{clock_short} {context_fresh}
[He says:]"""
# --tail new (the first-word brief; persona/now.md as shipped since D-219): what changes and what she remembers before her clock, on lines of their own, so
# the reading ahead reads the whole block up to "[He says:]" (OllamaMind.preread_whole), her first sentence handed over
# as soon as the next one starts (SegmentStream split_first)
NEW_NOW = """[Known now, not said by him; use it only if it answers him]
(Your own day, kept to yourself unless he asks what you did or where you are; a greeting is not asking: {today} {scene})
{context_settled}
{context_fresh}
{clock_short}
[He says:]"""
# --recall-each-talk: what she remembers differs from one Talk to the next (the reading ahead's guess, the last Talk's,
# is wrong every time): the worst case for reading it ahead
OTHER_RECALL = "What you remember about him:\n- His sister Noor lives in Dunmore.\n- He plays five-a-side on Thursdays."
SENTENCE_END = re.compile(r"(?<=[.!?…])\s+|(?<=[。！？])")  # bridge/emotion.py _SENTENCE_END_RE


def first_sentence(text: str) -> str:
    parts = [s.strip() for s in SENTENCE_END.split(text or "") if s and s.strip()]
    return parts[0] if parts else ""


def _secs(ns: Any) -> Optional[float]:
    return round(ns / 1e9, 2) if isinstance(ns, (int, float)) and ns else None


def one_talk(ear: Any, voice: Any, mind: OllamaMind, clip: bytes, history: list[tuple[str, str]], context: str,
             way: str = "none", last_context: str = "", lead_s: float = LEAD_S, clock: Optional[list] = None,
             ahead_at: Optional[datetime] = None, split_first: "bool | str" = True,
             calls: Optional[list] = None, start: str = "voice", listen: str = "old", guess_s: float = GUESS_S,
             half_clip: bytes = b"", went_on_s: float = WENT_ON_S) -> dict[str, Any]:
    """Reading ahead (`way`), then his clip heard, her reply written, her first sentence spoken; seconds from the
    start of each stage. `ahead_at`: her clock while she reads ahead (the last Talk's minute: the reading ahead
    follows her last reply, so its clock line is the next Talk's only when he speaks within that minute)."""
    if way not in ALL_WAYS or start not in ("voice", "written") or listen not in LISTENS:
        raise ValueError(way)
    if way == "dropped" and listen != "new":
        raise ValueError("a speculative turn is listen-ahead's (new) only")
    wait_s = WATCH_WAIT_S if listen == "old" else guess_s  # his last word to her ears
    if listen == "new":
        lead_s = max(0.2, lead_s - (WATCH_WAIT_S - guess_s))  # his clip reaches her ears that much sooner
    ahead: dict[str, Any] = {}
    reader: Optional[threading.Thread] = None
    ahead_stop = threading.Event()

    def read_ahead() -> None:
        began = time.perf_counter()
        talk_at = clock[0] if clock is not None else None
        if clock is not None and ahead_at is not None:
            clock[0] = ahead_at
        try:
            mind.preread(history, last_context or context, ahead_stop, ahead)
        except MindError:
            ahead["failed"] = True
        finally:
            if clock is not None and talk_at is not None:
                clock[0] = talk_at
        ahead["took_s"] = round(time.perf_counter() - began, 2)
        ahead["ended"] = time.perf_counter()

    tail: dict[str, Any] = {}
    if way == "before":
        read_ahead()
    elif way == "next":
        reader = her_tail(voice, history[-1][1] if history else "", _seconds(clip) or 0.0, start, read_ahead,
                          ahead_stop, tail)
    elif way == "during":
        reader = threading.Thread(target=read_ahead, daemon=True)
        reader.start()
        time.sleep(lead_s)
        ahead_stop.set()  # his clip reaches her ears: the gateway's activity hook stops it
    spec = speculative(ear, mind, half_clip, history, context, went_on_s) if way == "dropped" else {}
    stopped_at = time.perf_counter()
    started = time.perf_counter()
    heard = ear.transcribe(clip)
    stt_s = time.perf_counter() - started
    reader_stopped_s = None
    if reader is not None:
        reader.join()
        reader_stopped_s = round(time.perf_counter() - started, 2)
    segments, spoken = SegmentStream(split_first=split_first), {}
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
    deltas_to_hand = None
    gap_s = time.perf_counter() - started - stt_s  # after his ears, before her model is asked (the reader's join)
    talk_call = None if calls is None else len(calls)
    t0 = time.perf_counter()
    for delta in mind.stream(history, heard or "Hello.", context, threading.Event(), stats):
        now = time.perf_counter() - t0
        first_token = now if first_token is None else first_token
        raw.append(delta)
        if handed is None:
            fresh = segments.feed(delta)
            if fresh:
                handed, thread, deltas_to_hand = now, hand(fresh[0].text, now), len(raw)
    written_s = time.perf_counter() - t0
    if handed is None:
        fresh = segments.finish()
        handed, deltas_to_hand = written_s, len(raw)
        if fresh:
            thread = hand(fresh[0].text, handed)
    if thread is not None:
        thread.join()
    said = parse_reply("".join(raw))
    reply = tagged(said) or '[casual_neutral]"Mm."'
    # the rest of her reply in her voice, in order (her voice server's queue), after her first sentence
    sentences = [x.strip() for seg in said for x in SENTENCE_END.split(seg.text) if x and x.strip()]
    rest = sentences[1:] if sentences and sentences[0] == spoken.get("text") else sentences
    audio_total = spoken.get("audio_s") or 0.0
    for sentence in rest:
        audio_total += len(voice.speak(sentence)) / 24_000
    voice_done_s = time.perf_counter() - t0
    tts_alone = None
    if spoken.get("text"):  # her first sentence again, with nothing else on the CPU: what sharing it with the model costs
        began = time.perf_counter()
        voice.speak(spoken["text"])
        tts_alone = time.perf_counter() - began
    first_sound_s = spoken.get("sound_s")
    # her brain reads ahead once her voice and the turn are done and it has been quiet PREREAD_IDLE_S; the Watch
    # plays her sentences one after another from her first sound (no gaps assumed): negative means while it plays
    ahead_at = max(voice_done_s, written_s) + PREREAD_IDLE_S
    after_audio = None if first_sound_s is None else ahead_at - (first_sound_s + audio_total)
    # from his last word: her ears start `wait_s` after it; her voice is ready after her ears, the join and her first
    # sound; listen-ahead holds it until the Watch's confirmed end
    ready = None if first_sound_s is None else wait_s + stt_s + gap_s + first_sound_s
    word_to_sound = None if ready is None else (ready if listen == "old" else max(ready, WATCH_WAIT_S))
    listened = {"listen": listen, "word_to_ears_s": _r(wait_s), "word_to_sound_s": _r(word_to_sound),
                "held_s": _r(word_to_sound - ready) if ready is not None else None, **spec}
    return {"way": way, "ahead_s": ahead.get("took_s"), "ahead_read_s": _secs(ahead.get("prompt_eval_duration")),
            "ahead_failed": bool(ahead.get("failed")), "ahead_stopped_s": reader_stopped_s,
            "ahead_pieces": ahead.get("pieces"), "ahead_tokens": ahead.get("prompt_eval_count"),
            "stop_landed_s": _r(ahead["ended"] - stopped_at) if way in ("during", "next") and "ended" in ahead else None,
            "sentences": len(rest) + (1 if spoken.get("text") else 0), "audio_total_s": _r(audio_total),
            "voice_done_s": _r(voice_done_s), "ahead_after_audio_s": _r(after_audio),
            "heard": heard, "stt_s": round(stt_s, 2), "first_token_s": _r(first_token), "read_s": _secs(stats.get("prompt_eval_duration")),
            "handed_s": _r(handed), "tts_s": _r(spoken.get("tts_s")), "first_sound_s": _r(spoken.get("sound_s")),
            "written_s": round(written_s, 2), "first_sentence": spoken.get("text", ""), "audio_s": _r(spoken.get("audio_s")),
            "reply": reply, "reply_tokens": stats.get("eval_count"), "talk_call": talk_call,
            "talk_calls": None if calls is None or talk_call is None else len(calls) - talk_call, **breakdown(stats, first_token, handed, deltas_to_hand),
            "gap_s": _r(gap_s), "tts_alone_s": _r(tts_alone), **({"start": start} if way == "next" else {}), **tail,
            **listened}


def speculative(ear: Any, mind: OllamaMind, half_clip: bytes, history: list[tuple[str, str]], context: str,
                went_on_s: float) -> dict[str, Any]:
    """Listen-ahead's dropped turn: her ears on the first half of his line, her mind on what they heard for
    `went_on_s`, then stopped (the Bridge's hang-up: the brain's interrupt sets the turn's stop, which the stream
    checks). Returns its times; nothing of it reaches the history (the brain forgets a dropped turn)."""
    began = time.perf_counter()
    heard = ear.transcribe(half_clip) if half_clip else ""
    ears_s = time.perf_counter() - began
    stop, stats, wrote = threading.Event(), {}, []

    def think() -> None:
        try:
            for delta in mind.stream([*history], heard or "Hello.", context, stop, stats):
                wrote.append(delta)
        except MindError:
            stats["failed"] = True

    thread = threading.Thread(target=think, daemon=True)
    thread.start()
    thread.join(went_on_s)
    finished = not thread.is_alive()  # her whole reply written before he went on (no stop needed)
    stop.set()
    stopped = time.perf_counter()
    thread.join()
    return {"spec_heard": heard, "spec_ears_s": _r(ears_s), "spec_mind_s": _r(went_on_s),
            "spec_stop_landed_s": _r(time.perf_counter() - stopped), "spec_wrote": len(wrote),
            "spec_finished": finished}


def her_tail(voice: Any, last_reply: str, clip_s: float, start: str, read_ahead: Callable[[], None],
             stop: threading.Event, out: dict[str, Any]) -> Optional[threading.Thread]:
    """Her last reply's end, again (way "next"): from the moment it was written (t 0) the Watch plays her first sentence
    (made before t 0, as when it was handed over early) and her voice makes the later ones one after another; a later
    sentence that is not made when the one before has finished playing leaves a gap. The reading ahead starts at t 0
    ("written") or once her voice has been quiet PREREAD_IDLE_S ("voice"); it is stopped as his words reach her ears:
    after her audio, his clip and the Watch's wait. Returns the reader thread, or None when it never started."""
    sentences = [x.strip() for seg in parse_reply(last_reply) for x in SENTENCE_END.split(seg.text) if x and x.strip()]
    first = len(voice.speak(sentences[0])) / 24_000 if sentences else 0.0
    reader: Optional[threading.Thread] = None
    t0 = time.perf_counter()
    if start == "written":
        reader = threading.Thread(target=read_ahead, daemon=True)
        reader.start()
    made, audio = [], []
    for sentence in sentences[1:]:
        began = time.perf_counter()
        audio.append(len(voice.speak(sentence)) / 24_000)
        made.append((time.perf_counter() - t0, time.perf_counter() - began))
    play_end, gaps = first, []
    for (done, _took), length in zip(made, audio):
        gaps.append(max(0.0, done - play_end))
        play_end = max(done, play_end) + length
    voice_quiet = (made[-1][0] if made else 0.0) + PREREAD_IDLE_S
    heard_at = play_end + clip_s + WATCH_WAIT_S
    if start == "voice" and voice_quiet < heard_at:
        time.sleep(max(0.0, voice_quiet - (time.perf_counter() - t0)))
        reader = threading.Thread(target=read_ahead, daemon=True)
        reader.start()
    time.sleep(max(0.0, heard_at - (time.perf_counter() - t0)))
    stop.set()  # his clip reaches her ears: the gateway's activity hook stops it
    out.update(tail_sentences=len(made), tail_tts_s=_r(statistics.median([t for _d, t in made])) if made else None,
               tail_tts_worst_s=_r(max((t for _d, t in made), default=0.0)) if made else None,
               tail_gap_s=_r(sum(gaps)), tail_gap_worst_s=_r(max(gaps, default=0.0)),
               tail_audio_s=_r(play_end), ahead_began_s=_r(0.0 if start == "written" else voice_quiet) if reader else None,
               ahead_window_s=_r(heard_at - (0.0 if start == "written" else voice_quiet)) if reader else None)
    return reader


def breakdown(stats: dict[str, Any], first_token: Optional[float], handed: Optional[float],
              deltas: Optional[int]) -> dict[str, Any]:
    """Where her first word's wait goes, from Ollama's own counts: the tokens this Talk read (what the cache did not
    hold) and their time per token; the tokens she wrote before her first segment was handed over (one streamed
    piece is one token) and her writing speed."""
    # Ollama's prompt_eval_count was the whole prompt, cache included, on the Intel runner's Ollama (run 47284277246:
    # 2541 for a Talk that read 20); what llama-server read comes from its log (llama_log.py --first-sound)
    tokens, read_ns = stats.get("prompt_eval_count"), stats.get("prompt_eval_duration")
    out_tokens, eval_ns = stats.get("eval_count"), stats.get("eval_duration")
    return {"talk_read_tokens": tokens,
            "read_ms_per_token": round(read_ns / 1e6 / tokens, 1) if tokens and read_ns else None,
            "tokens_to_hand": deltas,
            "decode_tps": round(out_tokens / (eval_ns / 1e9), 2) if out_tokens and eval_ns else None,
            "decode_to_hand_s": _r(handed - first_token) if handed is not None and first_token is not None else None}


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
        clip_of: Callable[[str], bytes] = lambda text: b"", lead_s: float = LEAD_S, split_first: "bool | str" = True,
        recall_each_talk: bool = False, tails: Optional[tuple[str, ...]] = None,
        calls: Optional[list] = None, ways: tuple[str, ...] = WAYS,
        starts: tuple[str, ...] = ("voice",), listens: Optional[tuple[str, ...]] = None, guess_s: float = GUESS_S,
        went_on_s: float = WENT_ON_S, renice: Optional[Callable[[str], Optional[int]]] = None) -> list[dict[str, Any]]:
    """`rounds` rounds of HISTORY_TALKS; within a round each Talk has one way (`WAYS`) in turn, and the next round
    starts one way on, so every way meets every place in the conversation once in three rounds. The reading ahead
    before a Talk is at the last Talk's minute (the Talks are a minute apart). `tails`: the round's tail in turn
    (`set_tail`; old hands over at her closing quote), so a slow or noisy runner falls on both alike (Intel run
    47284277246: two passes one after the other differed by up to 8x per token read). `calls`: the mind's Ollama
    requests so far (`count_calls`); each row keeps the index of its Talk's own request, for llama_log.py's join.
    `listens`: listen-ahead's ways (`listen_of`), a round each in blocks of two; a new round adds the way "dropped".
    `renice(listen)`: sets her model server's niceness for the round and returns it (None: not set)."""
    rows = []
    clips = {text: clip_of(text) for text in HISTORY_TALKS}
    halves = {text: clip_of(first_half(text)) for text in HISTORY_TALKS} if listens and "new" in listens else {}
    for r in range(rounds):
        listen = listen_of(r, listens) if listens else "old"
        # a new round: two Talks after a dropped turn and two with none, so each block compares two against two
        mine = ways + ("dropped", "none", "dropped") if listen == "new" and listens and ways == WAYS else \
            (ways + ("dropped",) if listen == "new" and listens else ways)
        history: list[tuple[str, str]] = []
        nice = renice(listen) if renice else None
        base = datetime(2026, 12, 2, 21, 0) + timedelta(minutes=10 * r)
        last = ""
        tail = tails[r % len(tails)] if tails else None
        start = starts[r % len(starts)]
        if tail:
            set_tail(mind, tail)
        for i, text in enumerate(HISTORY_TALKS):
            clock[0] = base + timedelta(minutes=i)
            context = NOW_CONTEXT.replace("2026-12-02T21:00", clock[0].strftime("%Y-%m-%dT%H:%M"))
            if recall_each_talk and i % 2:
                context = context.replace(NOW_RECALL, OTHER_RECALL)
            way = mine[(i + r) % len(mine)]
            row = one_talk(ear, voice, mind, clips[text], history, context, way, last, lead_s, clock,
                           clock[0] - timedelta(minutes=1), split_first if tail != "old" else False, calls,
                           start, listen, guess_s, halves.get(text, b""), went_on_s)
            history.append((row["heard"] or text, row["reply"]))
            last = context
            rows.append({"round": r + 1, "talk": i + 1, "said": text, "clip_s": _seconds(clips[text]),
                         **({"tail": tail} if tail else {}), **({"block": r // 2 + 1} if listens else {}),
                         **({"nice": nice} if renice else {}), **row})
    return rows


def listen_of(r: int, listens: tuple[str, ...]) -> str:
    """Round r's listen-ahead way: blocks of two rounds, the order flipped every other block (old new, new old, ...),
    so a runner that slows or speeds up falls on both alike."""
    if len(listens) == 1:
        return listens[0]
    order = listens if (r // 2) % 2 == 0 else tuple(reversed(listens))
    return order[r % 2]


def first_half(text: str) -> str:
    """The words he says before his pause (way "dropped"): the first half of the line, at least one word."""
    words = text.split()
    return " ".join(words[: max(1, len(words) // 2)])


def set_tail(mind: OllamaMind, tail: str) -> None:
    """new: NEW_NOW with the whole block read ahead; old: as shipped before the first-word brief."""
    mind.persona.now_template, mind.preread_whole = (NEW_NOW, True) if tail == "new" else (OLD_NOW, False)


def count_calls(mind: OllamaMind) -> list:
    """Counts the mind's requests that reach llama-server as a task of their own (a chat with messages), in the order
    sent; one_talk keeps the index of its Talk's own. A load with no messages starts no task."""
    calls: list = []
    client = mind.ollama
    chat, post = client.chat, client._json

    def counted_chat(body: dict, *a: Any, **k: Any) -> Any:
        calls.append("chat")
        return chat(body, *a, **k)

    def counted_json(method: str, path: str, body: Optional[dict] = None, *a: Any, **k: Any) -> Any:
        if path == "/api/chat" and body and body.get("messages"):
            calls.append("json")
        return post(method, path, body, *a, **k)

    client.chat, client._json = counted_chat, counted_json
    return calls


def _med(rows: list[dict[str, Any]], key: Callable[[dict[str, Any]], Any]) -> Optional[float]:
    got = [v for v in (key(r) for r in rows) if v is not None]
    return round(statistics.median(got), 2) if got else None


def _nice_note(out: dict[str, Any]) -> str:
    """The model server's niceness by round (`--nice-new`), or that it was not set."""
    if out.get("nice_new") is None:
        return ""
    got = {(r.get("listen"), r.get("nice")) for r in out["rows"]}
    if any(nice is None for _, nice in got):
        return f"; her model's server at niceness {out['nice_new']} in new rounds: not measured (renice failed)"
    return "; her model's server at niceness " + ", ".join(f"{nice} in {listen} rounds" for listen, nice in sorted(got, key=str))


def report(out: dict[str, Any]) -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    rows = out["rows"]
    lines = [f"## Her first sound, with and without reading ahead{(' — ' + out['label']) if out.get('label') else ''}", "",
             f"{out['model']}, ears {out['ear']}, voice {out['voice']}; threads {out.get('threads') or 'Ollama default'}, "
             f"voice threads {out.get('voice_threads') or 'default'}; tail {out.get('tail') or 'old'}, first segment at "
             f"{ {'sentence': 'her first sentence', 'clause': 'her first clause'}.get(out.get('first'), 'her closing quote') }"
             f"{' (old rounds: her closing quote)' if out.get('tail') == 'both' else ''}"
             f"{', what she remembers changes every Talk' if out.get('recall_each_talk') else ''}; reading ahead in pieces of "
             f"{out.get('piece_tokens') or 'one request (no pieces)'}{' tokens' if out.get('piece_tokens') else ''}, "
             f"num_batch {out.get('num_batch') or 'Ollama default'}{_nice_note(out)}; her persona read {n((out.get('warm_up') or {}).get('read_s'))} s "
             f"for {n((out.get('warm_up') or {}).get('tokens'))} tokens ({n((out.get('warm_up') or {}).get('ms_per_token'))} ms per "
             "token: the runner's speed). Seconds; her reply's times count from when his words were heard. Reading ahead: none; before (it "
             f"finished before he spoke); during (he spoke {out.get('lead_s', LEAD_S)} s after it started, and it was "
             "stopped as his clip reached her ears). Before all of it the Watch waits 1.5 s of silence and a 0.3 s tail "
             "(not measured here).", "",
             "| round | Talk | reading ahead | its time | pieces | stop landed | ears | first token | prompt read | "
             "first sentence handed | voice for it | first sound | reply written | her audio | voice done | reading ahead "
             "starts vs her audio's end | first sentence |", "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        lines.append(f"| {r['round']} | {r['talk']} | {label(r)} | {n(r['ahead_s'])} | {n(r.get('ahead_pieces'))} | "
                     f"{n(r.get('stop_landed_s'))} | {n(r['stt_s'])} | {n(r['first_token_s'])} | "
                     f"{n(r['read_s'])} | {n(r['handed_s'])} | {n(r['tts_s'])} | {n(r['first_sound_s'])} | {n(r['written_s'])} | "
                     f"{n(r.get('audio_total_s'))} | {n(r.get('voice_done_s'))} | {n(r.get('ahead_after_audio_s'))} | "
                     f"{r['first_sentence'][:60]} |")
    lines += ["", "| reading ahead | Talks | its time | ears | first token | prompt read | ears + first token | first sound | "
              "ears + first sound | spread (min to max) |", "|---|---|---|---|---|---|---|---|---|---|"]
    whole: dict[str, Optional[float]] = {}
    for way, mine in _groups(rows):
        whole[way] = _med(mine, lambda r: None if r.get("first_sound_s") is None else r["stt_s"] + r["first_sound_s"])
        lines.append(f"| {way} | {len(mine)} | {n(_med(mine, lambda r: r.get('ahead_s')))} | {n(_med(mine, lambda r: r['stt_s']))} | "
                     f"{n(_med(mine, lambda r: r['first_token_s']))} | {n(_med(mine, lambda r: r['read_s']))} | "
                     f"{n(_med(mine, lambda r: None if r['first_token_s'] is None else r['stt_s'] + r['first_token_s']))} | "
                     f"{n(_med(mine, lambda r: r['first_sound_s']))} | {n(whole[way])} | {_spread(mine)} |")
    lines += ["", "Where the wait goes (medians): his ears; the tokens this Talk read after what the cache held, their time and "
              "ms per token; the tokens she wrote before her first segment was handed over and that time; her writing "
              "speed; her voice for the first sentence while the model writes on, and alone after.", "",
              "| reading ahead | ears | tokens read | read s | ms/token | tokens to handover | first token to handover | "
              "tokens/s | voice (during) | voice (alone) | between ears and model |", "|---|---|---|---|---|---|---|---|---|---|---|"]
    for way, mine in _groups(rows):
        lines.append("| " + " | ".join([way] + [n(_med(mine, lambda r, k=k: r.get(k))) for k in (
            "stt_s", "talk_read_tokens", "read_s", "read_ms_per_token", "tokens_to_hand", "decode_to_hand_s", "decode_tps",
            "tts_s", "tts_alone_s", "gap_s")]) + " |")
    for tail in _tails(rows):
        at = (tail + " ") if tail else ""
        none, before, during = (whole.get(at + w) for w in WAYS)
        if none is not None and before is not None and during is not None:
            lines += ["", f"Ears + first sound, medians{', tail ' + tail if tail else ''}: reading ahead finished "
                      f"{round(none - before, 2)} s sooner than none; a Talk during it {round(during - none, 2)} s later "
                      "than none (negative: sooner)."]
    nexts = [(name, mine) for name, mine in _groups(rows) if mine and mine[0]["way"] == "next"]
    if nexts:
        lines += ["", "Her voice while the reading ahead may run beside it (way next, medians; gaps: the Watch waiting for "
                  "a later sentence after the one before has played; spread of the worst gap): the later sentences she "
                  "made, the time to make one, her audio, the gaps, when the reading ahead began after her reply was "
                  "written and how long it had before his words reached her ears.", "",
                  "| way and start | Talks | later sentences | to make one (s) | worst one (s) | her audio (s) | gaps (s) | "
                  "worst gap (s, min to max) | Talks with a gap over 0.1 s | reading ahead began (s) | its time before him (s) |",
                  "|---|---|---|---|---|---|---|---|---|---|---|"]
        for name, mine in nexts:
            worst = [r["tail_gap_worst_s"] for r in mine if r.get("tail_gap_worst_s") is not None]
            lines.append(f"| {name} | {len(mine)} | " + " | ".join(n(_med(mine, lambda r, k=k: r.get(k))) for k in (
                "tail_sentences", "tail_tts_s", "tail_tts_worst_s", "tail_audio_s", "tail_gap_s", "tail_gap_worst_s"))
                + (f" ({min(worst)} to {max(worst)})" if worst else "")
                + f" | {sum(1 for w in worst if w > 0.1)} | {n(_med(mine, lambda r: r.get('ahead_began_s')))} | "
                f"{n(_med(mine, lambda r: r.get('ahead_window_s')))} |")
    if any("block" in r for r in rows):
        lines += ["", listen_report(rows)]
    landed = [r["stop_landed_s"] for r in rows if r.get("stop_landed_s") is not None]
    after = [r["ahead_after_audio_s"] for r in rows if r.get("ahead_after_audio_s") is not None]
    if landed:
        lines += ["", f"Stop landed (the reading ahead's thread returned after his clip reached her ears): median "
                  f"{round(statistics.median(landed), 2)} s, worst {max(landed)} s, of {len(landed)}."]
    if after:
        lines += ["", f"Her brain would start reading ahead {round(statistics.median(after), 2)} s after the end of her "
                  f"audio on the Watch, median (from {min(after)} to {max(after)}; negative: while the Watch still plays "
                  f"her voice), {sum(a < 0 for a in after)} of {len(after)} while it plays."]
    return "\n".join(lines) + "\n"


def listen_report(rows: list[dict[str, Any]]) -> str:
    """Listen-ahead, from his last word to her first sound: old and new compared only within a block (F-mind-06), per
    way; then a Talk right after a dropped speculative turn against one without (new rounds, within a block)."""
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    blocks = sorted({r["block"] for r in rows if "block" in r})
    lines = [f"### Listen-ahead: his last word to her first sound (old: ears at {WATCH_WAIT_S} s; new: ears at the "
             "provisional end, her voice held until the confirmed end)", "",
             "| block | way | old Talks | old median | new Talks | new median | sooner (old - new) | held (new, median) |",
             "|---|---|---|---|---|---|---|---|"]
    sooner: dict[str, list[float]] = {}
    for b in blocks:
        for way in WAYS:
            old = [r for r in rows if r.get("block") == b and r["way"] == way and r.get("listen") == "old"]
            new = [r for r in rows if r.get("block") == b and r["way"] == way and r.get("listen") == "new"]
            o, w = _med(old, lambda r: r.get("word_to_sound_s")), _med(new, lambda r: r.get("word_to_sound_s"))
            d = None if o is None or w is None else round(o - w, 2)
            if d is not None:
                sooner.setdefault(way, []).append(d)
            lines.append(f"| {b} | {way} | {len(old)} | {n(o)} | {len(new)} | {n(w)} | {n(d)} | "
                         f"{n(_med(new, lambda r: r.get('held_s')))} |")
    lines += ["", "| way | blocks | sooner, median of the blocks | worst block | bar |", "|---|---|---|---|---|"]
    for way in WAYS:
        got = sooner.get(way, [])
        med = round(statistics.median(got), 2) if got else None
        bar = ">= 1.0 s sooner" if way in ("none", "before") else "no worse (>= 0)"
        ok = None if med is None else (med >= 1.0 if way in ("none", "before") else med >= 0)
        lines.append(f"| {way} | {len(got)} | {n(med)} | {n(min(got) if got else None)} | {bar}: "
                     f"{ {True: 'met', False: 'missed', None: 'not measured'}[ok]} |")
    after: list[float] = []
    lines += ["", "A Talk right after a dropped speculative turn (her ears on the first half of his line, her mind for "
              f"the went-on time, stopped; his whole Talk at once), against a Talk without one, new rounds:", "",
              "| block | dropped Talks | their median | none Talks | its median | slower (dropped - none) | "
              "ears after a drop | ears, none | stop landed (median) |", "|---|---|---|---|---|---|---|---|---|"]
    for b in blocks:
        drop = [r for r in rows if r.get("block") == b and r["way"] == "dropped"]
        none = [r for r in rows if r.get("block") == b and r["way"] == "none" and r.get("listen") == "new"]
        d_, n_ = _med(drop, lambda r: r.get("word_to_sound_s")), _med(none, lambda r: r.get("word_to_sound_s"))
        diff = None if d_ is None or n_ is None else round(d_ - n_, 2)
        if diff is not None:
            after.append(diff)
        lines.append(f"| {b} | {len(drop)} | {n(d_)} | {len(none)} | {n(n_)} | {n(diff)} | "
                     f"{n(_med(drop, lambda r: r.get('stt_s')))} | {n(_med(none, lambda r: r.get('stt_s')))} | "
                     f"{n(_med(drop, lambda r: r.get('spec_stop_landed_s')))} |")
    med = round(statistics.median(after), 2) if after else None
    verdict = {True: 'met', False: 'missed', None: 'not measured'}
    every = None if not after else max(after) <= 0
    drops = [r for r in rows if r["way"] == "dropped"]
    nones = [r for r in rows if r["way"] == "none" and r.get("listen") == "new"]
    ears_d, ears_n = _med(drops, lambda r: r.get("stt_s")), _med(nones, lambda r: r.get("stt_s"))
    ears = None if ears_d is None or ears_n is None else round(ears_d - ears_n, 2)
    lines += ["", f"After a dropped turn, median of the blocks: {n(med)} s slower; in every block no slower (<= 0): "
              f"{verdict[every]} (worst block {n(max(after) if after else None)} s). His ears after a drop against a "
              f"Talk with none (new rounds, medians): {n(ears_d)} s against {n(ears_n)} s, {n(ears)} s more (bar <= 0.3: "
              f"{verdict[None if ears is None else ears <= 0.3]}). In life his second half lies between the drop and "
              "his whole Talk; here it does not (the worst case)."]
    return "\n".join(lines)


def _tails(rows: list[dict[str, Any]]) -> list[Optional[str]]:
    found = list(dict.fromkeys(r.get("tail") for r in rows))
    return found if len(found) > 1 else [None]


def label(r: dict[str, Any]) -> str:
    """A row's way, with its start when it is "next" ("next written"), after its tail when the rounds took tails in
    turn ("new next written")."""
    return " ".join(x for x in (r.get("tail"), r.get("listen") if "block" in r else None, r["way"],
                                r.get("start") if r["way"] == "next" else None) if x)


def _groups(rows: list[dict[str, Any]]) -> list[tuple[str, list[dict[str, Any]]]]:
    """One group per way (and start), or per tail and way when the rounds took tails in turn (`--tail both`)."""
    tails = _tails(rows)
    keyed = [dict(r, tail=None) if tails == [None] else r for r in rows]
    names = list(dict.fromkeys(label(r) for r in keyed))
    order = {w: i for i, w in enumerate(ALL_WAYS)}
    names.sort(key=lambda n: (tails.index(n.split()[0]) if tails != [None] else 0,
                              order.get(n.split()[1 if tails != [None] else 0], 9), n))
    return [(n, [r for r, k in zip(rows, keyed) if label(k) == n]) for n in names]


def _spread(rows: list[dict[str, Any]]) -> str:
    got = sorted(r["stt_s"] + r["first_sound_s"] for r in rows if r.get("first_sound_s") is not None)
    return f"{round(got[0], 2)} to {round(got[-1], 2)}" if got else "not measured"


def reniced_model(nice_new: int) -> Callable[[str], Optional[int]]:
    """Sets the niceness of her model's server (`ollama serve` and its runner) for a round: `nice_new` in new rounds, 0
    in old. Lowering it again needs root (`sudo -n`, as on a GitHub runner). Returns the niceness set, or None (not
    measured: no such process, or no sudo)."""
    def set_it(listen: str) -> Optional[int]:
        nice = nice_new if listen == "new" else 0
        found = subprocess.run(["pgrep", "-x", "ollama"], capture_output=True, text=True)
        pids = found.stdout.split() if found.returncode == 0 else []
        if not pids:
            return None
        done = subprocess.run(["sudo", "-n", "renice", str(nice), "-p", *pids], capture_output=True, text=True)
        return nice if done.returncode == 0 else None
    return set_it


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="first_sound")
    parser.add_argument("--ollama", default="http://127.0.0.1:11434")
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--ear", default="base.en")
    parser.add_argument("--rounds", type=int, default=3)
    parser.add_argument("--lead", type=float, default=LEAD_S, help="during: seconds from the reading ahead to his clip")
    parser.add_argument("--piece-tokens", type=int, default=None,
                        help="the reading ahead's pieces in tokens (default: the brain's); 0: one request")
    parser.add_argument("--num-batch", type=int, default=None, help="llama-server's batch (a load option; default Ollama's)")
    parser.add_argument("--threads", type=int, default=None, help="her model's num_thread (default: physical cores)")
    parser.add_argument("--voice-threads", type=int, default=None,
                        help="Kokoro ONNX's threads (AMIKA_BRAIN_VOICE_THREADS; default: onnxruntime's own)")
    parser.add_argument("--tail", choices=("new", "old", "both"), default="new",
                        help="new: NEW_NOW, the whole block read ahead, her first sentence handed over when whole; "
                             "old: as shipped before the first-word brief (OLD_NOW); both: old and new rounds in turn")
    parser.add_argument("--first", choices=("sentence", "clause", "quote"), default="sentence",
                        help="--tail new: her first segment handed over at the end of her first sentence (default), of "
                             "her first clause, or at her closing quote")
    parser.add_argument("--ways", choices=("three", "next"), default="three",
                        help="three: none, before, during in turn; next: he answers as soon as her audio ends")
    parser.add_argument("--start", choices=("voice", "written", "both"), default="voice",
                        help="way next: the reading ahead starts once her voice is quiet (her brain today), as soon as "
                             "her reply is written, or both in turn by round")
    parser.add_argument("--recall-each-talk", action="store_true",
                        help="what she remembers changes every Talk (the reading ahead's guess is always wrong)")
    parser.add_argument("--listen", choices=("old", "new", "both"), default="old",
                        help="listen-ahead: old (ears at the Watch's 1.8 s end), new (at the provisional end, voice "
                             "held), both (alternating blocks of two rounds; new rounds add the way 'dropped')")
    parser.add_argument("--guess", type=float, default=GUESS_S, help="new: his last word to her ears (s)")
    parser.add_argument("--went-on", type=float, default=WENT_ON_S, help="dropped: her mind's time before he goes on (s)")
    parser.add_argument("--nice-new", type=int, default=None,
                        help="new rounds: her model's server at this niceness (old rounds at 0; needs sudo)")
    parser.add_argument("--label", default="")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    from amika_brain.ears import Ear
    from amika_brain.hardware import physical_cores
    from amika_brain.voice import kokoro_torch_installed, load_kokoro
    from openamika_protocol.models import wav_bytes

    if args.voice_threads:
        import os

        os.environ["AMIKA_BRAIN_VOICE_THREADS"] = str(args.voice_threads)
    voice, ear = load_kokoro(), Ear(args.ear)
    voice.speak("Ready.")  # the first call warms up, as her voice server's does at start
    clip_of = lambda text: wav_bytes(voice.speak(text))  # noqa: E731
    ear.transcribe(clip_of("Hello."))
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(args.ollama, timeout_s=600), args.model, Persona(user_name="Sam", city="Larkhaven"),
                      num_ctx=args.num_ctx, keep_alive="-1", clock=lambda: clock[0])
    mind.num_thread = args.threads or physical_cores()
    tails = ("old", "new") if args.tail == "both" else (args.tail,)
    set_tail(mind, tails[0])
    if args.piece_tokens is not None:
        mind.preread_piece_tokens = args.piece_tokens or None
    mind.num_batch = args.num_batch
    calls = count_calls(mind)
    mind._warm_now(threading.Event(), lambda _line: None)
    out = {"model": args.model, "ear": args.ear, "voice": "Kokoro " + ("PyTorch" if kokoro_torch_installed() else "ONNX"),
           "warm_up": dict(mind.persona_read), "lead_s": args.lead, "label": args.label,
           "piece_tokens": mind.preread_piece_tokens, "num_batch": mind.num_batch, "threads": mind.num_thread,
           "voice_threads": args.voice_threads,
           "listen": args.listen, "guess_s": args.guess, "went_on_s": args.went_on, "nice_new": args.nice_new,
           "tail": args.tail, "recall_each_talk": args.recall_each_talk, "ways": args.ways, "start": args.start,
           "first": args.first if args.tail != "old" else "quote",
           "rows": run(ear, voice, mind, clock, args.rounds, clip_of, args.lead,
                       {"sentence": True, "clause": "clause", "quote": False}[args.first],
                       args.recall_each_talk, tails, calls, WAYS if args.ways == "three" else ("next",),
                       ("voice", "written") if args.start == "both" else (args.start,),
                       None if args.listen == "old" else (LISTENS if args.listen == "both" else (args.listen,)),
                       args.guess, args.went_on,
                       reniced_model(args.nice_new) if args.nice_new is not None else None)}
    out["calls"] = len(calls)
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
