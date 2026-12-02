"""resideload.sh (repo root): run with fake xcodebuild / xcrun / xcodegen / security on PATH, pretending to be a Mac.
A real build, a real iPhone and the real 7-day profile are on the user's Mac only: not measured here. CI runs the
script's --dry-run and its no-device failure on a real macOS runner (job install-macos)."""
import json
import os
import plistlib
import shutil
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
pytestmark = pytest.mark.skipif(sys.platform == "win32" or shutil.which("sh") is None, reason="needs a POSIX shell")
TEAM = "ABCDE12345"
UDID = "00008110-000A1B2C3D4E5F60"


def fake(bin_dir, name, body):
    path = bin_dir / name
    path.write_text(f"#!/bin/sh\n{body}\n")
    path.chmod(0o755)


@pytest.fixture
def mac(tmp_path):
    """A copy of the repo's root bits resideload.sh reads, and fakes for Apple's tools."""
    root = tmp_path / "repo"
    root.mkdir()
    shutil.copy(ROOT / "resideload.sh", root / "resideload.sh")
    shutil.copy(ROOT / "project.yml", root / "project.yml")
    (root / "Config").mkdir()
    shutil.copy(ROOT / "Config/Base.xcconfig", root / "Config/Base.xcconfig")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    log = tmp_path / "calls.log"
    devices = tmp_path / "devices.json"
    write_devices(devices, [phone()])
    profile = tmp_path / "profile.plist"
    profile.write_bytes(plistlib.dumps({"ExpirationDate": datetime.now(timezone.utc).replace(tzinfo=None) + timedelta(days=7)}))
    app = root / "build/resideload/Build/Products/Debug-iphoneos/Amika.app"
    fake(bin_dir, "xcodebuild", f'''echo "xcodebuild $*" >> "{log}"
[ "$1" = -version ] && {{ echo "Xcode 26.5"; exit 0; }}
mkdir -p "{app}/Watch/Amika.app"; : > "{app}/embedded.mobileprovision"; : > "{app}/Watch/Amika.app/embedded.mobileprovision"''')
    fake(bin_dir, "xcodegen", f'echo "xcodegen $*" >> "{log}"; mkdir -p "{root}/AmikaWatch.xcodeproj"')
    fake(bin_dir, "xcrun", f'''echo "xcrun $*" >> "{log}"
if [ "$2" = list ]; then while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "{devices}" "$2"; shift; done; fi
exit 0''')
    fake(bin_dir, "security", f'cat "{profile}"')
    fake(bin_dir, "launchctl", f'echo "launchctl $*" >> "{log}"')
    home = tmp_path / "home"
    home.mkdir()
    env = {**os.environ, "HOME": str(home), "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}", "AMIKA_RESIDELOAD_OS": "Darwin",
           "AMIKA_TEAM_ID": TEAM, "AMIKA_BUNDLE_PREFIX": "com.example"}
    for name in ("AMIKA_DEVICE_ID",):
        env.pop(name, None)
    return {"root": root, "bin": bin_dir, "log": log, "env": env, "devices": devices, "app": app, "home": home}


def phone(udid=UDID, name="My iPhone", platform="iOS", paired="paired"):
    return {"identifier": "X-" + udid, "hardwareProperties": {"platform": platform, "deviceType": "iPhone", "udid": udid},
            "connectionProperties": {"pairingState": paired, "tunnelState": "connected"},
            "deviceProperties": {"name": name}}


def write_devices(path, devices):
    path.write_text(json.dumps({"result": {"devices": devices}}))


def run(mac, *args, **env):
    full = {**mac["env"], **env}
    full = {k: v for k, v in full.items() if v is not None}
    return subprocess.run(["sh", str(mac["root"] / "resideload.sh"), *args], env=full, capture_output=True, text=True,
                          timeout=60)


def calls(mac):
    return mac["log"].read_text().splitlines() if mac["log"].exists() else []


