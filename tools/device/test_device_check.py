"""The device check (tools/device, docs/PHONE_EYES.md) against a made-up phone (tools/device/fake.py) and a fake iph.
No real phone, no identifiers, no screenshots kept: every folder is the test's own temporary one."""
from __future__ import annotations

import ast
import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from tools.device import __main__ as cli  # noqa: E402
from tools.device import checks, driver, walk  # noqa: E402
from tools.device.checks import FAIL, NOT_MEASURED, PASS  # noqa: E402
from tools.device.driver import DriverError, Element, IphDriver, Rect, Screen, parse_screen  # noqa: E402
from tools.device.fake import FakePhone  # noqa: E402
from tools.device.report import render  # noqa: E402
from tools.device.walk import ShotStore, Walk  # noqa: E402

T0 = datetime(2026, 3, 4, 15, 0, tzinfo=timezone.utc)


class Ticks:
    """A clock the walk's waits read, moved by its sleeps (no real waiting)."""

    def __init__(self):
        self.t = 0.0
        self.slept: list[float] = []

    def clock(self):
        return self.t

    def sleep(self, s):
        self.slept.append(s)
        self.t += s


def walk_with(phone, tmp_path, **kw):
    ticks = Ticks()
    store = ShotStore(tmp_path / "store", now=lambda: T0)
    return Walk(phone, store, sleep=ticks.sleep, clock=ticks.clock, **kw), ticks


def verdicts(run):
    return {s.name: s.verdict for s in run.steps}


# ---- the walk ----

def test_a_good_phone_passes_every_step(tmp_path):
    phone = FakePhone()
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    assert verdicts(run) == {n: PASS for n in ("launch", "home", "settings", "watch", "typed_turn", "lite")}
    assert run.verdict == PASS
    assert phone.typed == [walk.TYPED_LINE]
    assert sorted(p.name for p in run.folder.glob("*.png")) == [
        "01-launch.png", "02-home.png", "03-settings.png", "04-watch.png", "05-typed_turn.png", "06-lite.png"]
    # The tab is tried as a tab first, then as a button (the fake reads tabs as buttons).
    taps = [c[1] for c in phone.calls if c[0] == "tap"]
    assert taps[:2] == ['role=tab label="Amika"', 'role=button label="Amika"']


def test_each_step_starts_from_a_fresh_launch(tmp_path):
    phone = FakePhone()
    w, _ = walk_with(phone, tmp_path)
    w.run()
    assert [c for c in phone.calls if c[0] == "launch"] == [("launch", "Amika", True)] * 6


@pytest.mark.parametrize("knob, step, words", [
    ({"face_flat": True}, "home", "one flat colour"),
    ({"face_missing": True}, "home", "isn't on this screen"),
    ({"banner": "storageFullBanner"}, "launch", "storageFullBanner"),
    ({"text_off_edge": True}, "settings", "past the screen's edge"),
    ({"watch_line": "No Apple Watch is paired with this iPhone."}, "watch", "No Apple Watch is paired"),
    ({"lite_line": "Lite Amika needs Apple Intelligence: turn it on in iPhone Settings."}, "lite", "Apple Intelligence"),
    ({"answer_after_reads": -1}, "typed_turn", "No answer from her"),
    ({"fail_tap": "id=settingsSetup"}, "watch", "didn't do it"),
])
def test_each_fault_fails_its_step_and_says_why(knob, step, words, tmp_path):
    w, _ = walk_with(FakePhone(**knob), tmp_path)
    run = w.run()
    got = next(s for s in run.steps if s.name == step)
    assert got.verdict == FAIL and run.verdict == FAIL
    said = " ".join(got.lines + [c.line for c in got.checks])
    assert words in said


def test_waits_poll_and_stop_at_their_bound(tmp_path):
    w, ticks = walk_with(FakePhone(answer_after_reads=-1), tmp_path)
    w.run()
    assert ticks.slept and set(ticks.slept) == {walk.POLL_S}
    assert walk.TURN_WAIT_S <= ticks.t <= walk.TURN_WAIT_S + walk.POLL_S + 0.001
    assert walk.DEVICE_DAY_WAIT_S <= 600


