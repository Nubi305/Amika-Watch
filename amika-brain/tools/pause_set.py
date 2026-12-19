"""Listen-ahead's pause set (docs/briefs/listen-ahead.md): made-up lines spoken by Kokoro's stock voices with room noise,
some finished and some with a pause mid-thought, run through the shipped turn-end logic and her real ears.

    python tools/pause_set.py make DIR                 # the clips (16 kHz PCM16) and DIR/manifest.json
    (cd AmikaCore && PAUSE_SET_DIR=DIR swift test --filter PauseSetReplay)   # the shipped VoiceActivity and
                                                       # SpeculativeTurn on every clip: DIR/swift.json
    python tools/pause_set.py judge DIR --ear base.en --summary FILE --json FILE

`make`: each line in each voice; a finished Talk is one line, a mid-thought Talk is its two halves with a pause of 0.4
to 1.4 s between them (`MID_PAUSES`); room noise under all of it (steady, a level per clip, `NOISE_PEAKS`). The truth
is where his last word ends (the clean speech's last sample over 2% of its peak). Never the user's voice or details:
the words are made up, the voices are Kokoro's stock voices (not hers).

`judge`, from swift.json (the Watch's end: VoiceActivity's 1.5 s of quiet and the 0.3 s stop tail; the iPhone's
SpeculativeTurn on the Watch's 0.2 s chunks, each judged when it is whole):
- his last word to her ears starting, finished Talks: the provisional start that was confirmed (bar: median <= 0.7 s),
  and as before (the confirmed end);
- early: listen-ahead would let her voice start before the Watch's confirmed end, or the turn that speaks holds less
  of him than the whole clip the Watch sends at that end (bar 0); counted apart: Talks the Watch's own 1.5 s end cuts
  inside his pause (old and new alike: today's rule, which item 1 keeps);
- wasted work: starts and drops per 100 Talks, and her ears' time on the dropped clips (the CPU they cost);
- her ears on the provisional clip against the whole clip (the turn that speaks was heard from the provisional clip).
Not measured: a real Watch microphone and its WatchConnectivity hop, the user's devices.
"""
from __future__ import annotations

import argparse
import io
import json
import statistics
import sys
import time
import wave
from pathlib import Path
from typing import Any, Optional

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

RATE = 16_000
CHUNK_S = 0.2  # the Watch's WC chunks (6400 bytes at 16 kHz)
LEAD_S, TAIL_S = 0.4, 2.4  # room noise before he speaks, and after (past the Watch's 1.5 s + 0.3 s)
VOICES = ("am_michael", "am_adam", "bm_george", "bf_emma")  # Kokoro's stock voices (none is hers)
NOISE_PEAKS = (120, 350, 700, 1000)  # 16-bit peaks of the room noise (VoiceActivity hears voice above 1500)
MID_PAUSES = (0.4, 0.6, 0.8, 1.0, 1.2, 1.4)

FINISHED = (
    "What time is it in Tokyo right now?", "Can you remind me to water the ferns tomorrow?", "I think I'll make soup tonight.",
    "Did the parcel from Brenholt ever arrive?", "Tell me something nice about rainy days.", "How long should I boil an egg?",
    "My train was late again this morning.", "Let's listen to something calm.", "What's on my list for Thursday?",
    "I finally finished that puzzle.", "Is it going to be cold on Saturday?", "Read me the last message from Tamsin.",
    "I'm going for a walk by the canal.", "Can you help me pick a name for the cat?", "That film was better than I expected.",
    "Remind me what we talked about yesterday.", "I need a recipe with lentils.", "How do you say thank you in Welsh?",
    "The neighbours are painting their fence blue.", "I'm a bit tired, honestly.", "Should I call Orrin back tonight?",
    "What's a good stretch for a stiff back?", "We won the quiz at the Fox and Kettle!", "Tell me a short story about a lighthouse.",
    "I can't find my blue scarf anywhere.", "How many steps did I do today?", "Wake me up at seven, please.",
    "Is the library open on Sundays?",
)
MID = (
    ("I was thinking...", "maybe we could go to the coast this weekend."), ("And, um,", "then we just walked home."),
    ("So the thing is,", "I never got the email from Pell."), ("Can you, uh,", "remind me about the dentist?"),
    ("I want to", "try that new bakery on Mill Lane."), ("Well,", "it depends on the weather really."),
    ("The plan was", "to leave at six, but nobody was ready."), ("Hmm,", "what did I need from the shop?"),
    ("My sister said", "she might visit in March."), ("If it rains,", "we'll just stay in and play cards."),
    ("I'm not sure", "whether to paint the hall green."), ("You know what,", "let's order noodles."),
    ("First I need to", "find the charger for my bike light."), ("Okay, so,", "the meeting moved to Friday."),
    ("I was going to say", "something about the garden, but I forgot."), ("Do you think", "the plums are ripe yet?"),
    ("When I got there,", "the shop had already closed."), ("Honestly,", "I could sleep for a week."),
    ("Could you tell me", "how far it is to Harlow Point?"), ("The best part was", "the cake at the end."),
    ("And then", "the dog stole a whole sandwich."), ("Let me think...", "Tuesday works better for me."),
    ("I need to", "call the garage about the brakes."), ("What if we", "made pancakes for dinner?"),
    ("Right, um,", "where did I leave my keys?"), ("So yesterday", "I saw a heron on the river."),
    ("Maybe", "I'll take the early bus."), ("The problem is,", "the printer only prints in pink."),
)

