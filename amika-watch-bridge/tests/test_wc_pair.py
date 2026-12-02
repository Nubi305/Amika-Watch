"""CI's simulator-pairing script (.github/scripts/wc_pair.py), with simctl faked.

Review finding B1: on GitHub's macos-26 image the pairs are already active, `simctl pair_activate` then exits 37
("This pair is already active") and the old script crashed without printing the UDIDs.
"""
import importlib.util
import io
import json
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[2] / ".github" / "scripts" / "wc_pair.py"


def _load():
    spec = importlib.util.spec_from_file_location("wc_pair", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


IOS, WATCHOS = "com.apple.CoreSimulator.SimRuntime.iOS-26-0", "com.apple.CoreSimulator.SimRuntime.watchOS-26-0"
DEVICES = {"devices": {
    IOS: [{"udid": "PHONE", "name": "iPhone 17"}],
    WATCHOS: [{"udid": "WATCH", "name": "Apple Watch Ultra 3", "deviceTypeIdentifier": "ultra3"}],
}}


def _fake_simctl(pairs, calls):
    def simctl(*args):
        calls.append(args)
        if args[:2] == ("list", "devices"):
            return json.dumps(DEVICES)
        if args[:2] == ("list", "pairs"):
            return json.dumps({"pairs": pairs})
        if args[0] == "create":
            return "NEWWATCH\n"
        if args[0] == "pair":
            return "NEWPAIR\n"
        raise AssertionError(args)
    return simctl


def _active_pair(state="(active, disconnected)"):
    return {"P1": {"state": state, "phone": {"udid": "PHONE", "name": "iPhone 17"},
                   "watch": {"udid": "WATCH", "name": "Apple Watch Ultra 3"}}}


def _run_37(cmd, **kwargs):
    return subprocess.CompletedProcess(cmd, 37, "", "This pair is already active.\nOperation already in progress")


def test_an_already_active_pair_is_used_without_activating_it():
    module, calls, ran, out = _load(), [], [], io.StringIO()

    def run(cmd, **kwargs):
        ran.append(cmd)
        return _run_37(cmd)

    assert module.main(simctl=_fake_simctl(_active_pair(), calls), run=run, out=out, err=io.StringIO()) == ("PHONE", "WATCH")
    assert out.getvalue().split() == ["PHONE", "WATCH"]
    assert ran == []  # no pair_activate on an active pair


def test_exit_37_already_active_is_not_a_failure():
    module = _load()
    # A pair whose listed state is stale: simctl says "already active" with exit 37, which is fine.
    out = io.StringIO()
    module.main(simctl=_fake_simctl(_active_pair("(inactive, disconnected)"), []), run=_run_37, out=out, err=io.StringIO())
    assert out.getvalue().split() == ["PHONE", "WATCH"]


def test_another_activation_error_stops_the_script():
    module = _load()

    def run(cmd, **kwargs):
        return subprocess.CompletedProcess(cmd, 1, "", "Unable to boot")

    with pytest.raises(SystemExit) as stopped:
        module.main(simctl=_fake_simctl(_active_pair("(inactive, disconnected)"), []), run=run, out=io.StringIO(),
                    err=io.StringIO())
    assert "Unable to boot" in str(stopped.value)


def test_with_no_pair_one_is_created_and_activated():
    module, calls, ran, out = _load(), [], [], io.StringIO()

    def run(cmd, **kwargs):
        ran.append(cmd)
        return subprocess.CompletedProcess(cmd, 0, "", "")

    assert module.main(simctl=_fake_simctl({}, calls), run=run, out=out, err=io.StringIO()) == ("PHONE", "NEWWATCH")
    assert ("pair", "NEWWATCH", "PHONE") in calls
    assert ran == [["xcrun", "simctl", "pair_activate", "NEWPAIR"]]


def test_the_ci_step_stops_when_the_script_prints_no_pair():
    ci = (Path(__file__).resolve().parents[2] / ".github" / "workflows" / "ci.yml").read_text()
    assert '[ -n "$IPHONE" ] && [ -n "$WATCH" ] || { echo "no simulator pair"; exit 1; }' in ci
