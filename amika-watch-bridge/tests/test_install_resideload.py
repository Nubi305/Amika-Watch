"""resideload.sh (repo root): run with fake xcodebuild / xcrun / xcodegen / security on PATH, pretending to be a Mac.
A real build, a real iPhone and the real 7-day profile are on the user's Mac only: not measured here. CI runs the
script's --dry-run and its no-device failure on a real macOS runner (job install-macos)."""
import json
import os
import plistlib
import shutil
import subprocess
import sys
import zipfile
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
    (root / "tools").mkdir()
    shutil.copy(ROOT / "tools/device_ready.py", root / "tools/device_ready.py")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    log = tmp_path / "calls.log"
    devices = tmp_path / "devices.json"
    write_devices(devices, [phone()])
    profile = tmp_path / "profile.plist"
    profile.write_bytes(plistlib.dumps({"ExpirationDate": datetime.now(timezone.utc).replace(tzinfo=None) + timedelta(days=7),
                                        "ProvisionedDevices": [UDID, "SECOND"]}))  # a development profile lists its devices
    app = root / "build/resideload/Build/Products/Debug-iphoneos/Amika.app"
    fake(bin_dir, "xcodebuild", f'''echo "xcodebuild $*" >> "{log}"
[ "$1" = -version ] && {{ echo "Xcode 26.5"; exit 0; }}
mkdir -p "{app}/Watch/Amika.app"; : > "{app}/embedded.mobileprovision"; : > "{app}/Watch/Amika.app/embedded.mobileprovision"''')
    fake(bin_dir, "xcodegen", f'echo "xcodegen $*" >> "{log}"; mkdir -p "{root}/AmikaWatch.xcodeproj"')
    fake(bin_dir, "xcrun", f'''echo "xcrun $*" >> "{log}"
what="$2 $3"; status=0
case "$what" in
  "list devices") src="{devices}" ;;
  "list preferredDDI") src="{tmp_path}/preferred.json"; [ -f "{tmp_path}/preferred.txt" ] && cat "{tmp_path}/preferred.txt" ;;
  "device info") src="{tmp_path}/ddi.json"; [ -f "{tmp_path}/ddi.txt" ] && cat "{tmp_path}/ddi.txt" >&2
                 [ -f "{tmp_path}/ddi_status" ] && status=$(cat "{tmp_path}/ddi_status") ;;
  *) src="" ;;
esac
if [ -n "$src" ]; then while [ $# -gt 0 ]; do [ "$1" = --json-output ] && {{ [ -f "$src" ] && cp "$src" "$2"; }}; shift; done; fi
exit "$status"''')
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
    assert "--install-agent" in result.stdout  # the agent is offered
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


# ---------------------------------------------------------------- the launchd agent (daily since install week)

def agent_plist(mac):
    return mac["home"] / "Library/LaunchAgents/com.amika.resideload.plist"


def test_install_agent_writes_a_private_daily_plist_and_loads_it(mac):
    result = run(mac, "--install-agent", AMIKA_DEVICE_ID=UDID)
    assert result.returncode == 0, result.stderr
    path = agent_plist(mac)
    data = plistlib.loads(path.read_bytes())
    assert data["Label"] == "com.amika.resideload"
    assert data["StartCalendarInterval"] == {"Hour": 12, "Minute": 17} and data["RunAtLoad"] is True
    assert "StartInterval" not in data
    assert data["ProgramArguments"] == ["/bin/sh", str(mac["root"] / "resideload.sh"), "--auto-way"]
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
    assert "When Xcode refuses your iPhone or Watch" in result.stderr and "./resideload.sh --way-1b" in result.stderr
    assert "Installed." not in result.stdout


def test_a_build_that_xcode_refuses_is_never_silent(mac):
    fake(mac["bin"], "xcodebuild", '[ "$1" = -version ] && { echo "Xcode 26.3"; exit 0; }; echo "error: no platform" >&2; exit 65')
    result = run(mac)
    assert result.returncode == 1
    assert "PROBLEM  Xcode did not build Amika for this iPhone" in result.stderr and "Xcode 26.3" in result.stderr
    assert not any(c.startswith("xcrun devicectl device install") for c in calls(mac))