def test_builds_installs_and_prints_the_new_expiry(mac):
    result = run(mac)
    assert result.returncode == 0, result.stdout + result.stderr
    log = calls(mac)
    build = next(c for c in log if c.startswith("xcodebuild build"))
    assert "-scheme AmikaPhone" in build and f"-destination id={UDID}" in build and "-allowProvisioningUpdates" in build
    assert f"DEVELOPMENT_TEAM={TEAM}" in build and "AMIKA_BUNDLE_PREFIX=com.example" in build
    assert any(c.startswith(f"xcrun devicectl device install app --device {UDID}") and c.endswith("Amika.app") for c in log)
    assert any(c.startswith("xcodegen generate") for c in log)  # no project yet: made from project.yml
    assert "iPhone app expires: " in result.stdout
    assert "(in 7.0 days)" in result.stdout or "(in 6.9 days)" in result.stdout
    assert "Watch app expires:" in result.stdout
    assert "AltStore" not in result.stdout + result.stderr  # it cannot install Watch apps (altstoreio/AltStore#229)
    assert "--install-agent" in result.stdout  # the every-6-days agent is offered
    assert "My iPhone" in result.stdout


def test_dry_run_builds_and_installs_nothing(mac):
    result = run(mac, "--dry-run")
    assert result.returncode == 0, result.stderr
    assert not any(c.startswith(("xcodebuild build", "xcrun devicectl device install")) for c in calls(mac))
    assert "+ xcodebuild build" in result.stdout and "+ xcrun devicectl device install app" in result.stdout
    assert not mac["app"].exists()


def test_no_team_fails_clearly_and_builds_nothing(mac):
    result = run(mac, AMIKA_TEAM_ID=None)
    assert result.returncode == 1
    assert "No team: set AMIKA_TEAM_ID" in result.stderr
    assert not any(c.startswith("xcodebuild build") for c in calls(mac))


def test_team_must_look_like_a_team_id(mac):
    result = run(mac, AMIKA_TEAM_ID="me@example.com")
    assert result.returncode == 1 and "10 capital letters or digits" in result.stderr


def test_the_placeholder_prefix_is_refused(mac):
    result = run(mac, AMIKA_BUNDLE_PREFIX=None)  # Config/Base.xcconfig still says com.yourname
    assert result.returncode == 1 and "Set AMIKA_BUNDLE_PREFIX" in result.stderr


def test_no_iphone_fails_clearly(mac):
    write_devices(mac["devices"], [phone(platform="watchOS"), phone(udid="U2", paired="unpaired")])
    result = run(mac)
    assert result.returncode == 1 and "No iPhone found" in result.stderr and "Developer Mode" in result.stderr


def test_two_iphones_ask_which_one(mac):
    write_devices(mac["devices"], [phone(), phone(udid="SECOND", name="Old iPhone")])
    result = run(mac)
    assert result.returncode == 1 and "AMIKA_DEVICE_ID" in result.stderr and "Old iPhone" in result.stderr
    picked = run(mac, AMIKA_DEVICE_ID="SECOND")
    assert picked.returncode == 0, picked.stderr
    assert any("--device SECOND" in c for c in calls(mac))


def test_no_xcode_fails_clearly(mac):
    fake(mac["bin"], "xcodebuild", "exit 1")  # what /usr/bin/xcodebuild does with only the command line tools
    result = run(mac)
    assert result.returncode == 1 and "Xcode is missing" in result.stderr


def test_not_a_mac_fails_clearly_and_lists_every_problem(mac):
    result = run(mac, AMIKA_RESIDELOAD_OS="Linux", AMIKA_TEAM_ID=None)
    assert result.returncode == 1
    assert "needs a Mac with Xcode" in result.stderr and "No team" in result.stderr
    assert "AltStore" not in result.stdout + result.stderr


def test_dry_run_with_problems_still_shows_the_commands(mac):
    result = run(mac, "--dry-run", AMIKA_RESIDELOAD_OS="Linux", AMIKA_TEAM_ID=None)
    assert result.returncode == 0
    assert "a real run would stop here" in result.stdout and "DEVELOPMENT_TEAM=<AMIKA_TEAM_ID>" in result.stdout


def test_help(mac):
    result = run(mac, "--help")
    assert result.returncode == 0 and "AMIKA_TEAM_ID" in result.stdout


# ---------------------------------------------------------------- every 6 days: the launchd agent

def agent_plist(mac):
    return mac["home"] / "Library/LaunchAgents/com.amika.resideload.plist"


