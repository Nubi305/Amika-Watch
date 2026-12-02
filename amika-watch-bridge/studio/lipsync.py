"""`amika-studio lipsync`: the uLipSync vowel profile calibrated from her voice (D-32; docs/REUSE.md section 1 item 4).

The alive runtime (branch claude/v15-alive, AmikaCore ULipSync.swift + LipSync.swift) moves her mouth by matching the
12 MFCCs of the audio being played against a per-voice profile of A, I, U, E, O and N. This job makes that profile
from her own voice and writes it as the runtime's `LipSyncProfile` Codable JSON:

    {"name": ..., "entries": [{"phoneme": "A", "mfcc": [12 numbers]}, ...], "means": [12], "standardDeviations": [12]}

How: she says one held vowel per line ("ああああ。" ... "んんんん。"); every line is a known vowel, so no transcript
alignment is needed. Her audio goes through the runtime's exact front end (24 kHz mono, pair-averaged to 12 kHz, a
512-sample frame every 10 ms centred on a 30 ms RMS window), the loud, steady middle of each line is kept, and each
vowel's average MFCC is its entry, standardized like LipSyncProfile.default. The MFCC is a numpy port of
ULipSync.Plan, checked against values the Swift code computed (tests/fixtures/studio_mfcc_swift.json).

Sources of her voice, in order of preference: her voice server on this PC (OpenAmika, GPU), the Genie CPU fallback
made by `amika-studio voice`, or WAV files the user gives (a.wav ... n.wav). `--source synthetic` is the stand-in
used in CI and dry runs: source-filter vowels, not anyone's voice. Her audio never leaves the PC; the profile (12
numbers per vowel) is written to the output folder, and the user copies it into the private asset catalog.
"""
from __future__ import annotations

import asyncio
import io
import json
import math
import uuid
import wave
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Optional, Sequence

import numpy as np

from .common import Out, StudioError, atomic_write_json

# ------------------------------------------------------------------------------------------- uLipSync port
MFCC_COUNT = 12
MEL_CHANNELS = 30
FRAME_SAMPLES = 512
RATE = 12_000.0  # analysis rate: the runtime pair-averages her 24 kHz voice
HOP = 120  # 10 ms at 12 kHz
WINDOW = 360  # 30 ms RMS window
GATE_DB = -45.0  # LipSyncAnalyzer.gateDB
PHONEMES = ("A", "I", "U", "E", "O", "N")


def to_mel(hz: float) -> float:
    return 1127.0 * math.log(hz / 700.0 + 1.0)


def to_hz(mel: float) -> float:
    return 700.0 * (math.exp(mel / 1127.0) - 1.0)


