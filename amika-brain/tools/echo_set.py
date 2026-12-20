"""Echo set (docs/briefs/voice-turns.md item 3, take 5): how often her own voice, played on the Watch and heard by the
iPhone's mic, would stop her as a barge-in, and how often a real interruption over it is caught, with the shipped
logic (AmikaCore SpeechHysteresis and BargeIn, swift test EchoSetReplayTests) on the mic as it is and after echo
cancellation against the reply the iPhone sent (LocalVQE, Apache-2.0, its echo-only builds).

Everything is made up (D-009, D-32): her replies are Kokoro's stock voice af_heart (the lite voice's stock voice, not
a recording of anyone), the interruptions are four other stock voices, and the room is a made-up Watch-speaker-to-
iPhone-mic path: a band-limited speaker, a decaying room tail, a delay, a level, and steady room noise. No real voice,
no real room, no real device: the delay of the WatchConnectivity hop and the real echo level are not measured.

    python tools/echo_set.py make DIR                       # the clips, her references, no-echo copies, manifest.json
    python tools/echo_set.py clean DIR --localvqe BIN --model GGUF --as NAME   # one cleaned copy per clip
    python tools/echo_set.py vad DIR                        # Silero 6.3 on each version: DIR/echo_vad.json
    (cd AmikaCore && ECHO_SET_DIR=DIR swift test --filter EchoSetReplay)       # writes DIR/swift-echo.json
    python tools/echo_set.py judge DIR                      # false and true barge-ins per version
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import wave
from pathlib import Path
from typing import Any, Optional

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

RATE = 16_000
HER = "af_heart"
THEM = ("am_michael", "bf_emma", "am_adam", "bm_george")
REPLIES = (
    "The bakery on Mill Lane opens at seven, and they usually sell out of the seeded loaves by nine.",
    "Tuesday looks clear, so a walk by the canal after lunch would be lovely if the rain holds off.",
    "I set a reminder for the dentist on Thursday at half past two, and another one the night before.",
    "Herons nest in tall trees near water, often in groups, and they come back to the same spot each spring.",
    "Lentil soup is easy: onion, carrot, a cup of red lentils, stock, and about twenty minutes on a low heat.",
    "Your sister's train gets in at four fifteen, platform two, so leaving at half past three gives you time.",
)
INTERRUPTIONS = ("Wait, hang on a second, that's not what I asked.", "Actually, stop, can we talk about something else?",
                 "Sorry, no, I meant the other bakery, the one by the river.", "Hold on, hold on, let me say something.")
ECHO_PEAKS = (1_500, 5_000, 12_000)  # her voice as the iPhone mic hears it (16-bit peak): far, near, beside the speaker
DELAYS_S = (0.08, 0.25, 0.6)  # from the reply the iPhone sent to the sound at its mic (the hop is not measured)
THEIR_PEAK = 9_000  # the person, close to the iPhone
NOISE_PEAK = 300
THEY_START_S = 1.5  # the interruption starts this long after her voice
LEAD_S, TAIL_S = 0.3, 1.5


def _band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    spectrum[(f < low) | (f > high)] = 0
    return np.fft.irfft(spectrum, len(x)).astype(np.float32)


def room(her: np.ndarray, delay_s: float, peak: int, seed: int) -> np.ndarray:
    """Her voice as the iPhone mic hears it from the Watch: a small speaker (300 Hz to 6 kHz), the direct sound and a
    room tail decaying by 60 dB in 0.3 s, `delay_s` late, at `peak`."""
    rng = np.random.default_rng(seed)
    n = int(0.3 * RATE)
    tail = rng.normal(0, 1, n).astype(np.float32) * np.exp(-6.9 * np.arange(n) / n).astype(np.float32) * 0.15
    impulse = np.concatenate([[1.0], np.zeros(int(0.004 * RATE), np.float32), tail]).astype(np.float32)
    wet = np.convolve(_band(her, 300, 6_000), impulse)[: len(her) + n]
    wet = np.concatenate([np.zeros(int(delay_s * RATE), np.float32), wet])
    return wet * (peak / 32_767) / (float(np.max(np.abs(wet))) or 1.0)


def _pcm(x: np.ndarray) -> np.ndarray:
    return np.clip(x * 32_767, -32_768, 32_767).astype("<i2")


def wav_write(path: Path, pcm: np.ndarray) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.astype("<i2").tobytes())


def wav_read(path: Path) -> np.ndarray:
    with wave.open(str(path), "rb") as w:
        assert w.getframerate() == RATE and w.getnchannels() == 1 and w.getsampwidth() == 2
        return np.frombuffer(w.readframes(w.getnframes()), dtype="<i2")


def cases() -> list[dict[str, Any]]:
    """Every case (no audio): echo only (any barge-in is false) and echo with an interruption (one is wanted)."""
    out = []
    for i, _ in enumerate(REPLIES):
        for peak in ECHO_PEAKS:
            for delay in DELAYS_S:
                out.append({"name": f"echo-{i}-{peak}-{int(delay * 1000)}", "reply": i, "echo_peak": peak,
                            "delay_s": delay, "them": None})
                j = (i + ECHO_PEAKS.index(peak) + DELAYS_S.index(delay)) % len(INTERRUPTIONS)
                out.append({"name": f"them-{i}-{peak}-{int(delay * 1000)}", "reply": i, "echo_peak": peak,
                            "delay_s": delay, "them": j, "voice": THEM[j]})
    return out


def make(folder: Path, speak=None) -> dict[str, Any]:
    """Each case's mic (DIR/NAME.wav) and the reply as the iPhone sent it (DIR/NAME-ref.wav, from the mic's time 0)."""
    import pause_set

    speak = speak or pause_set._stock_voice()
    folder.mkdir(parents=True, exist_ok=True)
    hers = [pause_set.to_16k(speak(text, HER)) for text in REPLIES]
    theirs = [pause_set.to_16k(speak(text, THEM[j])) for j, text in enumerate(INTERRUPTIONS)]
    rows = []
    for seed, case in enumerate(cases()):
        her = hers[case["reply"]]
        her = her[: int(pause_set.speech_end(her) * RATE) + int(0.02 * RATE)]
        her = her * 0.55 / (float(np.max(np.abs(her))) or 1.0)
        lead = int(LEAD_S * RATE)
        ref = np.concatenate([np.zeros(lead, np.float32), her])
        echo = np.concatenate([np.zeros(lead, np.float32), room(her, case["delay_s"], case["echo_peak"], seed)])
        n = len(echo) + int(TAIL_S * RATE)
        mic = np.zeros(n, np.float32)
        dry = np.zeros(n, np.float32)  # the same room with no echo at all: the bar a perfect canceller would reach
        mic[: len(echo)] += echo
        row = dict(case, her_start_s=LEAD_S, her_end_s=round(LEAD_S + len(her) / RATE, 3), seconds=round(n / RATE, 3))
        if case["them"] is not None:
            them = theirs[case["them"]]
            them = them[: int(pause_set.speech_end(them) * RATE)]
            them = them * (THEIR_PEAK / 32_767) / (float(np.max(np.abs(them))) or 1.0)
            start = int((LEAD_S + THEY_START_S) * RATE)
            end = min(n, start + len(them))
            mic[start:end] += them[: end - start]
            dry[start:end] += them[: end - start]
            row["they_start_s"] = LEAD_S + THEY_START_S
            row["they_end_s"] = round(end / RATE, 3)
        rng = np.random.default_rng(10_000 + seed)
        noise = rng.normal(0, 1, n).astype(np.float32)
        noise *= (NOISE_PEAK / 32_767) / float(np.max(np.abs(noise)))
        wav_write(folder / f"{case['name']}.wav", _pcm(mic + noise))
        wav_write(folder / f"{case['name']}-dry.wav", _pcm(dry + noise))
        wav_write(folder / f"{case['name']}-ref.wav", _pcm(np.concatenate([ref, np.zeros(n - len(ref), np.float32)])))
        rows.append(row)
    manifest = {"rate": RATE, "her": HER, "cases": rows}
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
    return manifest


def clean(folder: Path, binary: str, model: str, label: str) -> int:
    """LocalVQE over every case: mic + the sent reply -> DIR/NAME-LABEL.wav. Returns how many it cleaned."""
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    for case in manifest["cases"]:
        name = case["name"]
        subprocess.run([binary, model, "--in-wav", str(folder / f"{name}.wav"), str(folder / f"{name}-ref.wav"),
                        "--out-wav", str(folder / f"{name}-{label}.wav")], check=True, capture_output=True)
    return len(manifest["cases"])


def vad(folder: Path, versions: list[str], model=None) -> dict[str, Any]:
    """Silero 6.3's probability per 32 ms window of each version of each case (DIR/echo_vad.json)."""
    from amika_brain import silero

    model = model or silero.Silero()
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    out: dict[str, Any] = {"vad": f"silero-vad {silero.VERSION}", "versions": versions, "cases": {}}
    for case in manifest["cases"]:
        out["cases"][case["name"]] = {}
        for version in versions:
            path = folder / (f"{case['name']}.wav" if version == "raw" else f"{case['name']}-{version}.wav")
            out["cases"][case["name"]][version] = [round(p, 4) for p in model.probabilities(wav_read(path))]
    (folder / "echo_vad.json").write_text(json.dumps(out), encoding="utf-8")
    return out


