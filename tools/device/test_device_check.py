"""The device walk (tools/device, docs/PHONE_EYES.md) against a made-up phone (tools/device/fake.py) and a fake iph.
No real phone, no identifiers, no screenshots kept: every folder is the test's own temporary one."""
from __future__ import annotations

import ast
import json
import os
import shutil
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from tools.device import __main__ as cli  # noqa: E402
from tools.device import checks, driver, fake, report, walk  # noqa: E402
from tools.device.checks import ABSENT, FAIL, NOT_MEASURED, PASS  # noqa: E402
from tools.device.driver import (DriverError, Element, IphDriver, Rect, Screen, classify, parse_doctor,  # noqa: E402
                                 parse_screen)
from tools.device.fake import APP, FakePhone  # noqa: E402
from tools.device.report import render  # noqa: E402
from tools.device.walk import ShotStore, Walk  # noqa: E402

T0 = datetime(2026, 3, 4, 15, 0, tzinfo=timezone.utc)
DEVICE = Path(__file__).resolve().parent
STEPS = ["preflight", "launch", "setup", "build", "home", "chat", "settings", "appearance", "working", "lite",
         "turn-hi", "turn-reminder", "turn-abilities"]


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
    return Walk(phone, store, app=APP, sleep=ticks.sleep, clock=ticks.clock, **kw), ticks


def verdicts(run):
    return {s.name: s.verdict for s in run.steps}


def step_of(run, name):
    return next(s for s in run.steps if s.name == name)


def said(step):
    return " ".join(step.lines + [c.line for c in step.checks])


# ---- the walk ----

def test_a_good_phone_passes_every_step(tmp_path):
    phone = FakePhone()
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    assert [s.name for s in run.steps] == STEPS
    want = {n: PASS for n in STEPS}
    want.update(setup=ABSENT, working=ABSENT)  # done already; no such page in this made-up build
    assert verdicts(run) == want
    assert run.verdict == PASS and run.stopped is None
    assert run.build == "1.4 (52)"
    assert phone.typed == [said for _, said in walk.TURNS]
    shots = sorted(p.name for p in run.folder.glob("*.png"))
    assert "02-launch.png" in shots and "05-home.png" in shots and "13-turn-abilities.png" in shots


def test_it_launches_amika_by_bundle_id_each_step(tmp_path):
    phone = FakePhone()
    w, _ = walk_with(phone, tmp_path)
    w.run()
    launches = [c for c in phone.calls if c[0] == "launch"]
    assert launches and set(launches) == {("launch", APP, True)}
    # The tab is tried as a tab first, then as a button (the fake reads tabs as buttons).
    taps = [c[1] for c in phone.calls if c[0] == "tap"]
    assert 'role=tab label="Settings"' in taps and 'role=button label="Settings"' in taps


def test_turns_record_her_replies_their_times_and_the_booking(tmp_path):
    w, _ = walk_with(FakePhone(draft_reads=3), tmp_path)  # her words stream for a few reads before they finish
    run = w.run()
    got = {t.name: t for t in run.turns}
    assert [t.said for t in run.turns] == ["hi", "remind me to drink water in 10 minutes", "what can you do?"]
    assert got["hi"].reply == fake.REPLIES["hi"]
    assert got["reminder"].booked is True and got["hi"].booked is None
    for t in run.turns:
        assert t.first_s is not None and t.whole_s is not None and 0 < t.first_s < t.whole_s


def test_an_earlier_runs_same_line_is_not_taken_for_her_reply(tmp_path):
    phone = FakePhone(chat=[("You", "hi"), ("Amika", "An old made-up reply.")])
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    assert {t.name: t.reply for t in run.turns}["hi"] == fake.REPLIES["hi"]


def test_a_fresh_install_walks_setup_the_no_download_no_mac_way(tmp_path):
    phone = FakePhone(fresh=True)
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    setup = step_of(run, "setup")
    assert setup.verdict == PASS, said(setup)
    assert "Her mind > Notifications" in said(setup)
    taps = [c[1] for c in phone.calls if c[0] == "tap"]
    assert "id=onboardingMindLater" in taps and "id=onboardingJustPhone" in taps
    assert not any(t in taps for t in ("id=onboardingMindDownload", "id=onboardingAddMac", "id=onboardingDemo"))
    assert ("notifications", "allowed") in run.prompts
    assert len([s for s in setup.shots if s[len("03-setup-"):][:2].isdigit()]) == len(fake.SETUP)
    assert "03-setup-done.png" in setup.shots
    assert run.verdict == PASS