# review-53: a held-out set, written fresh after the main set's choices were made, in eight stock voices the main set
# does not use (and never hers, af_heart). Pauses 0.3 to 1.6 s. Some first halves read as finished sentences, so a
# rule that trusts the words is tested too. Each line in two voices: 48 finished and 48 mid-thought Talks.
HELD_VOICES = ("am_puck", "bf_isabella", "am_eric", "af_kore", "bm_lewis", "bf_alice", "am_liam", "bm_daniel")
HELD_PAUSES = (0.3, 0.5, 0.7, 0.9, 1.1, 1.3, 1.6)
HELD_FINISHED = (
    "Could you put the kettle on a timer for ten minutes?", "The swifts came back to the barn this week.",
    "What did the forecast say about the wind tonight?", "I'd like a quiet evening with a book.",
    "Remind me to post the birthday card for Ilse on Monday.", "How do I get candle wax out of a tablecloth?",
    "The bus driver waved at me again today.", "Play the album with the cello on the cover.",
    "Is there anything on my calendar after lunch?", "I burnt the toast, but the eggs were perfect.",
    "Tell me a fact about octopuses.", "My knee feels much better since the weekend.",
    "Which day is the recycling collected?", "We should plant the bulbs before the frost.",
    "Send a note to Corwin saying I'm running late.", "That was the longest queue I've ever stood in.",
    "How far is the moon, roughly?", "I've decided to learn the accordion.",
    "Can you read me tomorrow's first appointment?", "The cat has claimed the new laundry basket.",
    "Set an alarm for half past six.", "I think the shop on the corner is closing down.",
    "Why do onions make you cry?", "Thanks, that helped a lot.",
)
HELD_MID = (
    ("I went to the market.", "and then I bumped into Ferris by the fish stall."), ("So, um,", "the boiler is making that noise again."),
    ("The thing about Tuesdays is", "nobody ever answers the phone."), ("Can you find me a", "recipe that doesn't need an oven?"),
    ("I was going to ring Mags,", "but then it got too late."), ("Uh,", "what's the name of that river in the film?"),
    ("My brother and", "his kids are coming for lunch."), ("We could", "walk up to the old mill if it's dry."),
    ("If the parcel comes,", "just leave it by the shed."), ("It's funny,", "I dreamt about that exact bridge."),
    ("Before I forget,", "the plumber said Thursday morning."), ("What I really want is", "a week somewhere with no phone signal."),
    ("I finished the scarf.", "Well, almost, it still needs a fringe."), ("The thing is, the", "garden gate won't close properly."),
    ("Er,", "how many grams are in a cup of flour?"), ("Last night", "the fox was back in the garden."),
    ("So I told her", "we'd sort it out at the weekend."), ("Honestly, I", "don't mind which film we watch."),
    ("Could you check whether", "the pharmacy is open late?"), ("The best thing about autumn", "is the smell of the leaves."),
    ("I need to buy", "batteries, string and a lot of tea."), ("Okay.", "Let's try that again from the start."),
    ("When the snow comes,", "the whole valley goes quiet."), ("Because the car's in the garage,", "I'm taking the train."),
)