def judge(manifest: dict[str, Any], replay: dict[str, Any]) -> dict[str, Any]:
    """Per version: false barge-ins (echo only: any stop of her voice), caught interruptions (a stop at or after they
    start), stops before they start in those cases (false too), and the time from their first word to the stop."""
    by_name = {c["name"]: c for c in manifest["cases"]}
    out: dict[str, Any] = {}
    for version in replay["versions"]:
        echo = [n for n, c in by_name.items() if c["them"] is None]
        them = [n for n, c in by_name.items() if c["them"] is not None]
        false_echo = [n for n in echo if replay["cases"][n][version]]
        caught, early, delays = 0, 0, []
        for n in them:
            stops = replay["cases"][n][version]
            start = by_name[n]["they_start_s"]
            if stops and stops[0] < start - 1e-9:
                early += 1
            elif stops:
                caught += 1
                delays.append(stops[0] - start)
        per_level = {}
        for peak in ECHO_PEAKS:
            names = [n for n in echo if by_name[n]["echo_peak"] == peak]
            per_level[str(peak)] = sum(1 for n in names if replay["cases"][n][version])
        out[version] = {"echo_cases": len(echo), "false_on_echo": len(false_echo), "false_by_level": per_level,
                        "interruptions": len(them), "caught": caught, "stopped_before_them": early,
                        "caught_after_median_s": round(float(np.median(delays)), 3) if delays else None}
    return out