def test_setup_with_no_way_forward_stops_the_walk(tmp_path):
    w, _ = walk_with(FakePhone(fresh=True, setup_stuck_at=2), tmp_path)
    run = w.run()
    assert verdicts(run)["setup"] == FAIL and "Her mind" in said(step_of(run, "setup"))
    assert run.stopped and run.steps[-1].name == "setup" and run.verdict == FAIL


def test_only_what_amika_needs_is_allowed(tmp_path):
    phone = FakePhone(prompt_on={'role=button label="Chat"': "location", "id=chatSend": "microphone"})
    w, _ = walk_with(phone, tmp_path)
    run = w.run()
    assert ("location", "declined") in run.prompts and ("microphone", "allowed") in run.prompts
    assert not any(how == "allowed" and kind == "location" for kind, how in run.prompts)
    text = render(run)
    assert "location: declined" in text and "microphone: allowed" in text
    assert "Would Like" not in text  # the prompt's words are not kept, only its kind


@pytest.mark.parametrize("knob, stopped_at, words", [
    ({"locked_at": "launch"}, "launch", "unlock it"),
    ({"call_at": "tap"}, "build", "call is in progress"),
    ({"doctor_failing": ("developer_mode", "screen_unlocked")}, "preflight", "doctor"),
    ({"front": "com.apple.InCallService"}, "preflight", "call is in progress"),
])
def test_a_locked_phone_a_call_or_doctor_stops_the_walk_plainly(knob, stopped_at, words, tmp_path):
    w, _ = walk_with(FakePhone(**knob), tmp_path)
    run = w.run()
    assert run.verdict == FAIL and words in run.stopped
    assert run.steps[-1].name == stopped_at and run.steps[-1].verdict == FAIL
    if "doctor_failing" in knob:
        assert "developer_mode, screen_unlocked" in said(run.steps[0])
    assert "**Stopped:**" in render(run)


@pytest.mark.parametrize("knob, step, words", [
    ({"face_flat": True}, "home", "one flat colour"),
    ({"face_missing": True}, "home", "isn't on this screen"),
    ({"banner": "storageFullBanner"}, "launch", "storageFullBanner"),
    ({"banner": "linkBanner"}, "chat", "linkBanner"),
    ({"text_off_edge": True}, "settings", "past the screen's edge"),
    ({"lite_line": "Lite Amika needs Apple Intelligence: turn it on in iPhone Settings."}, "lite", "Apple Intelligence"),
    ({"reply_after_reads": -1}, "turn-hi", "No finished reply"),
    ({"replies": {"remind me to drink water in 10 minutes":
                  "I couldn't set that: notifications are off for Amika."}}, "turn-reminder", "didn't book"),
    ({"demo": True}, "turn-abilities", "Demo Mode"),
    ({"fail_tap": "id=settingsGroup.appearance"}, "appearance", "didn't do it"),
    ({"build_row": "iPhone and Watch app"}, "build", "no \"iPhone and Watch app\" row"),
])
def test_each_fault_fails_its_step_and_says_why(knob, step, words, tmp_path):
    w, _ = walk_with(FakePhone(**knob), tmp_path)
    run = w.run()
    got = step_of(run, step)
    assert got.verdict == FAIL and run.verdict == FAIL, said(got)
    assert words in said(got)


def test_the_working_page_is_walked_when_the_build_has_one(tmp_path):
    w, _ = walk_with(FakePhone(working_page=True), tmp_path)
    run = w.run()
    assert verdicts(run)["working"] == PASS and step_of(run, "working").shots


def test_waits_poll_and_stop_at_their_bound(tmp_path):
    w, ticks = walk_with(FakePhone(reply_after_reads=-1), tmp_path)
    w.run()
    assert ticks.slept and set(ticks.slept) == {walk.TURN_POLL_S}
    # three turns, each two waits at most, each bounded
    assert ticks.t <= 3 * 2 * (walk.TURN_WAIT_S + walk.TURN_POLL_S) + 0.001
    assert walk.TURN_WAIT_S <= 600 and walk.DEVICE_DAY_WAIT_S <= 600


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


