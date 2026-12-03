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


def test_genie_times_the_typical_hourly_lines_and_says_how_far_ahead_to_start(tmp_path, monkeypatch):
    """Own-voice brief: render times of a typical hourly line (time + a two-name digest), and the start ahead."""
    monkeypatch.setattr(mv, "TIME_TOOL", str(tmp_path / "missing"))
    (tmp_path / "onnx").mkdir()
    (tmp_path / "GenieData").mkdir()
    r = mv.measure_genie(tmp_path, str(fake_python(tmp_path / "bin")), "English", timeout_s=30, texts="hourly")
    assert r["ok"] and r["texts"] == "hourly" and r["lines_ok"] == len(mv.HOURLY)
    assert [row["text"] for row in r["rows"]] == mv.HOURLY and any("2 that need you" in t for t in mv.HOURLY)
    ahead = r["start_ahead"]
    slowest = max(row["synth_s"] for row in r["rows"])
    assert ahead["slowest_line_s"] == slowest and ahead["warm_start_s"] == round(slowest * 1.5, 1)
    assert ahead["cold_start_s"] >= ahead["warm_start_s"]
    assert mv.ahead({"rows": [{"ok": False}]}) is None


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


def test_ollama_tokens_per_second_and_process_memory():
    assert mv.tokens_per_s({"eval_count": 80, "eval_duration": 10_000_000_000}) == 8.0
    assert mv.tokens_per_s({}) is None and mv.tokens_per_s({"eval_count": 1, "eval_duration": 0}) is None
    ps = ("  5242880 /x/.venv-voice/bin/python -m studio.genie_worker serve --voice v.json\n"
          "  1048576 /Users/r/ollama/ollama serve\n  3145728 /Users/r/ollama/ollama runner --model m\n"
          "     2048 /bin/zsh\nRSS COMMAND\n")
    assert mv.rss_mib(ps) == {"genie": 5120.0, "ollama": 4096.0}
    assert mv.rss_mib("") == {"genie": 0.0, "ollama": 0.0}


def test_beside_measures_the_job_next_to_a_model_and_reruns_forced_when_the_guard_stops_it(tmp_path, monkeypatch):
    """The whole flow with a fake Ollama and a fake `python -m studio ... lines` (a script that writes the log and the
    report): the guard's stop is reported and the job is run again with --force-memory."""
    import sys

    folder = tmp_path / "out" / "voice"
    folder.mkdir(parents=True)
    fake = tmp_path / "fakepy"
    fake.write_text(f"""#!{sys.executable}
import json, sys, time
forced = "--force-memory" in sys.argv
print("== lines ==", flush=True)
if forced:
    print("  voice loaded in 1 s", flush=True); print("  1/52: 1.0 s of audio in 2.0 s", flush=True); time.sleep(2.5)
report = {{"stopped": "" if forced else "memory", "made": 52 if forced else 0, "left": 0 if forced else 52,
          "audio_s": 60.0 if forced else 0, "made_in_s": 120.0 if forced else 0, "rtf_mean": 2.0 if forced else None}}
json.dump(report, open({str(folder / "lines_report.json")!r}, "w"))
""")
    fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
    monkeypatch.setattr(mv.sys, "executable", str(fake))
    asked = []
    monkeypatch.setattr(mv, "ask_ollama", lambda model, url: asked.append(model) or {"tokens_per_s": 8.0 if len(asked) <= 3 else 4.0,
                                                                                 "tokens": 80, "wall_s": 1.0})
    monkeypatch.setattr(mv, "rss_mib", lambda text: {"genie": 5300.0, "ollama": 4200.0})
    r = mv.measure_beside(tmp_path / "out", "gemma3:4b")
    assert r["guard_stopped_the_job"] is True and r["first_run"]["stopped"] == "memory"
    assert r["forced_run"]["made"] == 52 and r["forced_run"]["rtf_mean"] == 2.0
    assert r["ollama_alone"]["tokens_per_s"] == 8.0 and r["ollama_during_render"]["tokens_per_s"] == 4.0
    assert r["peak_rss_mib"] == {"genie": 5300.0, "ollama": 4200.0} and r["ok"] is True