# ------------------------------------------------------------------------------------------------ make
def _stock_voice():
    """Kokoro ONNX (her pinned model) speaking as a stock voice: `speak(text, name) -> float32 at 24 kHz`."""
    from huggingface_hub import hf_hub_download

    from amika_brain import onnx_voice

    voice = onnx_voice.OnnxVoice()
    styles: dict[str, np.ndarray] = {}

    def speak(text: str, name: str) -> np.ndarray:
        if name not in styles:
            path = hf_hub_download(onnx_voice.REPO, f"voices/{name}.bin", revision=onnx_voice.REV)
            styles[name] = np.fromfile(path, dtype=np.float32).reshape(-1, 1, 256)
        saved = voice.styles
        voice.styles = {tone: styles[name] for tone in saved}
        try:
            return np.asarray(voice.speak(text), dtype=np.float32)
        finally:
            voice.styles = saved

    return speak


def to_16k(audio: np.ndarray, rate: int = 24_000) -> np.ndarray:
    n = int(len(audio) * RATE / rate)
    return np.interp(np.arange(n) * rate / RATE, np.arange(len(audio)), audio).astype(np.float32)


def speech_end(clean: np.ndarray) -> float:
    """Seconds into `clean` where its last sample over 2% of its peak is."""
    loud = np.nonzero(np.abs(clean) > 0.02 * float(np.max(np.abs(clean)) or 1.0))[0]
    return (int(loud[-1]) + 1) / RATE if len(loud) else 0.0


def build(halves: list[np.ndarray], pause_s: float, noise_peak: int, seed: int) -> tuple[np.ndarray, float, list[float]]:
    """One Talk at 16 kHz int16: noise, his speech (the halves with `pause_s` between), noise. Returns the PCM, where
    his last word ends, and where each half's speech ends (seconds)."""
    rng = np.random.default_rng(seed)
    parts, at, ends = [np.zeros(int(LEAD_S * RATE), np.float32)], LEAD_S, []
    for i, half in enumerate(halves):
        level = 0.55 / (float(np.max(np.abs(half))) or 1.0)  # speech peaks near 18,000 of 32,767
        trimmed = half[: int(speech_end(half) * RATE) + int(0.02 * RATE)] * level
        parts.append(trimmed)
        at += len(trimmed) / RATE
        ends.append(round(at - 0.02, 3))
        if i < len(halves) - 1:
            parts.append(np.zeros(int(pause_s * RATE), np.float32))
            at += pause_s
    parts.append(np.zeros(int(TAIL_S * RATE), np.float32))
    signal = np.concatenate(parts)
    noise = rng.normal(0, 1, len(signal)).astype(np.float32)
    noise *= (noise_peak / 32_767) / (float(np.max(np.abs(noise))) or 1.0)
    hum = (noise_peak / 32_767) * 0.3 * np.sin(2 * np.pi * 50 * np.arange(len(signal)) / RATE).astype(np.float32)
    pcm = np.clip((signal + noise + hum) * 32_767, -32_768, 32_767).astype("<i2")
    return pcm, ends[-1], ends


def held_out_talks() -> list[dict[str, Any]]:
    """review-53's held-out set (no audio): each line in two of HELD_VOICES; 48 finished, 48 mid-thought."""
    out = []
    n = len(HELD_VOICES)
    for i, line in enumerate(HELD_FINISHED):
        for j in range(2):
            voice = HELD_VOICES[(2 * i + j) % n]
            out.append({"name": f"hfin-{i:02d}-{voice}", "kind": "finished", "halves": [line], "voice": voice, "pause_s": 0.0,
                        "noise_peak": NOISE_PEAKS[(i + j) % len(NOISE_PEAKS)]})
    for i, (a, b) in enumerate(HELD_MID):
        for j in range(2):
            voice = HELD_VOICES[(2 * i + j + 1) % n]
            out.append({"name": f"hmid-{i:02d}-{voice}", "kind": "mid", "halves": [a, b], "voice": voice,
                        "pause_s": HELD_PAUSES[(2 * i + j) % len(HELD_PAUSES)],
                        "noise_peak": NOISE_PEAKS[(i + 2 * j + 1) % len(NOISE_PEAKS)]})
    return out