def test_the_report_has_the_build_the_replies_and_no_identifiers(tmp_path, monkeypatch):
    monkeypatch.setattr(report.Path, "home", staticmethod(lambda: tmp_path))
    w, _ = walk_with(FakePhone(), tmp_path)
    run = w.run()
    text = render(run)
    assert text.startswith("# Amika device walk: pass")
    assert "- Build: 1.4 (52)" in text
    assert fake.REPLIES["what can you do?"] in text and "| hi |" in text
    assert "Reminder booked: yes" in text
    assert "| working | not in this build |" in text
    assert "Still by hand" in text and "WATCH_CHECK_16" in text
    assert APP not in text  # the bundle id (its prefix can name the person) stays out
    assert str(tmp_path) not in text and "`~/store/" in text  # no home folder path


# ---- the screenshot store ----

def test_screenshots_never_go_into_the_repository():
    for inside in (ROOT, ROOT / "docs", ROOT / "tools" / "device"):
        with pytest.raises(ValueError):
            ShotStore(inside)


def test_a_copied_folder_outside_the_repository_has_no_repository(tmp_path):
    assert walk._repo_of(tmp_path / "Amika-Private" / "device-walk") is None
    assert walk._repo_of(DEVICE) == ROOT


def test_run_folders_are_named_by_date_private_and_never_clash(tmp_path):
    store = ShotStore(tmp_path / "s", now=lambda: T0)
    first, second = store.new_run(), store.new_run()
    day = T0.astimezone().strftime("%Y-%m-%d")
    assert (first.name, second.name) == (day, f"{day}-2")
    assert first.stat().st_mode & 0o077 == 0


def test_the_store_keeps_few_runs_none_too_old_and_only_its_own_folders(tmp_path):
    clock = {"now": T0}
    root = tmp_path / "s"
    store = ShotStore(root, keep_runs=3, keep_days=7, now=lambda: clock["now"])
    (root / "walk.py").parent.mkdir(parents=True)
    (root / "walk.py").write_text("# the walk's own files sit here too")
    (root / "notes").mkdir()
    made = []
    for i in range(5):
        clock["now"] = T0 + timedelta(days=i)
        made.append(store.new_run())
    store.prune()
    assert [p.name for p in store.runs()] == [p.name for p in made[-3:]]
    clock["now"] = T0 + timedelta(days=30)
    store.prune()
    assert store.runs() == []
    assert (root / "walk.py").is_file() and (root / "notes").is_dir()


# ---- the checks ----

def test_face_check_reads_the_pixels_inside_her_frame(tmp_path):
    phone = FakePhone()
    phone.launch(APP)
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
# Shaped as iph v0.1.17 answers doctor (src/doctor.rs `report`), every value made up.
DOCTOR = {"ok": True, "ready": False, "udid": "00000000-MADEUP", "connection": "usb",
          "failing": ["touch_input"],
          "checks": [{"check": "pairing", "status": "ok", "required": True, "auto_fixed": False},
                     {"check": "touch_input", "status": "skipped", "required": True, "auto_fixed": False,
                      "detail": "--no-touch-test"},
                     {"check": "auto_lock", "status": "info", "required": False, "auto_fixed": False,
                      "user_action": "made-up advice"}]}


def test_iph_driver_argv_and_parsing(tmp_path):
    fake_iph = FakeIph({"read": READ, "doctor": DOCTOR})
    d = IphDriver("/made/up/iph", run=fake_iph)
    d.launch(APP)
    screen = d.read()
    d.tap("id=chatSend")
    d.type("hi")
    d.screenshot(tmp_path / "x.png")
    d.scroll_to('label~="Is she working"')
    doc = d.doctor()
    assert fake_iph.calls == [
        ["/made/up/iph", "launch", APP, "--restart"],
        ["/made/up/iph", "read", "--full"],
        ["/made/up/iph", "tap", "id=chatSend"],
        ["/made/up/iph", "type", "hi"],
        ["/made/up/iph", "screenshot", "-o", str(tmp_path / "x.png")],
        ["/made/up/iph", "scroll", "down", "--until", 'label~="Is she working"', "--max", "6"],
        ["/made/up/iph", "doctor", "--no-touch-test"]]
    assert screen.app == "com.example.madeup.amikawatch" and screen.width == 440
    assert screen.first("amikaFace").frame == Rect(1, 2, 3, 4)
    assert [e.on_screen for e in screen.elements] == [True, False]
    assert doc.ok and doc.failing == ()  # the skip --no-touch-test asks for is not a failure