def test_install_agent_writes_a_private_plist_every_6_days_and_loads_it(mac):
    result = run(mac, "--install-agent", AMIKA_DEVICE_ID=UDID)
    assert result.returncode == 0, result.stderr
    path = agent_plist(mac)
    data = plistlib.loads(path.read_bytes())
    assert data["Label"] == "com.amika.resideload"
    assert data["StartInterval"] == 6 * 24 * 3600 and data["RunAtLoad"] is False
    assert data["ProgramArguments"] == ["/bin/sh", str(mac["root"] / "resideload.sh")]
    env = data["EnvironmentVariables"]
    assert env["AMIKA_TEAM_ID"] == TEAM and env["AMIKA_BUNDLE_PREFIX"] == "com.example" and env["AMIKA_DEVICE_ID"] == UDID
    assert data["StandardOutPath"].endswith("Library/Logs/AmikaResideload/resideload.log")
    assert (path.stat().st_mode & 0o777) == 0o600  # the team ID is in it: only the user reads it
    assert f"launchctl load -w {path}" in calls(mac)
    assert not any(c.startswith(("xcodebuild build", "xcrun devicectl device install")) for c in calls(mac))  # nothing built now


def test_install_agent_escapes_the_path_and_needs_a_team(mac, tmp_path):
    odd = tmp_path / "a & b <c>"
    shutil.copytree(mac["root"], odd)
    result = subprocess.run(["sh", str(odd / "resideload.sh"), "--install-agent"], env=mac["env"], capture_output=True,
                            text=True, timeout=60)
    assert result.returncode == 0, result.stderr
    assert plistlib.loads(agent_plist(mac).read_bytes())["ProgramArguments"][1] == str(odd / "resideload.sh")
    agent_plist(mac).unlink()
    refused = run(mac, "--install-agent", AMIKA_TEAM_ID=None)
    assert refused.returncode == 1 and "No team" in refused.stderr and not agent_plist(mac).exists()


def test_install_agent_does_not_need_the_iphone_connected_now(mac):
    write_devices(mac["devices"], [])
    assert run(mac, "--install-agent").returncode == 0 and agent_plist(mac).exists()


def test_remove_agent_unloads_and_deletes_it_and_is_safe_twice(mac):
    assert run(mac, "--install-agent").returncode == 0
    path = agent_plist(mac)
    result = run(mac, "--remove-agent")
    assert result.returncode == 0 and not path.exists()
    assert f"launchctl unload -w {path}" in calls(mac)
    again = run(mac, "--remove-agent")
    assert again.returncode == 0 and "no resideload agent" in again.stdout


def test_no_team_id_or_prefix_of_the_user_is_committed_in_the_agent_template():
    text = (ROOT / "resideload.sh").read_text()
    assert "<key>AMIKA_TEAM_ID</key><string>$(xml \"$TEAM\")</string>" in text  # filled in on the user's Mac only


def test_install_agent_works_before_xcode_is_installed_but_says_runs_will_stop(mac):
    fake(mac["bin"], "xcodebuild", "exit 1")
    result = run(mac, "--install-agent")
    assert result.returncode == 0, result.stderr
    assert "Xcode is missing" in result.stderr and "each run will stop" in result.stdout
    assert agent_plist(mac).exists()
    assert run(mac, "--install-agent", AMIKA_RESIDELOAD_OS="Linux").returncode == 1  # not a Mac: no agent


def test_it_prints_the_xcode_and_iphone_versions_before_building(mac):
    device = phone()
    device["deviceProperties"]["osVersionNumber"] = "26.4"
    write_devices(mac["devices"], [device])
    result = run(mac)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Xcode 26.5; the iPhone runs iOS 26.4" in result.stdout


def test_an_install_that_xcode_refuses_is_never_silent(mac):
    device = phone()
    device["deviceProperties"]["osVersionNumber"] = "27.0"
    write_devices(mac["devices"], [device])
    fake(mac["bin"], "xcrun", f'''if [ "$2" = list ]; then while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "{mac["devices"]}" "$2"; shift; done; exit 0; fi
echo "error: The device's iOS is not supported by this version of Xcode" >&2; exit 1''')
    result = run(mac)
    assert result.returncode == 1
    assert "PROBLEM  Xcode did not install Amika for this iPhone" in result.stderr
    assert "iPhone on iOS 27.0" in result.stderr and "not measured" in result.stderr
    assert "When Xcode refuses your iPhone or Watch" in result.stderr
    assert "Installed." not in result.stdout


def test_a_build_that_xcode_refuses_is_never_silent(mac):
    fake(mac["bin"], "xcodebuild", '[ "$1" = -version ] && { echo "Xcode 26.3"; exit 0; }; echo "error: no platform" >&2; exit 65')
    result = run(mac)
    assert result.returncode == 1
    assert "PROBLEM  Xcode did not build Amika for this iPhone" in result.stderr and "Xcode 26.3" in result.stderr
    assert not any(c.startswith("xcrun devicectl device install") for c in calls(mac))
