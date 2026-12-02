"""studio/measure_voice.py: the stand-in voice measurement (what .github/workflows/studio-mac-measure.yml runs on an
Intel macOS runner). Here: the arithmetic, the peak-memory parsing and the Genie path against the fake worker."""
from __future__ import annotations

import json
import stat
import wave

import pytest

from fakes.genie import fake_python
from studio import measure_voice as mv


def test_peak_memory_is_read_from_macos_and_gnu_time():
    mac = "        1.23 real         0.50 user         0.10 sys\n           734003200  maximum resident set size\n"
    gnu = "\tMaximum resident set size (kbytes): 204800\n"
    assert mv.peak_rss_mib(mac) == 700.0
    assert mv.peak_rss_mib(gnu) == 200.0
    assert mv.peak_rss_mib("no such line") is None


def test_timed_wraps_the_command_and_passes_later_arguments_on(tmp_path, monkeypatch):
    tool = tmp_path / "time"
    tool.write_text('#!/bin/sh\nshift\necho "1048576  maximum resident set size" >&2\nexec "$@"\n')
    tool.chmod(tool.stat().st_mode | stat.S_IXUSR)
    monkeypatch.setattr(mv, "TIME_TOOL", str(tool))
    import subprocess

    cmd = mv.timed(["/bin/echo", "a"], tmp_path / "t.txt", system="Darwin")
    r = subprocess.run([*cmd, "b c"], capture_output=True, text=True)
    assert r.stdout.strip() == "a b c"
    assert mv.peak_rss_mib((tmp_path / "t.txt").read_text()) == 1.0


def test_timed_without_the_tool_leaves_the_command_alone(tmp_path, monkeypatch):
    monkeypatch.setattr(mv, "TIME_TOOL", str(tmp_path / "missing"))
    assert mv.timed(["x", "y"], tmp_path / "t.txt") == ["x", "y"]


def test_row_and_summary():
    rows = [mv.row("a", 1.0, 3.0, 2.0), mv.row("b", 0.5, 1.0, 2.0), {"ok": False, "text": "c", "error": "no_audio"}]
    assert rows[0]["rtf"] == 1.5 and rows[1]["rtf"] == 0.5
    s = mv.summarise(rows)
    assert s["lines_ok"] == 2 and s["lines"] == 3
    assert s["first_audio_s"] == {"first_line": 1.0, "mean": 0.75, "min": 0.5, "max": 1.0}
    assert s["rtf"] == {"mean": 1.0, "min": 0.5, "max": 1.5}
    assert mv.summarise([{"ok": False}]) == {"lines_ok": 0, "lines": 1}


def test_replies_are_two_sentences_each():
    for lines in mv.REPLIES.values():
        assert len(lines) == 3
        for line in lines:
            assert sum(line.count(c) for c in "。？.?") == 2, line


def test_reference_is_synthetic_and_voice_json_points_at_it(tmp_path):
    path = mv.write_reference(tmp_path, "Japanese")
    voice = json.loads(path.read_text(encoding="utf-8"))
    assert voice["reference_audio"] == "reference.wav" and voice["language"] == "Japanese"
    assert voice["character"] == "stand-in" and voice["reference_text"] == "".join(mv.REFERENCE_LINES)
    with wave.open(str(tmp_path / "reference.wav")) as w:
        assert w.getframerate() == 24_000 and 3.0 < w.getnframes() / 24_000 < 10.0  # Genie wants 3-10 s


def test_genie_measurement_through_the_fake_worker(tmp_path, monkeypatch):
    monkeypatch.setattr(mv, "TIME_TOOL", str(tmp_path / "missing"))
    (tmp_path / "onnx").mkdir()
    (tmp_path / "GenieData").mkdir()
    r = mv.measure_genie(tmp_path, str(fake_python(tmp_path / "bin")), "Japanese", timeout_s=30)
    assert r["ok"] and r["lines_ok"] == 3 and r["language"] == "Japanese"
    assert r["rtf"]["mean"] > 0 and r["peak_rss_mib"] is None and "load_s" in r


def test_genie_measurement_reports_a_worker_that_does_not_start(tmp_path, monkeypatch):
    monkeypatch.setattr(mv, "TIME_TOOL", str(tmp_path / "missing"))
    r = mv.measure_genie(tmp_path, "/bin/false", "Japanese", timeout_s=30)
    assert r["ok"] is False and "did not start" in r["error"]


def test_cli_writes_the_result_and_fails_when_nothing_spoke(tmp_path, monkeypatch):
    monkeypatch.setattr(mv, "TIME_TOOL", str(tmp_path / "missing"))
    out = tmp_path / "r.json"
    rc = mv.main(["genie", "--folder", str(tmp_path), "--python", "/bin/false", "--out", str(out)])
    assert rc == 1 and json.loads(out.read_text(encoding="utf-8"))["ok"] is False
    with pytest.raises(SystemExit):
        mv.main(["genie", "--folder", str(tmp_path), "--python", "x", "--out", str(out), "--language", "Klingon"])
