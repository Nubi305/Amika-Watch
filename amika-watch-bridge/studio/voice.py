"""`amika-studio voice`: a CPU fallback in her own voice (D-32).

Genie-TTS (MIT, PyPI genie-tts 2.0.2) converts her GPT-SoVITS v2ProPlus model, as OpenAmika installed it
(vendor/tts-engine/Speakers/MekaHime_Amika: .ckpt GPT weights, .pth SoVITS weights, references/emotions.json), to
ONNX that runs on the CPU. The Bridge (bridge/fallback_voice.py) speaks with it when her voice server is down.

Steps (each resumable, state in <out>/voice/state.json):
 1. find her files and check their SHA-256 against OpenAmika's own manifest (pins.HER_VOICE_FILES). Genie's converter
    unpickles the .pth with torch `weights_only=False`, so an unknown file is refused unless the user passes
    --allow-unpinned-voice for a voice they trust;
 2. download Genie's resource pack, pinned (pins.GENIE_DATA);
 3. convert (genie_worker convert, in the voice venv);
 4. copy her neutral reference clip and its line, write voice.json (what the Bridge loads);
 5. measure on this computer: time to first audio, real-time factor, and speaker similarity (cosine of Genie's own
    speaker-encoder embeddings) of the fallback's lines to her reference clip; when her voice server answers, the
    same lines in her GPU voice are measured too, for comparison.

Her voice files and everything made from them stay in the output folder on this PC (MekaHime personal-use terms:
no redistribution, no training other models; the conversion is a format change for her own use).
"""
from __future__ import annotations

import base64
import json
import math
import os
import queue
import shutil
import subprocess
import sys
import threading
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Optional, Sequence

from .common import Out, StudioError, atomic_write_json, sha256_file, voice_venv_python
from .download import PinnedRepo, fetch, missing_bytes
from .estimate import Estimator
from .pins import GENIE_DATA, GENIE_TTS_VERSION, HER_VOICE_FILES
from .state import JobState

DEFAULT_TAG = "neutral1"  # OpenAmika's voice server (vendor/tts-engine/main.py DEFAULT_TAG)
GENIE_LANGUAGES = {"chinese": "Chinese", "zh": "Chinese", "japanese": "Japanese", "ja": "Japanese", "jp": "Japanese",
                   "english": "English", "en": "English"}
TEST_LINES = {
    "Chinese": ["你好，我在这里。", "今天过得怎么样？", "别担心，我会一直陪着你。"],
    "Japanese": ["こんにちは、ここにいるよ。", "今日はどうだった？", "心配しないで、ずっとそばにいるから。"],
    "English": ["Hi, I'm right here.", "How was your day?", "Don't worry, I'll stay with you."],
}
VOICE_SCHEMA = "amika-fallback-voice/1"


@dataclass(frozen=True)
class SpeakerFiles:
    folder: Path
    character: str
    ckpt: Path
    pth: Path
    language: str  # Genie's name: Chinese / Japanese / English
    reference_audio: Path
    reference_text: str


def locate(openamika_dir: Path, character: str = "MekaHime_Amika") -> SpeakerFiles:
    """Her voice as OpenAmika lays it out (vendor/tts-engine/main.py Speaker.load)."""
    folder = Path(openamika_dir) / "vendor" / "tts-engine" / "Speakers" / character
    meta_path = folder / "character.json"
    if not meta_path.is_file():
        raise StudioError(f"No voice '{character}' at {folder} (character.json missing). Give --openamika the folder "
                          "OpenAmika is installed in, after its setup_tts.py has run.")
    meta = json.loads(meta_path.read_text(encoding="utf-8-sig"))
    cid = str(meta.get("character_id") or character)
    ckpt = folder / str(meta.get("llm_model") or f"{cid}.ckpt")
    pth = folder / str(meta.get("vocoder_model") or f"{cid}.pth")
    for p in (ckpt, pth):
        if not p.is_file():
            raise StudioError(f"Voice '{character}' is missing {p.name} in {folder}.")
    language = GENIE_LANGUAGES.get(str(meta.get("language") or "Chinese").strip().lower())
    if language is None:
        raise StudioError(f"Genie speaks Chinese, Japanese and English; this voice's language is {meta.get('language')!r}.")
    emo_path = folder / "references" / "emotions.json"
    if not emo_path.is_file():
        raise StudioError(f"Voice '{character}' has no references/emotions.json (her reference clips).")
    table = json.loads(emo_path.read_text(encoding="utf-8-sig"))
    usable = [(str(tag).strip().lower(), entry) for tag, entry in table.items()
              if not str(tag).startswith("_") and isinstance(entry, dict) and entry.get("audio")
              and (folder / "references" / str(entry["audio"])).is_file()]
    if not usable:
        raise StudioError(f"Voice '{character}' has no usable reference clip in references/emotions.json.")
    tag, entry = next(((t, e) for t, e in usable if t == DEFAULT_TAG), usable[0])
    return SpeakerFiles(folder, cid, ckpt, pth, language, folder / "references" / str(entry["audio"]),
                        str(entry.get("text") or ""))


