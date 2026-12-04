"""Does her Kokoro voice sound different per tone, and does any tone cost her first sound? (docs/VOICE.md, "Her tone")

The same 10 made-up sentences in each tone (emotion.TONES) through the real ONNX Kokoro (onnx_voice.OnnxVoice): per
clip the speech rate (characters per second of speech, silence trimmed), F0 median and range (semitones; librosa's pyin,
or a plain YIN in numpy when librosa cannot be installed, the report says which) and energy (dB, voiced frames). Between
tones: Cohen's d (pooled), the bar is |d| >= 0.8 on at least two features for happy vs sad and calm vs excited. Cost:
each sentence's synthesis time per tone against the stock voice (neutral) on the same sentence, a sentence being what
her first segment is; the bar is the median within 0.2 s, and the real-time factor (synthesis time / seconds of speech,
the added pause left out) within 10%.

    python tools/tone_measure.py [--summary FILE] [--json FILE] [--samples DIR] [--rounds N]

`--samples DIR` also writes one sentence, happy and sad, as small WAV files (16-bit, 22.05 kHz) for a person to hear.
Every sentence here is made up: no one's name, no one's details, not her voice.
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys
import time
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from amika_brain.emotion import TONES  # noqa: E402
from amika_brain.onnx_voice import PROSODY, RATE  # noqa: E402

SENTENCES = (
    "I found the letter you were looking for this morning.", "The train leaves at half past seven tonight.",
    "We could walk down to the river after lunch.", "Your sister called while you were out.",
    "The garden looks different after all that rain.", "I read the whole chapter before going to sleep.",
    "There is still some soup left in the kitchen.", "The meeting moved to Thursday afternoon.",
    "You left your umbrella by the front door.", "The new bakery on the corner opens tomorrow.",
)
TAG = {"neutral": "neutral1", "happy": "happy2", "excited": "happy3", "tender": "caring2", "calm": "relieved1",
       "sad": "sad2", "worried": "worried1", "firm": "annoyed1"}  # one of each tone's tags, as the Bridge sends them
SAMPLE = "I wasn't expecting to hear from you today."
PAIRS = (("happy", "sad"), ("calm", "excited"))
FEATURES = ("rate", "f0_median", "f0_range", "energy")


def trim(audio: np.ndarray, top_db: float = 35.0) -> np.ndarray:
    frame = 512
    n = len(audio) // frame
    if n == 0:
        return audio
    rms = np.sqrt(np.mean(audio[: n * frame].reshape(n, frame) ** 2, axis=1) + 1e-12)
    loud = np.nonzero(20 * np.log10(rms / rms.max()) > -top_db)[0]
    return audio[loud[0] * frame:(loud[-1] + 1) * frame] if len(loud) else audio


def yin(audio: np.ndarray, rate: int, fmin: float = 80.0, fmax: float = 600.0, frame: int = 1024, hop: int = 256,
        threshold: float = 0.15) -> np.ndarray:
    """F0 per voiced frame (Hz) by YIN (de Cheveigné and Kawahara 2002); unvoiced frames left out."""
    lo, hi = int(rate / fmax), int(rate / fmin)
    out = []
    for start in range(0, len(audio) - frame - hi, hop):
        x = audio[start:start + frame + hi]
        d = np.array([np.sum((x[:frame] - x[tau:tau + frame]) ** 2) for tau in range(hi + 1)])
        cmnd = d[1:] * np.arange(1, hi + 1) / np.maximum(np.cumsum(d[1:]), 1e-12)
        below = np.nonzero(cmnd[lo - 1:] < threshold)[0]
        if len(below):
            tau = below[0] + lo
            while tau < hi and cmnd[tau] < cmnd[tau - 1]:
                tau += 1
            out.append(rate / tau)
    return np.array(out)


def pitch_tracker():
    try:
        import librosa

        def track(audio, rate):
            f0, voiced, _ = librosa.pyin(audio, fmin=80, fmax=600, sr=rate, frame_length=1024)
            return f0[voiced & ~np.isnan(f0)]
        return "librosa pyin " + librosa.__version__, track
    except Exception:  # librosa (numba, llvmlite) not installable here
        return "YIN in numpy (librosa not installed)", yin


def features(audio: np.ndarray, text: str, track) -> dict[str, float]:
    speech = trim(audio)
    f0 = track(speech, RATE)
    frame = 512
    n = len(speech) // frame
    rms = np.sqrt(np.mean(speech[: n * frame].reshape(n, frame) ** 2, axis=1) + 1e-12)
    semis = 12 * np.log2(f0 / 100.0) if len(f0) else np.array([np.nan])
    return {"rate": len(text) / (len(speech) / RATE), "f0_median": float(np.median(semis)),
            "f0_range": float(np.percentile(semis, 90) - np.percentile(semis, 10)),
            "energy": float(20 * np.log10(np.mean(rms[rms > rms.max() * 0.1])))}


def cohen_d(a: list[float], b: list[float]) -> float:
    x, y = np.array(a), np.array(b)
    pooled = np.sqrt(((len(x) - 1) * x.var(ddof=1) + (len(y) - 1) * y.var(ddof=1)) / (len(x) + len(y) - 2))
    return float((x.mean() - y.mean()) / pooled) if pooled > 0 else float("inf")


def write_wav(path: Path, audio: np.ndarray, rate: int = 22_050) -> None:
    positions = np.arange(0, len(audio) - 1, RATE / rate)
    pcm = (np.clip(np.interp(positions, np.arange(len(audio)), audio), -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(rate), w.writeframes(pcm.tobytes())


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--summary"), ap.add_argument("--json"), ap.add_argument("--samples")
    ap.add_argument("--rounds", type=int, default=3, help="synthesis timed this many times per clip (median)")
    args = ap.parse_args(argv)
    from amika_brain.onnx_voice import OnnxVoice

    tracker, track = pitch_tracker()
    started = time.perf_counter()
    voice = OnnxVoice()
    load_s = time.perf_counter() - started
    voice.speak("Ready.")
    rows: dict[str, dict] = {}
    for tone in TONES:  # interleaved per sentence so slow drift on the runner hits every tone alike
        rows[tone] = {"took_s": [], "speech_s": [], **{f: [] for f in FEATURES}}
    for text in SENTENCES:
        for tone in TONES:
            took = []
            for _ in range(args.rounds):
                t = time.perf_counter()
                audio = voice.speak(text, "af_heart", TAG[tone])
                took.append(time.perf_counter() - t)
            row = rows[tone]
            row["took_s"].append(statistics.median(took))
            row["speech_s"].append(len(audio) / RATE - PROSODY[tone].pause_s)
            for name, value in features(audio, text, track).items():
                row[name].append(value)
    report: dict = {"pitch_tracker": tracker, "load_s": round(load_s, 2), "sentences": len(SENTENCES), "rounds": args.rounds,
                    "tones": {}, "pairs": {}, "cost": {}}
    stock = rows["neutral"]
    stock_rtf = sum(stock["took_s"]) / sum(stock["speech_s"])
    for tone, row in rows.items():
        report["tones"][tone] = {f: round(float(np.nanmean(row[f])), 2) for f in FEATURES}
        rtf = sum(row["took_s"]) / sum(row["speech_s"])
        extra = [a - b for a, b in zip(row["took_s"], stock["took_s"])]
        report["cost"][tone] = {"synth_median_s": round(statistics.median(row["took_s"]), 3),
                                "extra_vs_stock_median_s": round(statistics.median(extra), 3), "rtf": round(rtf, 3),
                                "rtf_vs_stock": round(rtf / stock_rtf - 1, 3),
                                "ok": statistics.median(extra) <= 0.2 and rtf <= stock_rtf * 1.10}
    for a in TONES:
        for b in TONES:
            if a < b or (a, b) in PAIRS:
                ds = {f: round(cohen_d(rows[a][f], rows[b][f]), 2) for f in FEATURES}
                report["pairs"][f"{a}-{b}"] = {"d": ds, "features_over_0.8": sum(abs(v) >= 0.8 for v in ds.values())}
    judged = {f"{a}-{b}": report["pairs"][f"{a}-{b}"]["features_over_0.8"] >= 2 for a, b in PAIRS}
    report["bars"] = {"differs": judged, "cost": all(c["ok"] for c in report["cost"].values())}
    report["passed"] = all(judged.values()) and report["bars"]["cost"]
    if args.samples:
        folder = Path(args.samples)
        folder.mkdir(parents=True, exist_ok=True)
        for tone in ("happy", "sad"):
            write_wav(folder / f"{tone}.wav", voice.speak(SAMPLE, "af_heart", TAG[tone]))
        report["samples"] = {p.name: p.stat().st_size for p in sorted(folder.glob("*.wav"))}
    lines = [f"### Her tone on Kokoro (ONNX): {len(SENTENCES)} made-up sentences per tone, pitch by {tracker}", "",
             "| tone | rate (chars/s) | F0 median (st re 100 Hz) | F0 range (st) | energy (dB) | synth median s | extra vs stock s | RTF | RTF vs stock |",
             "|---|---|---|---|---|---|---|---|---|"]
    for tone in TONES:
        t, c = report["tones"][tone], report["cost"][tone]
        lines.append(f"| {tone} | {t['rate']} | {t['f0_median']} | {t['f0_range']} | {t['energy']} | {c['synth_median_s']} | "
                     f"{c['extra_vs_stock_median_s']} | {c['rtf']} | {c['rtf_vs_stock']:+.1%} |")
    lines += ["", "| pair | d rate | d F0 median | d F0 range | d energy | features with abs(d) >= 0.8 |", "|---|---|---|---|---|---|"]
    for a, b in PAIRS:
        p = report["pairs"][f"{a}-{b}"]
        lines.append(f"| {a} vs {b} | " + " | ".join(str(p["d"][f]) for f in FEATURES) + f" | {p['features_over_0.8']} |")
    lines += ["", f"Bars: differs {judged}, cost within 0.2 s and RTF within 10%: {report['bars']['cost']}. "
              f"Passed: {report['passed']}."]
    text = "\n".join(lines)
    print(text)
    print(json.dumps(report))
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n\n")
    if args.json:
        Path(args.json).write_text(json.dumps(report, indent=1))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