def test_device_day_runs_the_scripted_turns_and_keeps_the_numbers(tmp_path):
    w, _ = walk_with(FakePhone(), tmp_path)
    run = w.run(device_day=True)
    assert verdicts(run)["device_day"] == PASS
    assert (run.folder / "device-day.txt").read_text().startswith("first_sound_script")
    assert "first_sound_script" in render(run)


def test_device_day_on_the_simulator_is_a_fail(tmp_path):
    w, _ = walk_with(FakePhone(where="Measured on: simulator, not the phone"), tmp_path)
    run = w.run(device_day=True)
    assert verdicts(run)["device_day"] == FAIL


def test_the_report_holds_verdicts_and_file_names_only(tmp_path):
    phone = FakePhone(watch_line="Amika is on your Watch but not answering now. Open Amika on your Watch.")
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    text = render(run)
    assert text.startswith("# Device check: FAIL")
    assert "| watch (04-watch.png) | FAIL |" in text
    assert "Still by hand" in text and "WATCH_CHECK_16" in text
    assert "It's a made-up quarter past three." not in text  # her answer is not in the report
    assert walk.TYPED_LINE not in text


# ---- the screenshot store ----

def test_screenshots_never_go_into_the_repository():
    for inside in (ROOT, ROOT / "docs", ROOT / "tools" / "device"):
        with pytest.raises(ValueError):
            ShotStore(inside)


def test_the_store_keeps_few_runs_and_none_too_old(tmp_path):
    clock = {"now": T0}
    store = ShotStore(tmp_path / "s", keep_runs=3, keep_days=7, now=lambda: clock["now"])
    made = []
    for i in range(5):
        clock["now"] = T0 + timedelta(minutes=i)
        made.append(store.new_run())
        (made[-1] / "x.png").write_bytes(b"made up")
    store.prune()
    assert [p.name for p in store.runs()] == [p.name for p in made[-3:]]
    clock["now"] = T0 + timedelta(days=8)
    store.prune()
    assert store.runs() == []


def test_run_folders_are_private(tmp_path):
    folder = ShotStore(tmp_path / "s", now=lambda: T0).new_run()
    assert folder.stat().st_mode & 0o077 == 0


# ---- the checks ----

def test_face_check_reads_the_pixels_inside_her_frame(tmp_path):
    phone = FakePhone()
    phone.launch("Amika")
    shot = tmp_path / "s.png"
    phone.screenshot(shot)
    screen = phone.read()
    assert checks.face_drawn(screen, shot).verdict == PASS
    assert checks.face_drawn(screen, None).verdict == NOT_MEASURED
    tiny = Screen(440, 956, None, [Element("image", "amikaFace", frame=Rect(0, 0, 10, 10))])
    assert checks.face_drawn(tiny, shot).verdict == FAIL


def test_text_check_ignores_a_buttons_own_label_but_not_clashing_text():
    ok = Screen(440, 956, None, [Element("button", label="Send", frame=Rect(10, 10, 100, 40)),
                                 Element("text", label="Send", frame=Rect(12, 12, 90, 30))])
    assert checks.text_fits(ok).verdict == PASS
    clash = Screen(440, 956, None, [Element("text", label="A", frame=Rect(10, 10, 100, 40)),
                                    Element("text", label="B", frame=Rect(12, 12, 90, 30))])
    assert checks.text_fits(clash).verdict == FAIL
    assert checks.text_fits(Screen(0, 0)).verdict == NOT_MEASURED


def test_error_words_fail_the_banner_check():
    s = Screen(440, 956, None, [Element("text", label="Something went wrong", frame=Rect(0, 0, 100, 20))])
    assert checks.no_error_banner(s).verdict == FAIL
    s = Screen(440, 956, None, [Element("text", label="All good", frame=Rect(0, 0, 100, 20))])
    assert checks.no_error_banner(s).verdict == PASS


# ---- the iph driver ----