# ------------------------------------------------------------------ the cheap checks and way 1b (docs/INSTALL.md)
WATCH = "00008301-0001WATCH0000001E"
# What Apple's forums show devicectl and Xcode printing when Xcode has no developer disk image (DDI) for the iOS:
# threads 812754 (Jan 2026) and 847600 (Sep 2026). The user's own devices: not measured.
NO_DDI_TEXT = ("Host CoreDevice version: 506.6\nWARNING: No usable DDI found for the iOS platform (The DDI's CoreDevice "
               "content is too old.). Best (unusable) DDI found is:\n")
NOT_MOUNTED = ("ERROR: The developer disk image could not be mounted on this device. (com.apple.dt.CoreDeviceError "
               "error 12040.)\n")


def devices_with_versions(mac, phone_os="27.2.1", watch_os="27.1"):
    iphone = phone()
    iphone["deviceProperties"]["osVersionNumber"] = phone_os
    iphone["hardwareProperties"]["marketingName"] = "iPhone 17 Pro Max"
    found = [iphone]
    if watch_os:
        found.append({"identifier": "W", "hardwareProperties": {"platform": "watchOS", "deviceType": "appleWatch",
                                                                "udid": WATCH, "marketingName": "Apple Watch Series 11"},
                      "connectionProperties": {"pairingState": "paired"},
                      "deviceProperties": {"name": "Somebody's Watch", "osVersionNumber": watch_os}})
    write_devices(mac["devices"], found)


def ddi(mac, status=0, text="", preferred_text="", preferred=None):
    tmp = mac["log"].parent
    (tmp / "ddi_status").write_text(str(status))
    (tmp / "ddi.txt").write_text(text)
    (tmp / "preferred.txt").write_text(preferred_text)
    if preferred is not None:
        (tmp / "preferred.json").write_text(json.dumps(preferred))


