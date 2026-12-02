"""`amika-studio voice` (studio/voice.py) with a fake Genie worker (tests/fakes/genie.py) and stand-in voice files:
no genie_tts, no torch, no download, never her files."""
from __future__ import annotations

import hashlib
import io
import json
from pathlib import Path

import pytest

from studio import cli, voice
from studio.common import Out, StudioError
from studio.download import PinnedFile, PinnedRepo
from studio.lipsync import synthetic_voice, wav_from_pcm
from fakes.genie import fake_python

GIB = 1024 ** 3
SMI = "NVIDIA GeForce RTX 4090, 24564, 23000, 560.94\n"


def openamika(tmp_path: Path, language="Japanese", emotions=None) -> Path:
    root = tmp_path / "OpenAmika"
    folder = root / "vendor" / "tts-engine" / "Speakers" / "Stand_In"
    (folder / "references").mkdir(parents=True)
    (folder / "character.json").write_text(json.dumps({"character_id": "Stand_In", "language": language}))
    (folder / "Stand_In.ckpt").write_bytes(b"stand-in gpt weights")
    (folder / "Stand_In.pth").write_bytes(b"stand-in sovits weights" * 10)
    (folder / "references" / "calm.wav").write_bytes(wav_from_pcm(synthetic_voice()("ああああああ。")))
    (folder / "references" / "happy.wav").write_bytes(wav_from_pcm(synthetic_voice()("いいいいいい。")))
    table = emotions or {"_comment": {"audio": "x"}, "happy1": {"audio": "happy.wav", "text": "はい"},
                         "neutral1": {"audio": "calm.wav", "text": "ああ"}}
    (folder / "references" / "emotions.json").write_text(json.dumps(table, ensure_ascii=False))
    return root


def tiny_data() -> PinnedRepo:
    data = b"stand-in resource"
    return PinnedRepo("High-Logic/Genie", "b" * 40, "MIT", (PinnedFile("GenieData/x.onnx", len(data), hashlib.sha256(data).hexdigest()),))


def fake_fetch(pin, folder, out):
    for f in pin.files:
        (Path(folder) / f.path).parent.mkdir(parents=True, exist_ok=True)
        (Path(folder) / f.path).write_bytes(b"stand-in resource")


def run(tmp_path, **kw):
    s = io.StringIO()
    args = dict(openamika_dir=kw.pop("openamika_dir", None) or openamika(tmp_path), character="Stand_In", allow_unpinned=True,
                worker_cmd=[str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"],
                genie_data=tiny_data(), fetcher=fake_fetch)
    args.update(kw)
    return voice.run(tmp_path / "out", Out(s), **args), s.getvalue()


def test_locate_picks_her_neutral_reference(tmp_path):
    sp = voice.locate(openamika(tmp_path), "Stand_In")
    assert sp.reference_audio.name == "calm.wav" and sp.reference_text == "ああ" and sp.language == "Japanese"


def test_locate_explains_what_is_missing(tmp_path):
    with pytest.raises(StudioError, match="character.json missing"):
        voice.locate(tmp_path, "Nobody")
    with pytest.raises(StudioError, match="Genie speaks"):
        voice.locate(openamika(tmp_path / "k", language="Korean"), "Stand_In")


def test_unknown_weights_are_refused_before_anything_unpickles_them(tmp_path):
    sp = voice.locate(openamika(tmp_path), "Stand_In")
    with pytest.raises(StudioError, match="not in OpenAmika's manifest"):
        voice.check_pinned(sp, allow_unpinned=False)
    assert set(voice.check_pinned(sp, allow_unpinned=True)) == {"Stand_In.ckpt", "Stand_In.pth"}


def test_weights_matching_openamikas_manifest_pass(tmp_path, monkeypatch):
    sp = voice.locate(openamika(tmp_path), "Stand_In")
    pins = {p.name: (p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest()) for p in (sp.ckpt, sp.pth)}
    monkeypatch.setattr(voice, "HER_VOICE_FILES", pins)
    voice.check_pinned(sp, allow_unpinned=False)
    sp.pth.write_bytes(b"swapped")
    with pytest.raises(StudioError, match="does not match"):
        voice.check_pinned(sp, allow_unpinned=False)


def test_full_run_converts_writes_voice_json_and_measures(tmp_path):
    report, text = run(tmp_path, gpu_voice=lambda line: synthetic_voice()("ああああああ。"))
    folder = tmp_path / "out" / "voice"
    v = json.loads((folder / "voice.json").read_text())
    assert v["schema"] == "amika-fallback-voice/1" and v["language"] == "Japanese" and v["onnx_dir"] == "onnx"
    assert (folder / v["reference_audio"]).is_file() and sorted(p.name for p in (folder / "onnx").iterdir())
    assert set(v["source_sha256"]) == {"Stand_In.ckpt", "Stand_In.pth"}
    assert len(report["lines"]) == 3 and report["rtf_mean"] > 0 and "similarity_mean" in report
    assert all("gpu_voice_similarity_to_reference" in r for r in report["lines"])
    assert all("text" not in r for r in report["lines"])  # numbers only
    assert json.loads((folder / "voice_report.json").read_text())["first_chunk_ms_mean"] == 40


def test_rerun_resumes_without_converting_again(tmp_path):
    run(tmp_path)
    _, text = run(tmp_path, openamika_dir=tmp_path / "OpenAmika")
    assert "already converted (resumed)" in text


def test_changed_weights_convert_again(tmp_path):
    run(tmp_path)
    (tmp_path / "OpenAmika" / "vendor" / "tts-engine" / "Speakers" / "Stand_In" / "Stand_In.pth").write_bytes(b"new")
    _, text = run(tmp_path, openamika_dir=tmp_path / "OpenAmika")
    assert "already converted" not in text


def test_failed_conversion_leaves_no_half_model(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_CONVERT_FAIL", "1")
    with pytest.raises(StudioError, match="could not convert"):
        run(tmp_path)
    assert not (tmp_path / "out" / "voice" / "onnx").exists()


def test_dry_run_converts_nothing_and_measures_nothing(tmp_path):
    report, text = run(tmp_path, dry_run=True, fetcher=lambda *a: pytest.fail("no download in a dry run"))
    assert report["note"] == "dry run: not measured" and not (tmp_path / "out" / "voice" / "onnx").exists()


def test_cli_dry_run_voice_needs_no_files(tmp_path):
    s = io.StringIO()
    rc = cli.main(["--out", str(tmp_path), "--dry-run", "voice"], out=Out(s), run_cmd=lambda a: SMI,
                  free_of=lambda p: 100 * GIB)
    assert rc == 0, s.getvalue()
    assert (tmp_path / "dry-run" / "voice" / "voice.json").is_file() and "Bridge cannot speak" in s.getvalue()


def test_the_bridge_loads_what_the_job_wrote(tmp_path):
    """The folder `amika-studio voice` writes is the folder bridge/fallback_voice.py speaks from."""
    import asyncio
    import logging

    from bridge.fallback_voice import FallbackVoice

    run(tmp_path)
    v = FallbackVoice(tmp_path / "out" / "voice", [str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"],
                      logging.getLogger("t"))

    async def go():
        try:
            return await v.synthesize("こんにちは")
        finally:
            await v.close()

    assert len(asyncio.run(go())) > 0 and v.status()["measured"]["rtf_mean"] > 0