class FakeIph:
    def __init__(self, answers=None):
        self.calls = []
        self.answers = answers or {}

    def __call__(self, argv, timeout):
        self.calls.append(list(argv))
        verb = argv[1]
        out = self.answers.get(verb, {"ok": True, "outcome": "done"})
        if isinstance(out, tuple):
            return out
        return 0, json.dumps(out), ""


READ = {"ok": True, "outcome": "done", "screen": {"width": 440, "height": 956},
        "apps": [{"pid": 1, "name": "Amika", "bundle_id": "com.example.madeup.amikawatch"}],
        "elements": [{"id": "a", "role": "image", "identifier": "amikaFace", "label": "Amika",
                      "frame": {"x": 1, "y": 2, "w": 3, "h": 4}},
                     {"id": "b", "role": "text", "label": "x", "on_screen": False}, "junk"]}


def test_iph_driver_argv_and_parsing(tmp_path):
    fake = FakeIph({"read": READ})
    d = IphDriver("/made/up/iph", run=fake)
    d.launch("Amika")
    screen = d.read()
    d.tap("id=homeSend")
    d.type("What time is it?")
    d.screenshot(tmp_path / "x.png")
    d.scroll_to("labLink")
    assert fake.calls == [
        ["/made/up/iph", "launch", "Amika", "--restart"],
        ["/made/up/iph", "read", "--full"],
        ["/made/up/iph", "tap", "id=homeSend"],
        ["/made/up/iph", "type", "What time is it?"],
        ["/made/up/iph", "screenshot", "-o", str(tmp_path / "x.png")],
        ["/made/up/iph", "scroll", "down", "--until", "id=labLink", "--max", "6"]]
    assert screen.app == "com.example.madeup.amikawatch" and screen.width == 440
    assert screen.first("amikaFace").frame == Rect(1, 2, 3, 4)
    assert [e.on_screen for e in screen.elements] == [True, False]


def test_iph_driver_errors_and_refusals():
    d = IphDriver("/made/up/iph", run=FakeIph({"tap": {"ok": False, "outcome": "not_sent",
                                                       "error": {"code": "not_found", "message": "m"}},
                                               "read": (0, "not json", ""), "launch": (127, "", "")}))
    with pytest.raises(DriverError) as e:
        d.tap("id=nope")
    assert e.value.code == "not_found"
    with pytest.raises(DriverError):
        d.read()
    with pytest.raises(DriverError) as e:
        d.launch("Amika")
    assert e.value.code == "not_installed"
    for bad in ("", "--udid"):
        with pytest.raises(ValueError):
            d.tap(bad)
    with pytest.raises(ValueError):
        d.type("--submit")
    for verb in ("script", "batch", "run", "record", "syslog", "dnd", "doctor", "setup", "connect", "button", "key",
                 "mcp", "apps", "devices"):
        with pytest.raises(ValueError):
            d._iph(verb)


def test_the_driver_never_names_a_phone():
    """No --udid, no IPH_UDID, no `devices` call: iph picks the one paired phone, and no identifier passes here."""
    for module in (driver, walk):
        literals = {n.value for n in ast.walk(ast.parse(Path(module.__file__).read_text()))
                    if isinstance(n, ast.Constant) and isinstance(n.value, str)}
        assert not ({s.strip().lower() for s in literals} & {"--udid", "udid", "iph_udid"}), module.__name__
        assert "devices" not in literals


def test_parse_screen_is_defensive():
    assert parse_screen({}).elements == [] and parse_screen({"apps": "x", "elements": None}).app is None


# ---- the command ----

def test_plan_touches_nothing(capsys):
    assert cli.main(["--plan", "--device-day"]) == 0
    out = capsys.readouterr().out
    assert "device_day" in out and "WATCH_CHECK_16" in out


def test_no_iph_is_not_set_up(monkeypatch, capsys):
    monkeypatch.setattr(cli.shutil, "which", lambda name: None)
    assert cli.main([]) == 3
    assert "PHONE_EYES" in capsys.readouterr().err


def test_a_store_inside_the_repository_is_refused(capsys):
    assert cli.main(["--iph", "/made/up/iph", "--store", str(ROOT / "shots")]) == 3