def talks(held_out: bool = False) -> list[dict[str, Any]]:
    """Every Talk of the set (no audio): name, kind, words, voice, pause, noise."""
    if held_out:
        return held_out_talks()
    out = []
    for i, line in enumerate(FINISHED):
        for j, voice in enumerate(VOICES):
            out.append({"name": f"fin-{i:02d}-{voice}", "kind": "finished", "halves": [line], "voice": voice, "pause_s": 0.0,
                        "noise_peak": NOISE_PEAKS[(i + j) % len(NOISE_PEAKS)]})
    for i, (a, b) in enumerate(MID):
        for j, voice in enumerate(VOICES):
            out.append({"name": f"mid-{i:02d}-{voice}", "kind": "mid", "halves": [a, b], "voice": voice,
                        "pause_s": MID_PAUSES[(i + j) % len(MID_PAUSES)], "noise_peak": NOISE_PEAKS[(i + 2 * j) % len(NOISE_PEAKS)]})
    return out


def make(folder: Path, speak=None, held_out: bool = False) -> dict[str, Any]:
    speak = speak or _stock_voice()
    folder.mkdir(parents=True, exist_ok=True)
    rows = []
    for seed, talk in enumerate(talks(held_out)):
        halves = [to_16k(speak(text, talk["voice"])) for text in talk["halves"]]
        pcm, end, ends = build(halves, talk["pause_s"], talk["noise_peak"], seed)
        (folder / f"{talk['name']}.pcm").write_bytes(pcm.tobytes())
        rows.append({**talk, "text": " ".join(talk["halves"]), "speech_end_s": end, "half_ends_s": ends,
                     "seconds": round(len(pcm) / RATE, 3)})
    manifest = {"rate": RATE, "chunk_s": CHUNK_S, "talks": rows}
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
    return manifest


# ------------------------------------------------------------------------------------------------ turns
SLICE_S = 0.05  # PhoneSpeechEnd.slice: the iPhone reads the Watch's audio in these
VOICE_PEAK = 1_500  # VoiceActivity.voicePeak
ASK_AFTER_S = 0.2  # TurnEnd.askAfter: Smart Turn is asked once per pause this long