def test_check_says_way_1_should_work_and_reads_the_watch_and_builds_nothing(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    result = run(mac, "--check")
    assert result.returncode == 0, result.stderr
    assert "iPhone   iPhone 17 Pro Max, iOS 27.2.1" in result.stdout
    assert "Watch    Apple Watch Series 11, watchOS 27.1" in result.stdout
    assert "Verdict  way 1 should work" in result.stdout
    assert "Somebody" not in result.stdout  # a Watch's name is often a person's
    log = calls(mac)
    assert any(c.startswith("xcrun devicectl list preferredDDI") for c in log)
    assert any(c.startswith(f"xcrun devicectl device info ddiServices --device {UDID}") for c in log)
    assert not any(c.startswith(("xcodebuild build", "xcodegen", "xcrun devicectl device install")) for c in log)


def test_no_usable_ddi_says_this_xcode_has_no_developer_services_and_names_way_1b(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED, preferred_text=NO_DDI_TEXT)
    out = run(mac, "--check").stdout
    assert "Verdict  this Xcode has no developer services for this iOS (Xcode 26.5, iPhone on iOS 27.2.1)." in out
    assert "./resideload.sh --way-1b" in out and "way 1 should work" not in out


def test_the_ddi_json_alone_can_say_it_is_unusable(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, preferred={"result": {"platforms": [{"ddiMetadata": {"platform": "iOS", "isUsable": False}}]}})
    assert "has no developer services for this iOS" in run(mac, "--check").stdout


def test_an_unreadable_answer_is_called_not_read_never_a_yes(mac):
    devices_with_versions(mac)
    ddi(mac, status=3, text="something else went wrong")
    out = run(mac, "--check").stdout
    assert "Verdict  not read whether this Xcode has developer services for this iOS" in out
    assert "should work" not in out and "no developer services" not in out


def test_a_watch_xcode_does_not_see_is_said_with_its_version_not_read(mac):
    devices_with_versions(mac, watch_os=None)
    ddi(mac, status=0)
    assert "Watch    not seen by Xcode: its watchOS version not read" in run(mac, "--check").stdout


def test_a_normal_run_prints_the_verdict_before_it_builds(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    result = run(mac)
    out = result.stdout
    assert out.index("Verdict  this Xcode has no developer services") < out.index("Building Amika")


def test_way_1b_dry_run_builds_for_any_iphone_and_never_uses_xcodes_installer(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    result = run(mac, "--way-1b", "--dry-run")
    assert result.returncode == 0, result.stderr
    assert "-destination generic/platform=iOS" in result.stdout and "-allowProvisioningDeviceRegistration" in result.stdout
    assert "devicectl device install" not in result.stdout
    assert not any(c.startswith("xcodebuild build") for c in calls(mac))


def with_profile_devices(mac, udids):
    profile = mac["log"].parent / "profile.plist"
    data = plistlib.loads(profile.read_bytes())
    data["ProvisionedDevices"] = udids
    profile.write_bytes(plistlib.dumps(data))


def test_way_1b_makes_the_ipa_checks_the_profile_and_installs_with_pymobiledevice3(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    fake(mac["bin"], "pymobiledevice3", f'echo "pymobiledevice3 $*" >> "{mac["log"]}"')
    result = run(mac, "--way-1b")
    assert result.returncode == 0, result.stdout + result.stderr
    ipa = mac["root"] / "build/Amika.ipa"
    names = zipfile.ZipFile(ipa).namelist()
    assert "Payload/Amika.app/Watch/Amika.app/embedded.mobileprovision" in names
    assert "Profile  lists this iPhone" in result.stdout and "Profile  lists this Watch" in result.stdout
    log = calls(mac)
    assert f"pymobiledevice3 apps install --udid {UDID} {ipa}" in log
    build = next(c for c in log if c.startswith("xcodebuild build"))
    assert "-destination generic/platform=iOS" in build and f"id={UDID}" not in build
    assert not any(c.startswith("xcrun devicectl device install") for c in log)
    assert "Watch app expires:" in result.stdout


def test_way_1b_says_when_the_profile_lacks_the_watch(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID])
    fake(mac["bin"], "pymobiledevice3", "exit 0")
    result = run(mac, "--way-1b")
    assert "The signing profile does not list this Watch" in result.stderr
    assert "Profile  lists this iPhone" in result.stdout


def test_way_1b_falls_back_to_ideviceinstaller_then_to_apple_configurator(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    fake(mac["bin"], "ideviceinstaller", f'echo "ideviceinstaller $*" >> "{mac["log"]}"')
    run(mac, "--way-1b")
    assert any(c.startswith(f"ideviceinstaller -u {UDID} -i ") and c.endswith("Amika.ipa") for c in calls(mac))
    (mac["bin"] / "ideviceinstaller").unlink()
    path = os.pathsep.join(p for p in mac["env"]["PATH"].split(os.pathsep)
                           if not (Path(p) / "pymobiledevice3").exists() and not (Path(p) / "ideviceinstaller").exists())
    result = run(mac, "--way-1b", PATH=path)
    assert result.returncode == 0, result.stderr
    assert "Apple Configurator" in result.stdout and "Amika.ipa is ready" in result.stdout


def test_way_1b_failure_is_named_with_the_next_step(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    fake(mac["bin"], "pymobiledevice3", "echo 'ERROR: ApplicationVerificationFailed' >&2; exit 1")
    result = run(mac, "--way-1b")
    assert result.returncode == 1
    assert "Way 1b stopped at: pymobiledevice3 apps install" in result.stderr and "way 3" in result.stderr


# ------------------------------------------------------------------ the agent picks its way (--auto-way)
def test_auto_way_takes_way_1_when_the_verdict_says_it_should_work_and_logs_it(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID, WATCH])
    result = run(mac, "--auto-way")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Way      1 (chosen: way 1 should work)" in result.stdout
    assert any(c.startswith(f"xcrun devicectl device install app --device {UDID}") for c in calls(mac))
    assert not (mac["root"] / "build/Amika.ipa").exists()


def test_auto_way_takes_way_1b_when_this_xcode_has_no_developer_services(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED, preferred_text=NO_DDI_TEXT)
    with_profile_devices(mac, [UDID, WATCH])
    fake(mac["bin"], "pymobiledevice3", f'echo "pymobiledevice3 $*" >> "{mac["log"]}"')
    result = run(mac, "--auto-way")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Way      1b (chosen: this Xcode has no developer services for this iOS)" in result.stdout
    log = calls(mac)
    assert any(c.startswith(f"pymobiledevice3 apps install --udid {UDID}") for c in log)
    assert not any(c.startswith("xcrun devicectl device install") for c in log)
    assert "-destination generic/platform=iOS" in next(c for c in log if c.startswith("xcodebuild build"))


def test_auto_way_tries_way_1_when_the_verdict_was_not_read(mac):
    devices_with_versions(mac)
    ddi(mac, status=3, text="something else went wrong")
    result = run(mac, "--auto-way")
    assert "Way      1 (chosen: the verdict was not read, so way 1 is tried)" in result.stdout
    assert any(c.startswith("xcrun devicectl device install app") for c in calls(mac))


def test_auto_way_1b_without_an_installer_is_a_problem_in_the_log_not_a_silent_success(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    result = run(mac, "--auto-way")
    assert result.returncode == 1
    assert "Amika.ipa is ready" in result.stdout and "has no installer to put it on the iPhone" in result.stderr


def test_the_way_is_said_on_every_run(mac):
    assert "Way      1 (the default)" in run(mac, "--dry-run").stdout
    assert "Way      1b (asked for)" in run(mac, "--way-1b", "--dry-run").stdout


def test_help_prints_the_whole_header_and_no_code(mac):
    out = run(mac, "--help").stdout
    assert "--auto-way" in out and "Settings and the Bridge key survive" in out and "set -eu" not in out


# ------------------------------------------------------------------ install week: find and install (docs/briefs/install-week.md)
def test_an_unsupported_iphone_still_gets_way_1b_to_its_udid(mac):
    # (a) Xcode that cannot serve the iOS lists the phone as pairingState "unsupported" (tunnel often unavailable).
    devices_with_versions(mac)
    found = json.loads(mac["devices"].read_text())
    found["result"]["devices"][0]["connectionProperties"] = {"pairingState": "unsupported", "tunnelState": "unavailable"}
    mac["devices"].write_text(json.dumps(found))
    with_profile_devices(mac, [UDID, WATCH])
    fake(mac["bin"], "pymobiledevice3", f'echo "pymobiledevice3 $*" >> "{mac["log"]}"')
    result = run(mac, "--way-1b")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "No iPhone found" not in result.stderr
    assert 'Xcode lists it as "unsupported"' in result.stdout
    assert f"pymobiledevice3 apps install --udid {UDID} {mac['root'] / 'build/Amika.ipa'}" in calls(mac)
    check = run(mac, "--check").stdout
    assert "Verdict  this Xcode has no developer services for this iOS" in check and "unsupported" in check
    (mac["home"] / "Library/Application Support/AmikaResideload/installed-until").unlink()  # the run above recorded it
    auto = run(mac, "--auto-way").stdout
    assert "Way      1b (chosen: this Xcode has no developer services for this iOS)" in auto


def test_an_unpaired_iphone_is_still_not_found(mac):
    write_devices(mac["devices"], [phone(paired="unpaired")])
    result = run(mac, "--way-1b")
    assert result.returncode == 1 and "No iPhone found" in result.stderr


def module_installer(mac):
    """A pymobiledevice3 that is importable (pip install --user) but has no command on PATH."""
    site = mac["log"].parent / "site"
    (site / "pymobiledevice3").mkdir(parents=True)
    (site / "pymobiledevice3/__init__.py").write_text("")
    (site / "pymobiledevice3/__main__.py").write_text(
        f"import sys\nopen({str(mac['log'])!r}, 'a').write('python3 -m pymobiledevice3 ' + ' '.join(sys.argv[1:]) + '\\n')\n")
    return str(site)


def test_the_installer_is_found_as_a_module_when_its_command_is_not_on_path(mac):
    # (b) `pip install --user` puts the command in ~/Library/Python/3.x/bin, not on PATH; the module still imports.
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    result = run(mac, "--way-1b", PYTHONPATH=module_installer(mac))
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"python3 -m pymobiledevice3 apps install --udid {UDID} {mac['root'] / 'build/Amika.ipa'}" in calls(mac)
    assert "Apple Configurator" not in result.stdout


def test_the_installer_is_found_in_the_user_python_bin_folder(mac):
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED)
    with_profile_devices(mac, [UDID, WATCH])
    user_bin = mac["home"] / "Library/Python/3.9/bin"
    user_bin.mkdir(parents=True)
    fake(user_bin, "pymobiledevice3", f'echo "user-bin pymobiledevice3 $*" >> "{mac["log"]}"')
    result = run(mac, "--way-1b")
    assert result.returncode == 0, result.stdout + result.stderr
    assert any(c.startswith(f"user-bin pymobiledevice3 apps install --udid {UDID}") for c in calls(mac))


def test_check_names_the_ddis_update_step_before_way_1b(mac):
    # (c) a new iOS may need only a newer developer disk image: `devicectl manage ddis update` is tried first.
    devices_with_versions(mac)
    ddi(mac, status=1, text=NOT_MOUNTED, preferred_text=NO_DDI_TEXT)
    out = run(mac, "--check").stdout
    assert "xcrun devicectl manage ddis update" in out
    assert out.index("xcrun devicectl manage ddis update") < out.index("./resideload.sh --way-1b")
    ddi(mac, status=0)
    assert "ddis update" not in run(mac, "--check").stdout  # way 1 should work: no extra step


# ------------------------------------------------------------------ install week: the Watch
def test_way_1_with_a_profile_lacking_the_watch_exits_1_and_says_so(mac):
    # (d) way 1 now checks the Watch too; the iPhone app is still installed, the run ends with exit 1.
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID])
    result = run(mac)
    assert result.returncode == 1
    assert "The signing profile does not list this Watch" in result.stderr and "--register-watch" in result.stderr
    assert "Profile  lists this iPhone" in result.stdout
    assert any(c.startswith(f"xcrun devicectl device install app --device {UDID}") for c in calls(mac))
    assert "with 1 problem(s) above" in result.stdout


def test_way_1_with_both_in_the_profile_says_so_and_exits_0(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID, WATCH])
    result = run(mac)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Profile  lists this iPhone" in result.stdout and "Profile  lists this Watch" in result.stdout


def test_register_watch_runs_the_exact_registration_build(mac):
    # (e) the one-time step: build the Watch scheme with the Watch as destination and device registration on.
    devices_with_versions(mac)
    ddi(mac, status=0)
    result = run(mac, "--register-watch")
    assert result.returncode == 0, result.stdout + result.stderr
    derived = mac["root"] / "build/resideload"
    project = mac["root"] / "AmikaWatch.xcodeproj"
    assert (f"xcodebuild build -project {project} -scheme AmikaWatch -configuration Debug -destination id={WATCH} "
            f"-derivedDataPath {derived} -allowProvisioningUpdates -allowProvisioningDeviceRegistration "
            f"DEVELOPMENT_TEAM={TEAM} AMIKA_BUNDLE_PREFIX=com.example CODE_SIGN_STYLE=Automatic") in calls(mac)
    assert not any(c.startswith(("xcrun devicectl device install", "pymobiledevice3")) for c in calls(mac))
    assert "Profile  lists this Watch" in result.stdout  # it says what confirms it


def test_register_watch_without_a_watch_says_how_and_builds_nothing(mac):
    devices_with_versions(mac, watch_os=None)
    ddi(mac, status=0)
    result = run(mac, "--register-watch")
    assert result.returncode == 1 and "The Watch is not seen by Xcode" in result.stderr and "AMIKA_WATCH_ID" in result.stderr
    assert not any(c.startswith("xcodebuild build") for c in calls(mac))
    named = run(mac, "--register-watch", AMIKA_WATCH_ID="NAMED-WATCH")
    assert named.returncode == 0, named.stderr
    assert any("-scheme AmikaWatch" in c and "-destination id=NAMED-WATCH" in c for c in calls(mac))


def test_register_watch_refused_names_developer_mode(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    fake(mac["bin"], "xcodebuild", '[ "$1" = -version ] && { echo "Xcode 26.3"; exit 0; }; exit 70')
    result = run(mac, "--register-watch")
    assert result.returncode == 1
    assert "did not build for the Watch" in result.stderr and "Developer Mode on the Watch" in result.stderr


# ------------------------------------------------------------------ install week: renewal that survives a sleeping Mac
def test_the_agent_runs_daily_and_at_load_with_xcodegen_and_the_installer_on_its_path(mac):
    # (f) StartCalendarInterval fires on wake when the Mac slept through it (launchd.plist(5)); StartInterval 518400
    # was missed in sleep and restarted at each login. RunAtLoad covers a Mac that was off.
    tools = mac["log"].parent / "tools-bin"
    tools.mkdir()
    fake(tools, "xcodegen", "exit 0")
    (mac["bin"] / "xcodegen").unlink()
    user_bin = mac["home"] / "Library/Python/3.9/bin"
    user_bin.mkdir(parents=True)
    fake(user_bin, "pymobiledevice3", "exit 0")
    result = run(mac, "--install-agent", PATH=f"{tools}{os.pathsep}{mac['env']['PATH']}")
    assert result.returncode == 0, result.stdout + result.stderr
    data = plistlib.loads(agent_plist(mac).read_bytes())
    assert data["StartCalendarInterval"] == {"Hour": 12, "Minute": 17}
    assert data["RunAtLoad"] is True and "StartInterval" not in data
    path = data["EnvironmentVariables"]["PATH"].split(":")
    assert str(tools) in path and str(user_bin) in path
    assert path.index(str(tools)) < path.index("/usr/bin") and "/opt/homebrew/bin" in path
    assert len(path) == len(set(path))
    assert "every day" in result.stdout and "48 hours" in result.stdout
    assert "xcodegen is not found" not in result.stdout


def test_the_agent_says_when_xcodegen_is_missing(mac):
    (mac["bin"] / "xcodegen").unlink()
    path = os.pathsep.join(p for p in mac["env"]["PATH"].split(os.pathsep) if not (Path(p) / "xcodegen").exists()
                           or p == str(mac["bin"]))
    result = run(mac, "--install-agent", PATH=path)
    assert result.returncode == 0 and "xcodegen is not found" in result.stdout


def installed_until(mac, hours):
    state = mac["home"] / "Library/Application Support/AmikaResideload/installed-until"
    state.parent.mkdir(parents=True, exist_ok=True)
    state.write_text(str(int(datetime.now(timezone.utc).timestamp() + hours * 3600)) + "\n")
    return state


def test_auto_way_does_nothing_with_more_than_48_hours_left(mac):
    # (g) above 48 h: no device call, no build, exit 0, one line in the log.
    devices_with_versions(mac)
    ddi(mac, status=0)
    installed_until(mac, 72)
    result = run(mac, "--auto-way")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Renewal  not needed: the installed app has 7" in result.stdout  # 71 or 72 h
    assert calls(mac) == []


def test_auto_way_reinstalls_with_48_hours_or_less_and_records_the_new_expiry(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID, WATCH])
    state = installed_until(mac, 47)
    result = run(mac, "--auto-way")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Renewal  due: 4" in result.stdout  # 46 or 47 h left
    assert any(c.startswith(f"xcrun devicectl device install app --device {UDID}") for c in calls(mac))
    left = int(state.read_text()) - datetime.now(timezone.utc).timestamp()
    assert 6.9 * 86400 < left <= 7 * 86400  # the fresh 7-day profile
    mac["log"].unlink()
    assert "Renewal  not needed" in run(mac, "--auto-way").stdout and calls(mac) == []  # tomorrow's run: nothing


def test_auto_way_with_no_install_on_record_reinstalls(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID, WATCH])
    result = run(mac, "--auto-way")
    assert result.returncode == 0 and "Renewal  due: no install on record" in result.stdout


def test_a_run_with_problems_records_no_expiry_so_tomorrow_tries_again(mac):
    devices_with_versions(mac)
    ddi(mac, status=0)
    with_profile_devices(mac, [UDID])  # the Watch is missing
    assert run(mac, "--auto-way").returncode == 1
    assert not (mac["home"] / "Library/Application Support/AmikaResideload/installed-until").exists()


def test_a_plain_run_always_reinstalls_whatever_is_left(mac):
    installed_until(mac, 150)
    result = run(mac)
    assert result.returncode == 0 and "Renewal" not in result.stdout
    assert any(c.startswith("xcrun devicectl device install app") for c in calls(mac))


def test_the_agents_run_with_no_iphone_exits_1_before_any_build(mac):
    # RunAtLoad fires the agent at --install-agent, also on CI's macOS runner (no iPhone): it must start no build there.
    write_devices(mac["devices"], [])
    result = run(mac, "--auto-way")
    assert result.returncode == 1 and "No iPhone found" in result.stderr
    assert not any(c.startswith(("xcodebuild build", "xcodegen", "xcrun devicectl device install")) for c in calls(mac))
    assert "+ xcode" not in result.stdout