def report(out: dict[str, Any]) -> str:
    lines = ["| version | her voice alone: false stops | by echo level " + "/".join(str(p) for p in ECHO_PEAKS)
             + " | interruptions caught | stopped before they spoke | their first word to the stop, median |",
             "|---|---|---|---|---|---|"]
    for version, r in out.items():
        lines.append(f"| {version} | {r['false_on_echo']} of {r['echo_cases']} | "
                     + "/".join(str(v) for v in r["false_by_level"].values())
                     + f" | {r['caught']} of {r['interruptions']} | {r['stopped_before_them']} | "
                     + (f"{r['caught_after_median_s']} s" if r["caught_after_median_s"] is not None else "-") + " |")
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="echo_set")
    sub = parser.add_subparsers(dest="what", required=True)
    sub.add_parser("make").add_argument("folder")
    c = sub.add_parser("clean")
    c.add_argument("folder")
    c.add_argument("--localvqe", required=True)
    c.add_argument("--model", required=True)
    c.add_argument("--as", dest="label", required=True)
    v = sub.add_parser("vad")
    v.add_argument("folder")
    v.add_argument("--versions", default="raw")
    j = sub.add_parser("judge")
    j.add_argument("folder")
    j.add_argument("--json")
    args = parser.parse_args(argv)
    folder = Path(args.folder)
    if args.what == "make":
        print(f"{len(make(folder)['cases'])} cases in {folder}")
    elif args.what == "clean":
        print(f"cleaned {clean(folder, args.localvqe, args.model, args.label)} cases as {args.label}")
    elif args.what == "vad":
        print(f"Silero over {len(vad(folder, args.versions.split(','))['cases'])} cases")
    else:
        manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
        out = judge(manifest, json.loads((folder / "swift-echo.json").read_text(encoding="utf-8")))
        print(report(out))
        if args.json:
            Path(args.json).write_text(json.dumps(out, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