def test_doctor_keeps_check_names_only():
    doc = parse_doctor({**DOCTOR, "failing": ["developer_mode", "touch_input"]})
    assert doc.failing == ("developer_mode",) and not doc.ok
    kept = repr(doc)
    assert "MADEUP" not in kept and "usb" not in kept and "made-up advice" not in kept and "--no-touch" not in kept
    # touch_input failing for another reason than our flag still counts
    real = parse_doctor({"failing": ["touch_input"], "checks": [{"check": "touch_input", "status": "fail"}]})
    assert real.failing == ("touch_input",)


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
        d.launch(APP)
    assert e.value.code == "not_installed"
    for bad in ("", "--udid"):
        with pytest.raises(ValueError):
            d.tap(bad)
        with pytest.raises(ValueError):
            d.scroll_to(bad)
    with pytest.raises(ValueError):
        d.type("--submit")
    for verb in ("script", "batch", "run", "record", "syslog", "dnd", "setup", "connect", "button", "key",
                 "mcp", "apps", "devices", "diagnose"):
        with pytest.raises(ValueError):
            d._iph(verb)
    for doctor in (("doctor",), ("doctor", "--fix-wifi"), ("doctor", "--no-touch-test", "--fix-wifi")):
        with pytest.raises(ValueError):
            d._iph(*doctor)


@pytest.mark.parametrize("error, got, code", [
    ({"code": "launch_failed", "message": "made-up", "hint": "Unlock the phone."}, {}, "phone_locked"),
    ({"code": "read_failed", "message": "made-up"}, {"phone_locked": True}, "phone_locked"),
    ({"code": "tap_failed", "message": "A phone or VoIP call is currently in progress"}, {}, "call_in_progress"),
    ({"code": "not_found", "message": "no element"}, {}, "not_found"),
])
def test_the_phones_own_words_become_codes(error, got, code):
    assert classify(error, got) == code


def test_the_driver_never_names_a_phone():
    """No --udid, no IPH_UDID, no `devices` call: iph picks the one paired phone, and no identifier passes here."""
    for module in (driver, walk, report):
        literals = {n.value for n in ast.walk(ast.parse(Path(module.__file__).read_text()))
                    if isinstance(n, ast.Constant) and isinstance(n.value, str)}
        assert not ({s.strip().lower() for s in literals} & {"--udid", "udid", "iph_udid"}), module.__name__
        assert "devices" not in literals and "diagnose" not in literals


def test_parse_screen_is_defensive():
    assert parse_screen({}).elements == [] and parse_screen({"apps": "x", "elements": None}).app is None


def test_it_runs_on_the_macs_own_python_3_9():
    for path in DEVICE.glob("*.py"):
        ast.parse(path.read_text(), feature_version=(3, 9))


# ---- the command ----

def no_gh(argv):
    return 127, ""


def test_plan_touches_nothing(capsys):
    assert cli.main(["--plan", "--device-day"], gh=no_gh) == 0
    out = capsys.readouterr().out
    assert "preflight" in out and "turn-reminder" in out and "device_day" in out and "WATCH_CHECK_16" in out
    assert "remind me to drink water in 10 minutes" in out