def check_pinned(files: SpeakerFiles, allow_unpinned: bool) -> dict[str, str]:
    """SHA-256 of the weights; refuses files OpenAmika's manifest doesn't list unless allowed."""
    digests = {}
    for p in (files.ckpt, files.pth):
        digest = sha256_file(p)
        digests[p.name] = digest
        pinned = HER_VOICE_FILES.get(p.name)
        if pinned and (p.stat().st_size, digest) == pinned:
            continue
        if allow_unpinned:
            continue
        why = "does not match OpenAmika's manifest" if pinned else "is not in OpenAmika's manifest"
        raise StudioError(f"{p.name} {why}. Genie's converter unpickles it (it can run code), so it is not loaded. "
                          "If this is a voice you trust, run again with --allow-unpinned-voice.")
    return digests


# ------------------------------------------------------------------------------------------- the worker
VENV_HELP = ("Make the voice venv (docs/STUDIO.md), from amika-watch-bridge/. Intel Mac: python3.12 -m venv "
             "studio/.venv-voice && studio/.venv-voice/bin/pip install -r studio/requirements-voice-intel-mac.txt. "
             "Apple Silicon Mac, Linux, Windows: the same with python3 and studio/requirements-voice.txt "
             "(Windows: studio\\.venv-voice\\Scripts\\pip). Or give --voice-python.")


def default_python(explicit: Optional[str] = None) -> str:
    """--voice-python when given, else the studio's voice venv when it exists, else this python."""
    return explicit or voice_venv_python() or sys.executable


def default_worker_cmd(python: Optional[str] = None) -> list[str]:
    return [default_python(python), "-m", "studio.genie_worker"]


from .common import BRIDGE_DIR  # noqa: E402


def worker_env() -> dict[str, str]:
    """The worker runs in the output folder (Genie writes a Cache folder into its working directory: never the
    repository) and finds `studio` through PYTHONPATH."""
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join([str(BRIDGE_DIR)] + ([env["PYTHONPATH"]] if env.get("PYTHONPATH") else []))
    return env


class WorkerClient:
    """`genie_worker serve` as a child process (synchronous; the Bridge has its own async client)."""

    def __init__(self, cmd: Sequence[str], voice_json: Path, timeout_s: float = 300.0) -> None:
        self.proc = subprocess.Popen([*cmd, "serve", "--voice", str(voice_json)], cwd=Path(voice_json).parent,
                                     env=worker_env(), text=True, encoding="utf-8",
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        self.timeout_s = timeout_s
        self.n = 0
        self._lines: queue.Queue = queue.Queue()
        threading.Thread(target=self._pump, daemon=True).start()
        try:
            first = self._read()
        except StudioError as exc:
            self.close()
            raise StudioError(f"the Genie worker ({cmd[0]}) did not start: {exc}. {VENV_HELP}") from exc
        if not first.get("ready"):
            self.close()
            raise StudioError(f"the Genie worker ({cmd[0]}) did not start. {VENV_HELP}")

    def _pump(self) -> None:
        """Reads the worker's lines on a thread, so a worker that hangs cannot block the job for ever."""
        try:
            for line in self.proc.stdout:  # type: ignore[union-attr]
                self._lines.put(line)
        except (OSError, ValueError):
            pass
        self._lines.put("")

    def _read(self) -> dict:
        try:
            line = self._lines.get(timeout=self.timeout_s)
        except queue.Empty:
            self.proc.kill()
            raise StudioError(f"the Genie worker did not answer within {self.timeout_s:g} s and was stopped") from None
        if not line:
            raise StudioError("the Genie worker stopped")
        try:
            return json.loads(line)
        except ValueError:
            raise StudioError("the Genie worker answered something that is not JSON") from None

    def ask(self, **req) -> dict:
        self.n += 1
        assert self.proc.stdin is not None
        self.proc.stdin.write(json.dumps({"id": str(self.n), **req}) + "\n")
        self.proc.stdin.flush()
        return self._read()

    def close(self) -> None:
        if self.proc.poll() is None:
            try:
                assert self.proc.stdin is not None
                self.proc.stdin.close()
                self.proc.wait(10)
            except (subprocess.TimeoutExpired, OSError):
                self.proc.kill()
                self.proc.wait()


def cosine(a: Sequence[float], b: Sequence[float]) -> float:
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(y * y for y in b))
    return dot / (na * nb) if na and nb else 0.0