def pauses(pcm: np.ndarray) -> list[int]:
    """The slice indices where TurnEnd asks: once per pause after voice, at its 0.2 s of quiet (the 4th quiet slice),
    as AmikaCore's TurnEnd reads the same slices. Asks past the turn's end are harmless: the replay looks up only
    the ones it makes."""
    step = int(RATE * SLICE_S)
    need = round(ASK_AFTER_S / SLICE_S)
    out, heard, quiet = [], False, 0
    for i in range(len(pcm) // step + (1 if len(pcm) % step else 0)):
        piece = pcm[i * step:(i + 1) * step]
        if int(np.max(np.abs(piece.astype(np.int32)))) > VOICE_PEAK:
            heard, quiet = True, 0
            continue
        if heard:
            quiet += 1
            if quiet == need:
                out.append(i)
    return out


def turns(folder: Path, model=None) -> dict[str, Any]:
    """Smart Turn's P(done) at every pause TurnEnd asks at, on the turn's audio from its start to that slice's end:
    DIR/smart_turn.json for the replay, with the model's time per call."""
    from amika_brain import smart_turn

    model = model or smart_turn.SmartTurn()
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    step = int(RATE * SLICE_S)
    out: dict[str, Any] = {"model": f"{smart_turn.REPO}@{smart_turn.REV}/{smart_turn.FILE}", "done_above": smart_turn.DONE_ABOVE,
                           "slice_s": SLICE_S, "talks": {}}
    times = []
    for talk in manifest["talks"]:
        pcm = np.frombuffer((folder / f"{talk['name']}.pcm").read_bytes(), dtype="<i2")
        asks = []
        for i in pauses(pcm):
            p = model.probability(pcm[: (i + 1) * step].astype(np.float32) / 32_768.0)
            times.append(model.last_s)
            asks.append({"slice": i, "p": round(p, 4), "model_s": round(model.last_s, 4)})
        out["talks"][talk["name"]] = asks
    out["calls"] = len(times)
    out["model_median_s"] = _med(times)
    out["model_p90_s"] = round(float(np.percentile(times, 90)), 4) if times else None
    (folder / "smart_turn.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    return out


# ------------------------------------------------------------------------------------------------ listen
# Take 3: voice by Silero's probability through two thresholds (AmikaCore SpeechHysteresis, PhoneSpeechEnd.listening).
WINDOW_S = 512 / RATE  # one Silero window, 32 ms
ONSET, OFFSET, MIN_SPEECH_S = 0.5, 0.35, 0.25  # SpeechHysteresis.Config: Silero's preset in speech-core
LISTEN_ASK_AFTER_S = 0.15  # PhoneSpeechEnd.listeningAsksAfter (Silero hears speech end about 60 ms later)


def voiced(probs: list[float]) -> list[bool]:
    """Voice after each window, as SpeechHysteresis with no minimum silence: speech needs `MIN_SPEECH_S` at or above
    the offset, starting at or above the onset; a pause opens below the offset and closes at the onset again."""
    out, state, since = [], "silence", 0.0
    for i, p in enumerate(probs):
        p = p if np.isfinite(p) else 0.0
        start, end = i * WINDOW_S, (i + 1) * WINDOW_S
        if state == "silence" and p >= ONSET:
            state, since = "pending", start
        elif state == "pending" and p < OFFSET:
            state = "silence"
        elif state == "speech" and p < OFFSET:
            state = "pause"
        elif state == "pause" and p >= ONSET:
            state = "speech"
        if state == "pending" and end - since >= MIN_SPEECH_S - 1e-9:
            state = "speech"
        out.append(state == "speech")
    return out


def listen_pauses(probs: list[float], ask_after: float = LISTEN_ASK_AFTER_S) -> list[int]:
    """The windows where TurnEnd asks: once per pause, at the first window ending `ask_after` after the last voiced
    window's end."""
    out, last, asked = [], None, False
    for i, v in enumerate(voiced(probs)):
        end = (i + 1) * WINDOW_S
        if v:
            last, asked = end, False
        elif last is not None and not asked and end - last >= ask_after - 1e-9:
            asked = True
            out.append(i)
    return out


def listen(folder: Path, vad=None, model=None, ask_after: float = LISTEN_ASK_AFTER_S, out: str = "smart_turn_listen.json") -> dict[str, Any]:
    """Silero's probability for every window of every Talk (DIR/silero.json) and Smart Turn's answer at each pause
    the two-threshold rule asks at (DIR/smart_turn_listen.json, keyed by the audio's end sample)."""
    from amika_brain import silero, smart_turn

    vad = vad or silero.Silero()
    model = model or smart_turn.SmartTurn()
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    probs: dict[str, list[float]] = {}
    answers: dict[str, Any] = {"model": f"{smart_turn.REPO}@{smart_turn.REV}/{smart_turn.FILE}",
                               "vad": f"silero-vad {silero.VERSION} {silero.MEMBER}", "talks": {}}
    vad_times, times = [], []
    for talk in manifest["talks"]:
        pcm = np.frombuffer((folder / f"{talk['name']}.pcm").read_bytes(), dtype="<i2")
        t0 = time.perf_counter()
        p = vad.probabilities(pcm)
        if p:
            vad_times.append((time.perf_counter() - t0) / len(p))
        probs[talk["name"]] = [round(v, 5) for v in p]
        asks = []
        for i in listen_pauses(probs[talk["name"]], ask_after):
            end = (i + 1) * 512
            got = model.probability(pcm[:end].astype(np.float32) / 32_768.0)
            times.append(model.last_s)
            asks.append({"end": end, "p": round(got, 4), "model_s": round(model.last_s, 4)})
        answers["talks"][talk["name"]] = asks
    (folder / "silero.json").write_text(json.dumps({"vad": answers["vad"], "sha256": silero.SHA256, "window": 512,
                                                    "talks": probs}), encoding="utf-8")
    answers["calls"] = len(times)
    answers["model_median_s"] = _med(times)
    answers["vad_window_median_s"] = round(float(np.median(vad_times)), 6) if vad_times else None
    answers["ask_after_s"] = ask_after
    (folder / out).write_text(json.dumps(answers, indent=1), encoding="utf-8")
    return answers


# ------------------------------------------------------------------------------------------------ judge
# ------------------------------------------------------------------------------------------------ heard (option c)
GUESS_S = 0.5  # VoiceActivity.pauseToGuess: listen-ahead hears the clip so far at this much quiet


def guesses(pcm: np.ndarray) -> list[float]:
    """The times the Watch's VoiceActivity guesses a pause (0.05 s slices, voice above VOICE_PEAK, 0.5 s of quiet),
    each once per pause, as AmikaCore does (audio time, rounded to the ms)."""
    out, heard, last, guessed, t = [], False, 0.0, False, 0.0
    step = int(SLICE_S * RATE)
    for i in range(0, len(pcm), step):
        piece = pcm[i:i + step]
        t += len(piece) / RATE
        if int(np.max(np.abs(piece.astype(np.int32)))) > VOICE_PEAK:
            heard, last, guessed = True, t, False
        elif heard and not guessed and t - last >= GUESS_S - 1e-9:
            guessed = True
            out.append(round(t, 3))
    return out


def heard(folder: Path, ear, out: str = "heard.json") -> dict[str, Any]:
    """review-53 option (c): her ears on the clip so far at each pause guess (what listen-ahead hears there), for the
    Swift replay of ThoughtEnd (PauseSetReplayTests, PAUSE_SET_HEARD). Writes DIR/heard.json."""
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    got: dict[str, Any] = {"ear": getattr(ear, "name", ""), "talks": {}}
    times = []
    for talk in manifest["talks"]:
        pcm = np.frombuffer((folder / f"{talk['name']}.pcm").read_bytes(), dtype="<i2")
        rows = []
        for at in guesses(pcm):
            began = time.perf_counter()
            text = ear.transcribe(wav(pcm[: int(round(at * RATE))].tobytes()))
            times.append(time.perf_counter() - began)
            rows.append({"at_ms": int(round(at * 1000)), "heard": text})
        got["talks"][talk["name"]] = rows
    got["ears_median_s"] = _med(times)
    (folder / out).write_text(json.dumps(got, indent=1), encoding="utf-8")
    return got


def wav(pcm: bytes) -> bytes:
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm)
    return out.getvalue()


def _words(text: str) -> list[str]:
    return [w for w in "".join(c.lower() if c.isalnum() or c.isspace() else " " for c in text).split()]


def judge(manifest: dict[str, Any], replay: dict[str, Any], ear=None, pcm_of=None, ahead_bar: float = 0.7,
          cut_bar: Optional[int] = None) -> dict[str, Any]:
    """The bars from the manifest (the truth), swift.json (what the shipped logic did) and, with `ear`, her ears."""
    by_name = {r["name"]: r for r in replay["talks"]}
    rows = []
    for talk in manifest["talks"]:
        got = by_name.get(talk["name"])
        if got is None:
            continue
        acts = got["actions"]
        confirm = next((a for a in acts if a["kind"] == "confirm"), None)
        started = {a["attempt"]: a for a in acts if a["kind"] == "start"}
        held = started.get(confirm["attempt"]) if confirm else None
        clip_end = held["chunks"] * manifest["chunk_s"] if held else None
        row = {"name": talk["name"], "kind": talk["kind"], "end_s": talk["speech_end_s"],
               "final_s": got["final_s"], "starts": len(started), "drops": sum(a["kind"] == "drop" for a in acts),
               "confirmed": confirm is not None, "whole": any(a["kind"] == "sendWhole" for a in acts),
               "ears_at_s": held["at_s"] if held else None,
               # her ears start on the held clip, or on the whole clip when it comes (sendWhole): voice-turns ends
               # some turns sooner than any provisional start, so those count too (listen-ahead's had none)
               "ahead_s": round((held["at_s"] if held else got["final_s"]) - talk["speech_end_s"], 3),
               "before_s": round(got["final_s"] - talk["speech_end_s"], 3),
               # the Watch's own end (1.5 s of quiet) came inside his pause: today's rule cut him off, old and new alike
               "cut_as_before": got["final_s"] < talk["speech_end_s"],
               # listen-ahead made it worse: her voice could start before the Watch's confirmed end, or the turn that
               # speaks holds less of him than the whole clip the Watch sends at that end
               "early": bool(confirm and (confirm["at_s"] < got["final_s"] - 1e-6
                                          or clip_end < _heard_end(talk, got["final_s"]) - 1e-6))}
        if ear is not None and pcm_of is not None:
            whole = pcm_of(talk["name"])
            if held:
                began = time.perf_counter()
                row["heard_ahead"] = ear.transcribe(wav(whole[: int(held["chunks"] * manifest["chunk_s"] * RATE) * 2]))
                row["ears_s"] = round(time.perf_counter() - began, 3)
            row["heard_whole"] = ear.transcribe(wav(whole[: int(got["final_s"] * RATE) * 2]))
            wasted = 0.0
            for attempt, start in started.items():
                if held is None or attempt != held["attempt"]:
                    began = time.perf_counter()
                    ear.transcribe(wav(whole[: int(start["chunks"] * manifest["chunk_s"] * RATE) * 2]))
                    wasted += time.perf_counter() - began
            row["wasted_ears_s"] = round(wasted, 3)
            if held:
                row["same_words"] = _words(row["heard_ahead"]) == _words(row["heard_whole"])
        rows.append(row)
    return {"rows": rows, **summary(rows, ahead_bar, cut_bar)}


def _heard_end(talk: dict[str, Any], final_s: float) -> float:
    """Where his speech ends inside the clip the Watch sends at `final_s` (the whole clip, as before)."""
    ends = [e for e in talk.get("half_ends_s", [talk["speech_end_s"]]) if e <= final_s]
    return max(ends) if ends else min(talk["speech_end_s"], final_s)


def _med(values) -> Optional[float]:
    got = [v for v in values if v is not None]
    return round(statistics.median(got), 3) if got else None


def summary(rows: list[dict[str, Any]], ahead_bar: float = 0.7, cut_bar: Optional[int] = None) -> dict[str, Any]:
    fin = [r for r in rows if r["kind"] == "finished"]
    mid = [r for r in rows if r["kind"] == "mid"]
    talks_n = len(rows) or 1
    ahead = _med(r["ahead_s"] for r in fin)
    out = {
        "finished": len(fin), "mid": len(mid),
        "ahead_median_s": ahead, "ahead_worst_s": max((r["ahead_s"] for r in fin if r["ahead_s"] is not None), default=None),
        "before_median_s": _med(r["before_s"] for r in fin),
        "finished_confirmed": sum(r["confirmed"] for r in fin),
        "early": sum(r["early"] for r in rows),
        "cut_as_before": sum(r.get("cut_as_before", False) for r in rows),
        "starts_per_100": round(100 * sum(r["starts"] for r in rows) / talks_n, 1),
        "drops_per_100": round(100 * sum(r["drops"] for r in rows) / talks_n, 1),
        "mid_drops": sum(r["drops"] for r in mid),
        "wasted_ears_s_per_100": (round(100 * sum(r.get("wasted_ears_s", 0.0) for r in rows) / talks_n, 2)
                                  if any("wasted_ears_s" in r for r in rows) else None),
        "ears_ahead_median_s": _med(r.get("ears_s") for r in rows),
        "same_words": sum(1 for r in rows if r.get("same_words")) if any("same_words" in r for r in rows) else None,
        "compared": sum(1 for r in rows if "same_words" in r),
    }
    out["ahead_bar_s"] = ahead_bar
    out["bar_ahead"] = None if ahead is None else ahead <= ahead_bar + 1e-9
    out["cut_bar"] = cut_bar
    out["bar_cut"] = None if cut_bar is None else out["cut_as_before"] <= cut_bar
    out["bar_early"] = out["early"] == 0
    return out


def report(out: dict[str, Any], label: str = "") -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    verdict = {True: "met", False: "missed", None: "not measured"}
    cut_bar_text = "" if out.get("cut_bar") is None else f" (bar <= {out['cut_bar']})"
    cut_verdict = "" if out.get("cut_bar") is None else f": {verdict[out['bar_cut']]}"
    lines = [f"## Listen-ahead pause set{(' (' + label + ')') if label else ''}", "",
             f"{out['finished']} finished Talks and {out['mid']} with a pause mid-thought (0.4 to 1.4 s); Kokoro stock "
             "voices, room noise. The shipped VoiceActivity and SpeculativeTurn (swift test), her ears on each clip.", "",
             "| measure | value |", "|---|---|",
             f"| his last word to her ears, median (bar <= {out.get('ahead_bar_s', 0.7)} s) | {n(out['ahead_median_s'])} s: "
             f"{verdict[out['bar_ahead']]} |",
             f"| ... worst | {n(out['ahead_worst_s'])} s |",
             f"| ... to the confirmed end (her voice may start), median | {n(out['before_median_s'])} s |",
             f"| finished Talks confirmed from the provisional start | {out['finished_confirmed']} of {out['finished']} |",
             f"| her voice would start early or over him (bar 0) | {out['early']}: {verdict[out['bar_early']]} |",
             f"| cut off inside his pause (the turn ended before his last word){cut_bar_text} | {out['cut_as_before']}"
             f"{cut_verdict} |",
             f"| provisional starts per 100 Talks | {out['starts_per_100']} |",
             f"| dropped (he went on) per 100 Talks | {out['drops_per_100']} |",
             f"| her ears on dropped clips, seconds per 100 Talks | {n(out['wasted_ears_s_per_100'])} |",
             f"| her ears on the provisional clip, median | {n(out['ears_ahead_median_s'])} s |",
             f"| same words from the provisional clip as from the whole clip | {n(out['same_words'])} of {out['compared']} |",
             "", "Not measured: a real Watch microphone and its WatchConnectivity hop to the iPhone, the user's devices; "
             "her brain's time on dropped turns (the Intel job measures it)."]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="pause_set")
    sub = parser.add_subparsers(dest="what", required=True)
    m = sub.add_parser("make")
    m.add_argument("folder")
    m.add_argument("--held-out", action="store_true", help="review-53's held-out set (HELD_*), not the main set")
    j = sub.add_parser("judge")
    j.add_argument("folder")
    j.add_argument("--ear", default="", help="her ears (faster-whisper model); empty: the timing only")
    j.add_argument("--label", default="")
    j.add_argument("--summary")
    j.add_argument("--json")
    j.add_argument("--replay", default="swift.json", help="the replay's file in DIR: swift.json (today's turn end) or "
                   "swift-turns.json (end of turn by meaning)")
    j.add_argument("--ahead-bar", type=float, default=0.7)
    j.add_argument("--cut-bar", type=int, default=None)
    t = sub.add_parser("turns")
    t.add_argument("folder")
    he = sub.add_parser("heard", help="her ears on the clip so far at each pause guess (option c)")
    he.add_argument("folder")
    he.add_argument("--ear", default="base.en")
    li = sub.add_parser("listen", help="Silero's probabilities and Smart Turn at the two-threshold pauses")
    li.add_argument("folder")
    li.add_argument("--ask-after", type=float, default=LISTEN_ASK_AFTER_S)
    li.add_argument("--out", default="smart_turn_listen.json")
    args = parser.parse_args(argv)
    folder = Path(args.folder)
    if args.what == "make":
        got = make(folder, held_out=args.held_out)
        print(f"{len(got['talks'])} Talks in {folder}")
        return 0
    if args.what == "turns":
        got = turns(folder)
        print(f"Smart Turn asked {got['calls']} times; model median {got['model_median_s']} s, p90 {got['model_p90_s']} s")
        return 0
    if args.what == "heard":
        from amika_brain.ears import Ear

        got = heard(folder, Ear(args.ear))
        print(f"heard {sum(len(v) for v in got['talks'].values())} pauses; ears median {got['ears_median_s']} s")
        return 0
    if args.what == "listen":
        got = listen(folder, ask_after=args.ask_after, out=args.out)
        print(f"Smart Turn asked {got['calls']} times at two-threshold pauses; model median {got['model_median_s']} s; "
              f"Silero median {got['vad_window_median_s']} s per 32 ms window")
        return 0
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    replay = json.loads((folder / args.replay).read_text(encoding="utf-8"))
    ear = None
    if args.ear:
        from amika_brain.ears import Ear

        ear = Ear(args.ear)
    out = judge(manifest, replay, ear, lambda name: (folder / f"{name}.pcm").read_bytes(), args.ahead_bar, args.cut_bar)
    text = report(out, args.label)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        Path(args.json).write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0 if out["bar_early"] and out["bar_cut"] is not False else 3


if __name__ == "__main__":
    sys.exit(main())
