"""`amika-studio lines` (studio/lines.py, D-69) with the fake Genie worker, and the Bridge's side of it
(bridge/fallback_voice.py PremadeLines and TalkMarker; the hourly clip asks the made lines first)."""
from __future__ import annotations

import base64
import io
import json
import os
import wave

import pytest

from bridge import fallback_voice as fv
from fakes.genie import fake_python
from studio import cli, lines
from studio.common import Out, StudioError
from test_fallback_voice import AUTH, make_voice_dir, voice_env  # noqa: F401  (fixture)


def worker(tmp_path):
    return [str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"]


def studio_out(tmp_path):
    """<out>/voice with a voice.json, as `amika-studio voice` leaves it."""
    out = tmp_path / "studio"
    out.mkdir()
    make_voice_dir(tmp_path).rename(out / "voice")
    return out


def run(tmp_path, out_dir, texts=("It's 3pm.", "It's 4pm."), **kw):
    s = io.StringIO()
    args = dict(texts=list(texts), worker_cmd=worker(tmp_path), memory=lambda: 12.0, pressure=lambda: "normal",
                quiet_s=0.0, poll_s=0.01)
    args.update(kw)
    return lines.run(out_dir, Out(s), **args), s.getvalue()


def test_the_built_in_lines_are_the_iphones_hourly_wording():
    built = lines.hourly_lines()
    assert len(built) == 48 == len(set(built))
    for expected in ("It's 12am.", "It's 3am.", "It's 12pm.", "It's 3pm.", "It's 11pm.", "It's 00:00.", "It's 15:00."):
        assert expected in built  # AmikaCore TimeText.spoken: "3pm", "12am"; 24h "15:00"
    assert "It's 0am." not in built and "It's 24:00." not in built


def test_her_acknowledgments_are_built_in_and_come_first():
    built = lines.built_in_lines()
    assert built[:5] == ["Mm.", "Hmm.", "Okay.", "Let me think.", "Let me see."] and len(built) == 53 == len(set(built))


def test_studio_and_bridge_name_a_line_the_same_way():
    for text in ("It's 3pm.", "  It's   3pm. ", "こんにちは"):
        assert lines.line_key(text) == fv.line_key(text)
    assert lines.line_key("It's 3pm.") == lines.line_key(" It's  3pm. ") != lines.line_key("It's 4pm.")
    assert (lines.TALK_MARKER, lines.LINES_SCHEMA, lines.LINE_RATE) == (fv.TALK_MARKER, fv.LINES_SCHEMA, fv.LINE_RATE)


def test_lines_file(tmp_path):
    f = tmp_path / "more.txt"
    f.write_text("# greetings\nGood morning.\n\n  Sleep   well. \n", encoding="utf-8")
    assert lines.read_lines_file(f) == ["Good morning.", "Sleep well."]
    f.write_text("x" * 301, encoding="utf-8")
    with pytest.raises(StudioError, match="longer than 300"):
        lines.read_lines_file(f)
    with pytest.raises(StudioError, match="cannot read"):
        lines.read_lines_file(tmp_path / "missing.txt")


def test_lines_are_made_as_24k_wav_and_a_rerun_makes_nothing(tmp_path):
    out = studio_out(tmp_path)
    report, said = run(tmp_path, out)
    assert report["made"] == 2 and report["left"] == 0 and report["stopped"] == "", said
    folder = out / "voice" / "lines"
    index = json.loads((folder / "index.json").read_text())
    assert index["schema"] == "amika-premade-lines/1" and set(index["lines"]) == {lines.line_key("It's 3pm."), lines.line_key("It's 4pm.")}
    assert "It's" not in (folder / "index.json").read_text()  # hashes only, no text
    with wave.open(str(folder / f"{lines.line_key('It' + chr(39) + 's 3pm.')}.wav")) as w:
        assert (w.getframerate(), w.getnchannels(), w.getsampwidth()) == (24_000, 1, 2) and w.getnframes() > 2400
    assert json.loads((out / "voice" / "voice-lines.json").read_text())["text_language"] == "English"
    again, said = run(tmp_path, out)
    assert again["made"] == 0 and again["already"] == 2 and "Nothing to do" in said


def test_a_changed_voice_makes_the_lines_again(tmp_path):
    out = studio_out(tmp_path)
    run(tmp_path, out)
    vj = out / "voice" / "voice.json"
    vj.write_text(json.dumps({**json.loads(vj.read_text()), "reference_text": "other"}))
    report, said = run(tmp_path, out)
    assert report["made"] == 2 and "making them again" in said


def test_without_her_voice_it_says_what_to_run(tmp_path):
    with pytest.raises(StudioError, match="amika-studio voice"):
        run(tmp_path, tmp_path / "empty")


def test_it_does_not_start_when_memory_is_short_unless_forced(tmp_path):
    out = studio_out(tmp_path)
    report, said = run(tmp_path, out, memory=lambda: 3.2)
    assert report["stopped"] == "memory" and report["made"] == 0 and report["left"] == 2
    assert "3.2 GiB" in said and "--force-memory" in said and not (out / "voice" / "lines").exists()
    report, _ = run(tmp_path, out, memory=lambda: 3.2, force_memory=True)
    assert report["made"] == 2


def test_memory_pressure_between_lines_stops_it_and_keeps_what_is_made(tmp_path):
    out = studio_out(tmp_path)
    levels = iter(["warn"])
    report, said = run(tmp_path, out, pressure=lambda: next(levels))
    assert report["stopped"] == "memory" and report["made"] == 1 and report["left"] == 1 and "pressure (warn)" in said
    report, _ = run(tmp_path, out)
    assert report["already"] == 1 and report["made"] == 1


def test_an_unreadable_memory_figure_does_not_block(tmp_path):
    report, _ = run(tmp_path, studio_out(tmp_path), memory=lambda: None, pressure=lambda: None)
    assert report["made"] == 2


def test_it_waits_while_talk_runs_and_starts_no_worker_meanwhile(tmp_path):
    out = studio_out(tmp_path)
    answers = iter([True, True, True])  # busy at first, then quiet for good
    started = []

    def factory():
        started.append(len(started))
        from studio.voice import WorkerClient
        return WorkerClient(worker(tmp_path), out / "voice" / "voice-lines.json")

    busy_seen = []

    def talking():
        value = next(answers, False)
        if value:
            busy_seen.append(len(started))
        return value

    report, said = run(tmp_path, out, talking=talking, client_factory=factory)
    assert report["made"] == 2 and "waiting for a quiet minute" in said
    assert busy_seen and set(busy_seen) == {0}  # no worker existed while Talk ran


def test_talk_that_never_ends_stops_the_job(tmp_path):
    out = studio_out(tmp_path)
    report, said = run(tmp_path, out, talking=lambda: True, wait_talk_s=0.05)
    assert report["stopped"] == "talk" and report["made"] == 0 and "Talk kept running" in said


def test_talk_beginning_mid_line_kills_the_worker_and_the_line_is_made_later(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_HANG", "1")  # the first worker never finishes its line
    out = studio_out(tmp_path)
    state = {"clients": [], "calls": 0}

    def factory():
        from studio.voice import WorkerClient
        if state["clients"]:
            monkeypatch.delenv("FAKE_GENIE_HANG", raising=False)
        c = WorkerClient(worker(tmp_path), out / "voice" / "voice-lines.json")
        state["clients"].append(c)
        return c

    def talking():
        # quiet until the first line is being made, busy for a moment, then quiet again
        if len(state["clients"]) == 1 and state["clients"][0].proc.poll() is None:
            state["calls"] += 1
            return state["calls"] >= 3
        return False

    report, said = run(tmp_path, out, talking=talking, client_factory=factory)
    assert report["made"] == 2 and "Talk began" in said, said
    assert len(state["clients"]) == 2 and state["clients"][0].proc.poll() is not None  # the first worker was killed


def test_a_worker_that_fails_stops_the_job_plainly(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_FAIL", "1")
    report, said = run(tmp_path, studio_out(tmp_path))
    assert report["stopped"] == "worker" and report["made"] == 0 and "could not say line 1" in said


def test_talk_marker_of_a_dead_bridge_is_ignored(tmp_path):
    assert lines.talk_running(tmp_path) is False
    (tmp_path / "talk.busy").write_text(json.dumps({"pid": os.getpid()}))
    assert lines.talk_running(tmp_path) is True
    assert lines.talk_running(tmp_path, pid_alive=lambda pid: False) is False
    (tmp_path / "talk.busy").write_text("not json")
    assert lines.talk_running(tmp_path) is False


def test_memory_readings():
    vm = ("Mach Virtual Memory Statistics: (page size of 4096 bytes)\nPages free:        262144.\n"
          "Pages active:      999999.\nPages inactive:    262144.\nPages speculative: 0.\nPages purgeable:   0.\n")
    assert lines.available_memory_gib("Darwin", run=lambda argv: vm) == 2.0
    assert lines.available_memory_gib("Darwin", run=lambda argv: "garbage") is None
    assert lines.available_memory_gib("Windows") is None
    assert lines.memory_pressure("Darwin", run=lambda argv: "2\n") == "warn"
    assert lines.memory_pressure("Darwin", run=lambda argv: "x") is None and lines.memory_pressure("Linux") is None


def test_cli_lines_job_and_dry_run(tmp_path):
    out = studio_out(tmp_path)
    s = io.StringIO()
    rc = cli.main(["--out", str(out), "lines", "--no-built-in"], out=Out(s))
    assert rc == 2 and "no lines to make" in s.getvalue()
    more = tmp_path / "more.txt"
    more.write_text("Good morning.\n")
    s = io.StringIO()
    rc = cli.main(["--out", str(out), "lines", "--lines", str(more)], out=Out(s), worker_cmd=worker(tmp_path),
                  memory=lambda: 12.0, pressure=lambda: None, quiet_s=0.0)
    assert rc == 0 and "54 wanted" in s.getvalue() and "Done: 54 lines" in s.getvalue(), s.getvalue()
    index = json.loads((out / "voice" / "lines" / "index.json").read_text())["lines"]
    assert list(index)[:4] == [lines.line_key(t) for t in ("Mm.", "Hmm.", "Okay.", "Let me think.")]  # made first
    (out / "dry-run").mkdir()
    (out / "dry-run" / "voice").mkdir()
    (out / "dry-run" / "voice" / "voice.json").write_text((out / "voice" / "voice.json").read_text())
    s = io.StringIO()
    assert cli.main(["--out", str(out), "--dry-run", "lines"], out=Out(s)) == 0 and "nothing rendered" in s.getvalue()
    assert not (out / "dry-run" / "voice" / "lines").exists()


# --- the Bridge's side ---

def made_lines(tmp_path, folder, texts=("It's 3pm.",)):
    out = tmp_path / "studio2"
    out.mkdir()
    (out / "voice").symlink_to(folder, target_is_directory=True)
    report, said = run(tmp_path, out, texts=texts)
    assert report["made"] == len(texts), said


def test_premade_lines_answer_only_the_exact_line(tmp_path):
    folder = make_voice_dir(tmp_path)
    made_lines(tmp_path, folder)
    p = fv.PremadeLines(folder)
    pcm = p.get("It's  3pm.")
    assert pcm and len(pcm) % 2 == 0 and p.count() == 1 and p.hits == 1
    assert p.get("It's 3pm. You have 2 that need you.") is None and p.get("It's 4pm.") is None
    key = fv.line_key("It's 3pm.")
    (folder / "lines" / f"{key}.wav").write_bytes(b"not a wav")
    assert p.get("It's 3pm.") is None  # an unreadable file is no line
    assert fv.PremadeLines(tmp_path / "nowhere").get("It's 3pm.") is None


def test_hourly_clip_plays_the_made_line_without_running_the_voice(make_client, voice_env, tmp_path):
    made_lines(tmp_path, voice_env)
    with make_client() as c:
        exact = c.post("/hourly/clip", json={"text": "It's 3pm.", "hour": "2026-12-01T15:00:00-05:00"}, headers=AUTH).json()
        status = c.get("/voice/fallback", headers=AUTH).json()
        other = c.post("/hourly/clip", json={"text": "It's 3pm. You have 2 that need you.", "hour": "2026-12-01T15:00:00-05:00"},
                       headers=AUTH).json()
        after = c.get("/voice/fallback", headers=AUTH).json()
    assert exact["voice"] == "amika" and exact["error"] == ""
    assert status["premade_lines"] == 1 and status["premade_hits"] == 1 and status["uses"] == 0  # no worker ran
    assert other["voice"] == "amika" and after["uses"] == 1 and after["premade_hits"] == 1  # spoken as before
    made = (voice_env / "lines" / f"{fv.line_key('It' + chr(39) + 's 3pm.')}.wav").read_bytes()
    assert base64.b64decode(exact["audio_base64"])[44:] == made[44:]


def test_talk_marker_exists_only_while_a_talk_request_is_answered(make_client, voice_env):
    marker = voice_env / "talk.busy"
    seen = {}

    async def slow_app(scope, receive, send):
        seen["during"] = marker.is_file() and json.loads(marker.read_text()) == {"pid": os.getpid()}
        await send({"type": "http.response.start", "status": 200, "headers": []})
        await send({"type": "http.response.body", "body": b"ok"})

    import asyncio

    marker.write_text("stale")
    m = fv.TalkMarker(slow_app, voice_env)
    assert not marker.exists()  # a stale marker is cleared at start

    async def call(path):
        async def receive():
            return {"type": "http.request", "body": b""}

        async def send(_message):
            return None

        await m({"type": "http", "path": path, "method": "POST"}, receive, send)

    asyncio.run(call("/talk"))
    assert seen["during"] is True and not marker.exists()
    asyncio.run(call("/digest"))
    assert seen["during"] is False  # other paths never mark
    with make_client() as c:  # and it is installed in the real app
        assert any(mw.cls is fv.TalkMarker for mw in c.app.user_middleware)
        c.post("/talk", json={}, headers=AUTH)  # even a refused request leaves no marker behind
    assert not marker.exists()