# ------------------------------------------------------------------------------------------- the job
def run(out_dir: Path, out: Out, *, openamika_dir: Optional[Path], character: str = "MekaHime_Amika",
        speaker: Optional[SpeakerFiles] = None, worker_cmd: Optional[Sequence[str]] = None,
        allow_unpinned: bool = False, genie_data: PinnedRepo = GENIE_DATA, fetcher: Callable = fetch,
        gpu_voice: Optional[Callable[[str], bytes]] = None, dry_run: bool = False) -> dict:
    folder = Path(out_dir) / "voice"
    folder.mkdir(parents=True, exist_ok=True)
    state = JobState(folder, "voice")
    worker_cmd = list(worker_cmd or default_worker_cmd())
    est = Estimator(4)

    if speaker is None:
        if openamika_dir is None:
            raise StudioError("Give --openamika (the folder OpenAmika is installed in) so the studio can find her voice.")
        speaker = locate(openamika_dir, character)
    out.say(f"Her voice: {speaker.character} ({speaker.language}), reference '{speaker.reference_audio.name}'")
    if speaker.language == "Chinese":
        out.say("  note: Genie's optional RoBERTa model for Chinese is not fetched (not pinned by this project); "
                "without it Genie feeds empty BERT features, which changes Chinese prosody. Japanese and English "
                "do not use it.")
    digests = check_pinned(speaker, allow_unpinned)
    out.say("  weights match OpenAmika's manifest" if not allow_unpinned else "  --allow-unpinned-voice: hashes recorded")

    data_dir = folder / "GenieData"
    t0 = time.monotonic()
    left = missing_bytes(genie_data, folder)
    out.say(f"Step 1/4: Genie resource pack ({genie_data.total_bytes / 1e6:.0f} MB, {left / 1e6:.0f} MB to download)")
    if not dry_run:
        fetcher(genie_data, folder, out)
    est.record(time.monotonic() - t0) if left and not dry_run else est.skip()

    onnx_dir = folder / "onnx"
    key = {"ckpt": digests[speaker.ckpt.name], "pth": digests[speaker.pth.name], "genie": GENIE_TTS_VERSION}
    out.say("Step 2/4: convert her GPT-SoVITS model to ONNX (Genie-TTS)")
    if state.done("convert", key):
        out.say("  already converted (resumed)")
        est.skip()
    elif dry_run:
        out.say("  dry run: not converted")
        est.skip()
    else:
        t0 = time.monotonic()
        if onnx_dir.exists():
            shutil.rmtree(onnx_dir)  # a half-written conversion from an interrupted run
        tmp = folder / "onnx.part"
        if tmp.exists():
            shutil.rmtree(tmp)
        r = subprocess.run([*worker_cmd, "convert", "--ckpt", str(speaker.ckpt), "--pth", str(speaker.pth),
                            "--out", str(tmp), "--data", str(data_dir)], cwd=folder, env=worker_env(),
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
        last = (r.stdout.strip().splitlines() or ["{}"])[-1]
        try:
            ok = json.loads(last).get("ok")
        except ValueError:
            ok = False
        if r.returncode != 0 or not ok:
            raise StudioError(f"Genie could not convert her model with {worker_cmd[0]}: that python must have "
                              f"genie-tts and torch. {VENV_HELP}")
        os.replace(tmp, onnx_dir)
        state.finish("convert", sorted(p for p in onnx_dir.rglob("*") if p.is_file()), key)
        est.record(time.monotonic() - t0)
    out.say("  " + est.line())

    out.say("Step 3/4: reference clip and voice.json")
    ref = folder / ("reference" + speaker.reference_audio.suffix.lower())
    shutil.copyfile(speaker.reference_audio, ref)
    voice = {"schema": VOICE_SCHEMA, "character": speaker.character, "language": speaker.language,
             "onnx_dir": "onnx", "genie_data": "GenieData", "reference_audio": ref.name,
             "reference_text": speaker.reference_text, "genie_tts": GENIE_TTS_VERSION, "sample_rate": 32000,
             "source_sha256": digests}
    voice_json = folder / "voice.json"
    atomic_write_json(voice_json, voice)
    est.skip()

    out.say("Step 4/4: measure speed and similarity on this computer")
    report: dict = {"schema": "amika-voice-report/1", "language": speaker.language, "lines": []}
    if dry_run:
        report["note"] = "dry run: not measured"
    else:
        report.update(measure(worker_cmd, voice_json, ref, TEST_LINES[speaker.language], out, gpu_voice))
    atomic_write_json(folder / "voice_report.json", report)
    if dry_run:
        out.say("Done (dry run): nothing converted, so the Bridge cannot speak with this folder.")
    else:
        out.say(f"Done. The Bridge loads {voice_json} (set FALLBACK_VOICE_DIR={folder}).")
    return report


def measure(worker_cmd: Sequence[str], voice_json: Path, reference: Path, lines: Sequence[str], out: Out,
            gpu_voice: Optional[Callable[[str], bytes]]) -> dict:
    from .lipsync import wav_from_pcm

    client = WorkerClient(worker_cmd, voice_json)
    try:
        ref_emb = client.ask(cmd="embed", wav_base64=base64.b64encode(reference.read_bytes()).decode())
        rows = []
        for line in lines:
            said = client.ask(cmd="say", text=line)
            if not said.get("ok"):
                rows.append({"chars": len(line), "ok": False, "error": said.get("error")})
                continue
            row = {"chars": len(line), "ok": True, "first_chunk_ms": said["first_chunk_ms"], "synth_ms": said["synth_ms"],
                   "audio_s": said["seconds"], "rtf": round(said["synth_ms"] / 1000 / max(said["seconds"], 1e-3), 3)}
            emb = client.ask(cmd="embed", wav_base64=said["wav_base64"])
            if ref_emb.get("ok") and emb.get("ok"):
                row["similarity_to_reference"] = round(cosine(ref_emb["embedding"], emb["embedding"]), 4)
            if gpu_voice is not None:
                try:
                    gpu = client.ask(cmd="embed", wav_base64=base64.b64encode(wav_from_pcm(gpu_voice(line))).decode())
                    if gpu.get("ok") and ref_emb.get("ok"):
                        row["gpu_voice_similarity_to_reference"] = round(cosine(ref_emb["embedding"], gpu["embedding"]), 4)
                except StudioError:
                    row["gpu_voice_similarity_to_reference"] = None
            rows.append(row)
            out.say(f"  {len(line)} chars: first audio {row['first_chunk_ms']} ms, real-time factor {row['rtf']}"
                    + (f", similarity {row['similarity_to_reference']}" if "similarity_to_reference" in row else ""))
    finally:
        client.close()
    good = [r for r in rows if r.get("ok")]
    summary = {"lines": rows}
    if good:
        summary["first_chunk_ms_mean"] = round(sum(r["first_chunk_ms"] for r in good) / len(good))
        summary["rtf_mean"] = round(sum(r["rtf"] for r in good) / len(good), 3)
        sims = [r["similarity_to_reference"] for r in good if "similarity_to_reference" in r]
        if sims:
            summary["similarity_mean"] = round(sum(sims) / len(sims), 4)
    return summary