class Plan:
    """ULipSync.Plan in numpy: Hamming window (N-1 denominator), pre-emphasis 0.97, peak normalisation, |FFT|,
    uLipSync's triangular mel filters each divided by half their width, 10 log10, DCT-II coefficients 1...12."""

    def __init__(self, size: int = FRAME_SAMPLES, sample_rate: float = RATE) -> None:
        self.size = size
        n = 1
        while n < size:
            n <<= 1
        self.fft_size = n
        self.window = 0.54 - 0.46 * np.cos(2 * np.pi * np.arange(size) / (size - 1))
        f_max = sample_rate / 2
        df = f_max / (n // 2)
        d_mel = to_mel(f_max) / (MEL_CHANNELS + 1)
        bank = np.zeros((MEL_CHANNELS, n))
        for c in range(MEL_CHANNELS):
            f_begin, f_center, f_end = to_hz(d_mel * c), to_hz(d_mel * (c + 1)), to_hz(d_mel * (c + 2))
            i_begin = int(math.ceil(f_begin / df))
            i_center = int(round_half_away(f_center / df))
            i_end = min(int(math.floor(f_end / df)), n - 1)
            for i in range(i_begin + 1, i_end + 1):
                f = df * i
                a = (f - f_begin) / (f_center - f_begin) if i < i_center else (f_end - f) / (f_end - f_center)
                bank[c, i] = a / ((f_end - f_begin) * 0.5)
        self.bank = bank
        a = math.pi / MEL_CHANNELS
        self.dct = np.array([[math.cos((j + 0.5) * i * a) for j in range(MEL_CHANNELS)] for i in range(1, MFCC_COUNT + 1)])

    def mfcc(self, frame: np.ndarray) -> np.ndarray:
        x = np.asarray(frame, dtype=np.float64)
        data = np.empty(self.size)
        data[0] = x[0] * self.window[0]
        data[1:] = (x[1:] - 0.97 * x[:-1]) * self.window[1:]
        peak = float(np.max(np.abs(data)))
        if peak > 1e-9:
            data = data / peak
        spectrum = np.abs(np.fft.fft(data, self.fft_size))
        mel = self.bank @ spectrum
        log_mel = 10.0 * np.log10(np.maximum(mel, 1e-12))
        return self.dct @ log_mel


def round_half_away(x: float) -> float:
    """Swift's `.rounded()` (to nearest, ties away from zero), unlike Python's banker's round()."""
    return math.floor(x + 0.5) if x >= 0 else -math.floor(-x + 0.5)


DEFAULT_PLAN = Plan()


def downsample_pairs(pcm24: np.ndarray) -> np.ndarray:
    """24 kHz -> 12 kHz by averaging pairs, as LipSyncAnalyzer does (an odd last sample is dropped)."""
    x = np.asarray(pcm24, dtype=np.float64)
    usable = len(x) // 2 * 2
    return (x[:usable:2] + x[1:usable:2]) / 2


def analysis_frames(pcm24_int16: np.ndarray, plan: Plan = DEFAULT_PLAN) -> tuple[np.ndarray, np.ndarray]:
    """For each 10 ms hop: (level in dBFS of the 30 ms window, the 12 MFCCs of the 512 frame centred on it)."""
    x = downsample_pairs(np.asarray(pcm24_int16, dtype=np.float64) / 32768.0)
    half = FRAME_SAMPLES // 2
    padded = np.concatenate([np.zeros(half), x, np.zeros(half)])
    levels, coeffs = [], []
    start = 0
    while start + WINDOW // 2 + half <= len(x):
        centre = start + WINDOW // 2
        w = x[start:start + WINDOW]
        rms = math.sqrt(float(np.mean(w * w))) if len(w) else 0.0
        levels.append(20 * math.log10(max(rms, 1e-9)))
        coeffs.append(plan.mfcc(padded[centre:centre + FRAME_SAMPLES]))
        start += HOP
    return np.array(levels), np.array(coeffs).reshape(-1, MFCC_COUNT)


def steady_frames(levels: np.ndarray, coeffs: np.ndarray, below_peak_db: float = 12.0,
                  keep_middle: float = 0.6) -> np.ndarray:
    """The frames of a held vowel worth calibrating on: louder than the gate and within `below_peak_db` of the
    line's loudest hop, then only the middle `keep_middle` of them (onsets and the fade-out are not the vowel)."""
    if len(levels) == 0:
        return np.zeros((0, MFCC_COUNT))
    loud = np.nonzero((levels > GATE_DB) & (levels >= levels.max() - below_peak_db))[0]
    if len(loud) == 0:
        return np.zeros((0, MFCC_COUNT))
    drop = int(len(loud) * (1 - keep_middle) / 2)
    keep = loud[drop:len(loud) - drop] if len(loud) - 2 * drop > 0 else loud
    return coeffs[keep]


# ------------------------------------------------------------------------------------------- the profile
@dataclass
class Profile:
    name: str
    entries: dict[str, np.ndarray]
    means: Optional[np.ndarray] = None
    sds: Optional[np.ndarray] = None

    @classmethod
    def calibrate(cls, name: str, frames: dict[str, np.ndarray], standardize: bool = True) -> "Profile":
        """LipSyncProfile.calibrate: each phoneme's mean MFCC; standardization over all frames (population SD,
        floored at 1e-6)."""
        entries = {p: np.mean(frames[p], axis=0) for p in PHONEMES if p in frames and len(frames[p])}
        if not standardize or not entries:
            return cls(name, entries)
        allf = np.concatenate([frames[p] for p in entries])
        means = allf.mean(axis=0)
        sds = np.maximum(np.sqrt(((allf - means) ** 2).mean(axis=0)), 1e-6)
        return cls(name, entries, means, sds)

    def scores(self, mfcc: np.ndarray) -> np.ndarray:
        m = self.means if self.means is not None else np.zeros(MFCC_COUNT)
        s = self.sds if self.sds is not None else np.ones(MFCC_COUNT)
        x = (np.asarray(mfcc) - m) / s
        raw = np.array([10 ** (-math.sqrt(float(np.sum((x - (e - m) / s) ** 2)) / MFCC_COUNT)) for e in self.entries.values()])
        total = raw.sum()
        return raw / total if total > 0 else raw * 0

    def match(self, mfcc: np.ndarray) -> Optional[str]:
        if not self.entries:
            return None
        return list(self.entries)[int(np.argmax(self.scores(mfcc)))]

    def to_json(self) -> dict:
        """Exactly AmikaCore LipSyncProfile's Codable keys (Swift's default camelCase: standardDeviations)."""
        out: dict = {"name": self.name,
                     "entries": [{"phoneme": p, "mfcc": [round(float(v), 4) for v in e]} for p, e in self.entries.items()]}
        if self.means is not None and self.sds is not None:
            out["means"] = [round(float(v), 4) for v in self.means]
            out["standardDeviations"] = [round(float(v), 4) for v in self.sds]
        return out

    @classmethod
    def from_json(cls, data: dict) -> "Profile":
        entries = {str(e["phoneme"]): np.array(e["mfcc"], dtype=float) for e in data["entries"]}
        means = np.array(data["means"]) if data.get("means") else None
        sds = np.array(data["standardDeviations"]) if data.get("standardDeviations") else None
        return cls(str(data["name"]), entries, means, sds)


def evaluate(profile_for: Callable[[dict[str, np.ndarray]], Profile], lines: dict[str, list[np.ndarray]]) -> dict:
    """Held-out check: a profile calibrated on some lines classifies the frames of the others (by line when a vowel
    has two or more lines, else first half vs second half of its one line). Returns accuracy and the confusions."""
    folds: list[tuple[dict, dict]] = []
    for k in range(2):
        train: dict[str, list] = {}
        test: dict[str, list] = {}
        for p, clips in lines.items():
            if len(clips) >= 2:
                for i, c in enumerate(clips):
                    (test if i % 2 == k else train).setdefault(p, []).append(c)
            elif clips:
                c = clips[0]
                h = len(c) // 2
                a, b = (c[:h], c[h:]) if k == 0 else (c[h:], c[:h])
                train.setdefault(p, []).append(a)
                test.setdefault(p, []).append(b)
        folds.append(({p: np.concatenate(v) for p, v in train.items() if sum(len(x) for x in v)},
                      {p: np.concatenate(v) for p, v in test.items() if sum(len(x) for x in v)}))
    right = total = 0
    confusion: dict[str, dict[str, int]] = {}
    for train, test in folds:
        prof = profile_for(train)
        for p, frames in test.items():
            for f in frames:
                got = prof.match(f) or "?"
                confusion.setdefault(p, {}).setdefault(got, 0)
                confusion[p][got] += 1
                right += got == p
                total += 1
    return {"held_out_frames": total, "accuracy": round(right / total, 4) if total else None, "confusion": confusion}


# ------------------------------------------------------------------------------------------- her lines
# One held vowel per line. Japanese kana are pure vowels in every GPT-SoVITS language mode she has; N is the nasal.
VOWEL_LINES = {
    "A": ["ああああああ。", "あーーー。"],
    "I": ["いいいいいい。", "いーーー。"],
    "U": ["うううううう。", "うーーー。"],
    "E": ["ええええええ。", "えーーー。"],
    "O": ["おおおおおお。", "おーーー。"],
    "N": ["んんんんんん。", "んーーー。"],
}

Speak = Callable[[str], bytes]  # a line -> 24 kHz mono PCM16 bytes


def synthetic_voice(seed: int = 7, pitch_hz: float = 220.0, seconds: float = 1.2) -> Speak:
    """The stand-in voice: source-filter vowels (glottal pulses through formant resonators), not anyone's voice.
    Each call varies pitch and formants a little, like two takes of one line."""
    from scipy.signal import lfilter

    formants = {  # F1, F2, F3 (Hz), a young adult female voice, Japanese vowels
        "A": (850, 1400, 2800), "I": (330, 2700, 3300), "U": (380, 1550, 2650),
        "E": (520, 2250, 2950), "O": (520, 920, 2800), "N": (260, 1750, 2700)}
    rng = np.random.default_rng(seed)
    rate = 24_000

    def speak(line: str) -> bytes:
        vowel = next((p for p, lines in VOWEL_LINES.items() if line in lines), None)
        if vowel is None:
            raise StudioError(f"the synthetic stand-in only says the vowel lines, not {line!r}")
        f0 = pitch_hz * (1 + rng.uniform(-0.12, 0.12))
        scale = 1 + rng.uniform(-0.04, 0.04)
        n = int(rate * seconds)
        t = np.arange(n) / rate
        vib = 1 + 0.01 * np.sin(2 * np.pi * 5.5 * t)
        phase = np.cumsum(f0 * vib / rate)
        source = (np.diff(np.floor(phase), prepend=0) > 0).astype(float)  # one pulse per period
        source = lfilter([1.0], [1.0, -0.97], source) + rng.normal(0, 0.01, n)  # glottal roll-off, breath noise
        y = source
        for i, f in enumerate(formants[vowel]):
            bw = (90 if vowel != "N" else 160) + 40 * i
            r = math.exp(-math.pi * bw / rate)
            theta = 2 * math.pi * f * scale / rate
            y = lfilter([1 - r], [1, -2 * r * math.cos(theta), r * r], y)
        env = np.minimum(1, np.minimum(t / 0.08, (seconds - t) / 0.12))
        y = y * env
        y = y / (np.max(np.abs(y)) + 1e-9) * (0.25 if vowel == "N" else 0.5)
        return (y * 32767).astype("<i2").tobytes()

    return speak


def wav_bytes_to_pcm24(data: bytes) -> bytes:
    from bridge.audio import wav_to_pcm16_24k_mono

    return wav_to_pcm16_24k_mono(data)


def files_voice(folder: Path) -> tuple[Speak, dict[str, list[str]]]:
    """The user's own WAVs: a.wav, a_2.wav, ... n.wav (one held vowel each). Returns a speaker and the lines."""
    folder = Path(folder)
    found: dict[str, list[str]] = {}
    for p in PHONEMES:
        names = sorted(f.name for f in folder.glob("*.wav") if f.stem.lower() == p.lower() or f.stem.lower().startswith(p.lower() + "_"))
        if names:
            found[p] = names
    if not found:
        raise StudioError(f"No vowel recordings in {folder}: expected a.wav, i.wav, u.wav, e.wav, o.wav (and n.wav).")

    def speak(name: str) -> bytes:
        return wav_bytes_to_pcm24((folder / name).read_bytes())

    return speak, found


# The calibration lines are Japanese kana. Her voice server names languages "English" / "Japanese" / "Chinese"
# (docs/OPENAMIKA_API.md), the way the Bridge sends them (bridge/openamika_live.py).
SERVER_LANGUAGE = "Japanese"


class FallbackSpeak:
    """Her CPU voice made by `amika-studio voice` (Genie, in the voice venv) as the source of her vowels: no voice
    server and no GPU needed. The worker starts on the first line and is closed by `close()`."""

    def __init__(self, folder: Path, worker_cmd: Sequence[str], timeout_s: float = 300.0) -> None:
        self.voice_json = Path(folder) / "voice.json"
        self.worker_cmd, self.timeout_s = list(worker_cmd), timeout_s
        self.client = None
        if not self.voice_json.is_file():
            raise StudioError(f"No voice.json in {folder}: run `amika-studio voice` first, or give fallback:DIR.")

    def __call__(self, line: str) -> bytes:
        import base64

        from .voice import WorkerClient

        if self.client is None:
            self.client = WorkerClient(self.worker_cmd, self.voice_json, self.timeout_s)
        said = self.client.ask(cmd="say", text=line)
        if not said.get("ok"):
            raise StudioError("the fallback voice could not say a calibration line")
        return wav_bytes_to_pcm24(base64.b64decode(said["wav_base64"]))

    def close(self) -> None:
        if self.client is not None:
            self.client.close()
            self.client = None


def fallback_voice(folder: Path, worker_cmd: Sequence[str]) -> Speak:
    return FallbackSpeak(folder, worker_cmd)


def voice_server_voice(url: str, character: str, timeout_s: float = 60.0) -> Speak:
    """Her voice server (OpenAmika, GPU) over Socket.IO, called the way bridge/openamika_live.py calls it: one
    `tts_request_gateway`, then `audio_ready` with a WAV (possibly in chunks)."""

    async def one(line: str) -> bytes:
        try:
            import socketio
        except ImportError as exc:
            raise StudioError("Talking to her voice server needs python-socketio, which this python does not have. "
                              "Install the studio's requirements (studio/requirements-motion.txt or "
                              "requirements-motion-mac.txt both include it), or use --source fallback or "
                              "--source files:DIR.") from exc

        sio = socketio.AsyncClient(reconnection=False, logger=False, engineio_logger=False)
        task_id = str(uuid.uuid4())
        loop = asyncio.get_running_loop()
        done: asyncio.Future = loop.create_future()
        chunks: dict[int, bytes] = {}

        async def on_audio(data):
            if not isinstance(data, dict) or data.get("task_id") != task_id or done.done():
                return
            audio = data.get("audio")
            if isinstance(audio, str):
                import base64
                audio = base64.b64decode(audio)
            index, count = int(data.get("chunk_index") or 0), max(1, int(data.get("chunk_count") or 1))
            chunks[index] = bytes(audio or b"")
            if len(chunks) >= count:
                done.set_result(b"".join(chunks[i] for i in sorted(chunks)))

        async def on_error(data):
            if isinstance(data, dict) and data.get("task_id") == task_id and not done.done():
                done.set_exception(StudioError("her voice server could not say a calibration line"))

        sio.on("audio_ready", on_audio)
        sio.on("error", on_error)
        try:
            await sio.connect(url, transports=["websocket", "polling"], wait_timeout=10)
        except Exception as exc:
            http = getattr(getattr(sio, "eio", None), "http", None)
            if http is not None and not http.closed:
                await http.close()
            raise StudioError(f"her voice server is not reachable at {url} (is OpenAmika running?)") from exc
        try:
            await sio.emit("tts_request_gateway", {"task_id": task_id, "turn_id": f"studio-{task_id[:8]}-0",
                                                   "text": f"【neutral1】.{line}", "character_id": character,
                                                   "audio_format": "wav", "language": SERVER_LANGUAGE})
            wav = await asyncio.wait_for(done, timeout_s)
        finally:
            await sio.disconnect()
        return wav_bytes_to_pcm24(wav)

    return lambda line: asyncio.run(one(line))


# ------------------------------------------------------------------------------------------- the job
@dataclass
class LipsyncResult:
    profile_path: Path
    report_path: Path
    report: dict


def run(out_dir: Path, speak: Speak, out: Out, *, name: str, lines: Optional[dict[str, Sequence[str]]] = None,
        source: str) -> LipsyncResult:
    folder = Path(out_dir) / "lipsync"
    folder.mkdir(parents=True, exist_ok=True)
    lines = {p: list(v) for p, v in (lines or VOWEL_LINES).items()}
    per_line: dict[str, list[np.ndarray]] = {}
    total_lines = sum(len(v) for v in lines.values())
    done = 0
    for phoneme, said in lines.items():
        for line in said:
            done += 1
            out.say(f"  [{done}/{total_lines}] vowel {phoneme}")
            pcm = np.frombuffer(speak(line), dtype="<i2")
            levels, coeffs = analysis_frames(pcm)
            frames = steady_frames(levels, coeffs)
            if len(frames) < 5:
                out.say(f"    too little steady sound in this line ({len(frames)} frames); left out")
                continue
            per_line.setdefault(phoneme, []).append(frames)
    missing = [p for p in "AIUEO" if p not in per_line]
    if missing:
        raise StudioError(f"No usable audio for vowel(s) {', '.join(missing)}; the profile needs all five.")
    frames = {p: np.concatenate(v) for p, v in per_line.items()}
    profile = Profile.calibrate(name, frames, standardize=True)
    check = evaluate(lambda tr: Profile.calibrate(name, tr, standardize=True), per_line)
    profile_path = folder / "lipsync_profile.json"
    atomic_write_json(profile_path, profile.to_json())
    report = {"schema": "amika-lipsync-report/1", "source": source, "profile": profile_path.name, "name": name,
              "frames_per_phoneme": {p: int(len(v)) for p, v in frames.items()},
              "lines_per_phoneme": {p: len(v) for p, v in per_line.items()}, **check,
              "note": "held-out accuracy on her own calibration lines; mouth timing on a device is not measured here"}
    report_path = folder / "lipsync_report.json"
    atomic_write_json(report_path, report)
    acc = check["accuracy"]
    out.say(f"  profile: {profile_path} ({len(profile.entries)} phonemes); held-out vowel accuracy "
            f"{acc * 100:.0f}% over {check['held_out_frames']} frames" if acc is not None else "  profile written")
    return LipsyncResult(profile_path, report_path, report)


def wav_from_pcm(pcm: bytes, rate: int = 24_000) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return buf.getvalue()


def load_profile(path: Path) -> Profile:
    return Profile.from_json(json.loads(Path(path).read_text()))