def test_the_bundle_id_comes_from_the_variable_never_from_the_code():
    assert cli.bundle_id(None, {"AMIKA_BUNDLE_PREFIX": "com.example.madeup"}, cli.REPO, no_gh)[0] == APP
    asked = []

    def gh(argv):
        asked.append(argv)
        return 0, json.dumps({"name": "AMIKA_BUNDLE_PREFIX", "value": "com.example.madeup"})
    assert cli.bundle_id(None, {}, cli.REPO, gh)[0] == APP
    assert asked == [["api", "repos/Nubi305/Amika-Watch/actions/variables/AMIKA_BUNDLE_PREFIX"]]
    assert cli.bundle_id(None, {}, cli.REPO, no_gh)[0] is None
    assert cli.bundle_id("not a bundle", {}, cli.REPO, no_gh)[0] is None
    assert cli.bundle_id(None, {"AMIKA_BUNDLE_PREFIX": "com.bad prefix"}, cli.REPO, no_gh)[0] is None
    # no bundle prefix is written in the walk's code
    for path in DEVICE.glob("*.py"):
        if path.name not in ("fake.py",) and not path.name.startswith("test_"):
            assert "amika26698" not in path.read_text(), path.name


def test_no_bundle_id_is_not_set_up(capsys, tmp_path):
    assert cli.main(["--store", str(tmp_path / "s")], env={}, gh=no_gh, driver=FakePhone()) == 3
    assert "AMIKA_BUNDLE_PREFIX" in capsys.readouterr().err


def test_no_iph_is_not_set_up(monkeypatch, capsys, tmp_path):
    monkeypatch.setattr(cli.shutil, "which", lambda name: None)
    monkeypatch.setattr(cli, "INSTALLED", tmp_path / "missing" / "iph")
    assert cli.main(["--bundle-id", APP], env={}, gh=no_gh) == 3
    assert "install_iphone_cli.sh" in capsys.readouterr().err


def test_a_store_inside_the_repository_is_refused():
    assert cli.main(["--bundle-id", APP, "--store", str(ROOT / "shots")], env={}, gh=no_gh, driver=FakePhone()) == 3


def test_a_whole_run_writes_a_private_report(tmp_path, capsys, monkeypatch):
    monkeypatch.setattr(walk.time, "sleep", lambda s: None)
    code = cli.main(["--store", str(tmp_path / "s")], env={"AMIKA_BUNDLE_PREFIX": "com.example.madeup"}, gh=no_gh,
                    driver=FakePhone())
    out = capsys.readouterr().out
    assert code == 0 and "# Amika device walk: pass" in out
    (folder,) = [p for p in (tmp_path / "s").iterdir() if p.is_dir()]
    assert (folder / "report.md").stat().st_mode & 0o077 == 0
    assert "com.example.madeup" not in (folder / "report.md").read_text()


def test_a_stopped_walk_exits_1(tmp_path, monkeypatch):
    monkeypatch.setattr(walk.time, "sleep", lambda s: None)
    assert cli.main(["--bundle-id", APP, "--store", str(tmp_path / "s")], env={}, gh=no_gh,
                    driver=FakePhone(locked_at="launch")) == 1


# ---- walk.sh: the folder copied out of the repository ----

def copy_out(tmp_path) -> Path:
    home = tmp_path / "home"
    folder = home / "Amika-Private" / "device-walk"
    shutil.copytree(DEVICE, folder, ignore=shutil.ignore_patterns("test_*", "__pycache__", "*.sh~"))
    return folder


def test_walk_sh_runs_from_a_copied_folder(tmp_path):
    folder = copy_out(tmp_path)
    env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": str(tmp_path / "home"),
           "PYTHON": sys.executable}
    plan = subprocess.run(["sh", str(folder / "walk.sh"), "--plan"], capture_output=True, text=True, env=env,
                          cwd=tmp_path, timeout=120)
    assert plan.returncode == 0, plan.stderr
    assert "Steps: preflight, launch, setup" in plan.stdout and "~/Amika-Private/device-walk/<date>/" in plan.stdout
    # A run with no iph where it was pointed: it stops at the first step, says why, and writes its report there.
    done = subprocess.run(["sh", str(folder / "walk.sh"), "--bundle-id", APP, "--iph", str(tmp_path / "no-iph")],
                          capture_output=True, text=True, env=env, cwd=tmp_path, timeout=120)
    assert done.returncode == 1, done.stderr
    assert "install_iphone_cli.sh" in done.stdout
    (run,) = [p for p in folder.iterdir() if p.is_dir() and ShotStore.NAME.match(p.name)]
    assert (run / "report.md").is_file()
