"""install-amika.sh (repo root): run on Linux with fake Apple tools on PATH and a local HTTP server standing in for
GitHub. Made-up files only. The script on a real Mac, WatchBridge itself and anything on the iPhone or Watch: not
measured here. The macOS job runs --check and a dry run against a fake server (ci.yml / the lead's dispatch)."""
import hashlib
import http.server
import os
import plistlib
import re
import sys
import shutil
import subprocess
import threading
import zipfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "install-amika.sh"
pytestmark = pytest.mark.skipif(shutil.which("bash") is None or shutil.which("unzip") is None, reason="needs bash and unzip")

DMG = b"made-up WatchBridge disk image\n" * 100
VERSION = "0.1.8"


def fake(bin_dir, name, body):
    path = bin_dir / name
    path.write_text(f"#!/bin/sh\n{body}\n")
    path.chmod(0o755)


def make_ipa(path, watch=True, widgets=True, complication=True, bundle_id="com.example.amikawatch"):
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("Payload/Amika.app/Info.plist", plistlib.dumps({"CFBundleIdentifier": bundle_id}, fmt=plistlib.FMT_BINARY))
        if widgets:
            z.writestr("Payload/Amika.app/PlugIns/AmikaWidgets.appex/Info.plist", "<plist/>")
        if watch:
            z.writestr("Payload/Amika.app/Watch/AmikaWatch.app/Info.plist", "<plist/>")
            if complication:
                z.writestr("Payload/Amika.app/Watch/AmikaWatch.app/PlugIns/AmikaComplication.appex/Info.plist", "<plist/>")
    return path


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


@pytest.fixture
def mac(tmp_path):
    web = tmp_path / "web"
    (web / "wb" / f"v{VERSION}").mkdir(parents=True)
    (web / "wb" / f"v{VERSION}" / f"WatchBridge-{VERSION}-x86_64.dmg").write_bytes(DMG)
    handler = lambda *a, **k: Quiet(*a, directory=str(web), **k)  # noqa: E731
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    log = tmp_path / "calls.log"
    state = tmp_path / "state"
    state.mkdir()
    fake(bin_dir, "uname", 'if [ "$1" = -m ]; then cat "%s/arch" 2>/dev/null || echo x86_64; else echo Darwin; fi' % state)
    fake(bin_dir, "sw_vers", 'cat "%s/macos" 2>/dev/null || echo 15.6' % state)
    fake(bin_dir, "id", 'if [ "$1" = -u ]; then cat "%s/uid" 2>/dev/null || echo 501; else /usr/bin/id "$@"; fi' % state)
    if shutil.which("shasum") is None:
        fake(bin_dir, "shasum", 'shift 2; sha256sum "$@"')
    fake(bin_dir, "hdiutil", f'''echo "hdiutil $*" >> "{log}"
case "$1" in
  attach) while [ $# -gt 0 ]; do [ "$1" = -mountpoint ] && mp="$2"; shift; done
          mkdir -p "$mp/WatchBridge.app/Contents"
          printf '<dict>\\n<key>CFBundleShortVersionString</key>\\n<string>{VERSION}</string>\\n</dict>\\n' > "$mp/WatchBridge.app/Contents/Info.plist" ;;
  detach) rm -rf "$2" ;;
esac''')
    fake(bin_dir, "open", f'''echo "open $*" >> "{log}"
if [ -f "{state}/browser_zip" ]; then cp "{state}/browser_zip" "$HOME/Downloads/Amika-unsigned-ipa.zip"; fi
if [ -f "{state}/browser_name" ]; then
  d="$HOME/Downloads/$(cat "{state}/browser_name")"; mkdir -p "$(dirname "$d")"; cp "{state}/browser_file" "$d"
fi''')
    fake(bin_dir, "cp", f'''case "$*" in *WatchBridge.app.partial*) if [ -f "{state}/cp_fail" ]; then
  for a; do last="$a"; done; mkdir -p "$last/half"; echo "cp: disk full" >&2; exit 1; fi ;; esac
exec /bin/cp "$@"''')
    fake(bin_dir, "pbcopy", f'cat > "{state}/clipboard"')
    fake(bin_dir, "osascript", f'echo "osascript $*" >> "{log}"')
    fake(bin_dir, "launchctl", f'echo "launchctl $*" >> "{log}"')
    fake(bin_dir, "system_profiler", f'cat "{state}/usb" 2>/dev/null || true')
    fake(bin_dir, "gh", f'''echo "gh $*" >> "{log}"
[ -f "{state}/gh_ok" ] || exit 1
case "$1 $2" in
  "auth status") exit 0 ;;
  "api repos/Nubi305/Amika-Watch/actions/workflows/ipa.yml/runs"*) cat "{state}/gh_runs" ;;
  "api repos/Nubi305/Amika-Watch/actions/runs/"*) run=$(echo "$2" | sed 's|.*/runs/\\([0-9]*\\)/.*|\\1|'); cat "{state}/alive_$run" 2>/dev/null || true ;;
  "run download") while [ $# -gt 0 ]; do [ "$1" = -D ] && d="$2"; shift; done; mkdir -p "$d"; cp "{state}/gh_ipa" "$d/Amika-unsigned.ipa" ;;
esac''')
    # PlistBuddy stands in as plistlib: `PlistBuddy -c "Print :Key" file`.
    buddy = bin_dir / "PlistBuddy"
    buddy.write_text(f"#!{sys.executable}\nimport plistlib, sys\n"
                     "key = sys.argv[2].split(':', 1)[1]\n"
                     "try:\n    print(plistlib.load(open(sys.argv[3], 'rb'))[key])\n"
                     "except Exception:\n    sys.exit(1)\n")
    buddy.chmod(0o755)
    home = tmp_path / "home"
    (home / "Downloads").mkdir(parents=True)
    apps = tmp_path / "Applications"
    apps.mkdir()
    env = {**os.environ, "HOME": str(home), "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
           "AMIKA_TEST_BASE": f"http://127.0.0.1:{server.server_port}", "AMIKA_TEST_OS": "Darwin",
           "AMIKA_TEST_APPLICATIONS": str(apps), "AMIKA_TEST_WB_SHA": hashlib.sha256(DMG).hexdigest(),
           "AMIKA_TEST_WAIT": "600", "TMPDIR": str(tmp_path), "AMIKA_TEST_PLISTBUDDY": str(buddy)}
    yield {"env": env, "log": log, "state": state, "home": home, "apps": apps, "web": web, "tmp": tmp_path}
    server.shutdown()


def run(mac, *args, stdin=""):
    return subprocess.run(["bash", str(SCRIPT), *args], env=mac["env"], input=stdin, capture_output=True, text=True,
                          timeout=660)


def tree(path):
    return sorted(str(p.relative_to(path)) for p in path.rglob("*")) if path.exists() else []


def calls(mac):
    return mac["log"].read_text() if mac["log"].exists() else ""


# --- WatchBridge ----------------------------------------------------------------------------------------------------

def test_a_mac_without_watchbridge_gets_the_pinned_file_checked_mounted_copied_unmounted(mac):
    ipa = make_ipa(mac["tmp"] / "Amika-unsigned.ipa")
    r = run(mac, "--ipa", str(ipa), stdin="y\n")
    assert r.returncode == 0, r.stderr
    assert "Mac: macOS 15.6, Intel; WatchBridge's file for it: WatchBridge-0.1.8-x86_64.dmg." in r.stdout
    assert "third-party tool (MIT licence, version 0.1.8)" in r.stdout and "not notarized by Apple" in r.stdout
    assert "ad-hoc signed, with no developer identity" in r.stdout  # read by watchbridge-pin.yml's codesign, 47597902918
    assert "ad-hoc signed, with no developer identity" in (ROOT / "docs/QUICKSTART.md").read_text().replace("\n  ", " ")
    assert "checks the file is the same one we read on 2026-12-06 (SHA-256)" in r.stdout
    assert "System Settings > Privacy & Security > Open Anyway" in r.stdout
    assert "WatchBridge 0.1.8 installed in" in r.stdout and "(SHA-256 checked)" in r.stdout
    assert (mac["apps"] / "WatchBridge.app/Contents/Info.plist").exists()
    log = calls(mac)
    assert "hdiutil attach -nobrowse -readonly" in log and "hdiutil detach" in log
    assert not [p for p in mac["tmp"].iterdir() if p.name.startswith("amika-wb.")]  # the work folder is gone
    assert "xattr" not in SCRIPT.read_text()  # no quarantine attribute is touched


def test_apple_silicon_picks_the_arm64_file(mac):
    (mac["state"] / "arch").write_text("arm64\n")
    r = run(mac, "--check")
    assert "Apple silicon; WatchBridge's file for it: WatchBridge-0.1.8-arm64.dmg" in r.stdout


def test_a_wrong_sha256_refuses_and_leaves_nothing(mac):
    mac["env"]["AMIKA_TEST_WB_SHA"] = "0" * 64
    r = run(mac, "--yes", "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")))
    assert r.returncode == 1
    assert "not the pinned one" in r.stderr and "Nothing was installed" in r.stderr
    assert tree(mac["apps"]) == []
    assert "hdiutil" not in calls(mac)  # never mounted
    assert not [p for p in mac["tmp"].iterdir() if p.name.startswith("amika-wb.")]


def test_a_leftover_partial_copy_is_removed_not_copied_into(mac):
    leftover = mac["apps"] / "WatchBridge.app.partial/Contents"
    leftover.mkdir(parents=True)
    (leftover / "junk").write_text("from a copy that failed")
    r = run(mac, "--yes", "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")))
    assert r.returncode == 0, r.stderr
    assert tree(mac["apps"]) == ["WatchBridge.app", "WatchBridge.app/Contents", "WatchBridge.app/Contents/Info.plist"]


def test_a_failed_copy_detaches_the_image_and_leaves_nothing(mac):
    (mac["state"] / "cp_fail").write_text("")
    r = run(mac, "--yes", "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")))
    assert r.returncode != 0 and "disk full" in r.stderr
    log = calls(mac)
    assert "hdiutil attach" in log and log.index("hdiutil detach") > log.index("hdiutil attach")
    assert tree(mac["apps"]) == []
    assert not [p for p in mac["tmp"].iterdir() if p.name.startswith("amika-wb.")]


def test_an_account_that_cannot_write_applications_stops_before_the_download(mac):
    blocker = mac["tmp"] / "not-a-folder"
    blocker.write_text("")
    mac["env"]["AMIKA_TEST_APPLICATIONS"] = str(blocker / "Applications")  # never writable, even for root
    r = run(mac, "--yes", "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")))
    assert r.returncode == 1
    assert r.stderr.strip() == (f"This account can't add apps to {blocker}/Applications. Log in to an administrator "
                                "account on this Mac and paste the line again.")
    assert "hdiutil" not in calls(mac) and not [p for p in mac["tmp"].iterdir() if p.name.startswith("amika-wb.")]
    r = run(mac, "--check")
    assert r.returncode == 0 and "run from an administrator account" in r.stdout


def test_help_works_from_the_pasted_line_too(mac):
    from_file = run(mac, "--help")
    pasted = subprocess.run(["bash", "-c", f'bash <(cat "{SCRIPT}") --help'], env=mac["env"], capture_output=True,
                            text=True, timeout=600)
    piped = subprocess.run(["bash", "-s", "--", "--help"], input=SCRIPT.read_text(), env=mac["env"],
                           capture_output=True, text=True, timeout=600)
    for r in (from_file, pasted, piped):
        assert r.returncode == 0 and "--check" in r.stdout and "--mac-brain-only" in r.stdout, r.stderr


def test_saying_no_installs_nothing(mac):
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")), stdin="n\n")
    assert r.returncode == 1 and "Not installed" in r.stderr
    assert tree(mac["apps"]) == []


def test_the_pins_are_set_and_the_real_urls_are_githubs_release_files():
    text = SCRIPT.read_text()
    for name in ("WB_SHA_X86_64", "WB_SHA_ARM64"):
        pin = re.search(rf'^{name}="([0-9a-f]*)"$', text, re.M)
        assert pin and len(pin.group(1)) == 64, f"{name} must be a SHA-256 (empty pin)"
    assert re.search(r'^WB_VERSION="\d+\.\d+\.\d+"$', text, re.M)
    for name in ("WB_SIZE_X86_64", "WB_SIZE_ARM64"):
        assert int(re.search(rf"^{name}=(\d+)$", text, re.M).group(1)) > 1_000_000
    assert re.search(r'^WB_READ_ON="\d{4}-\d{2}-\d{2}"$', text, re.M)
    assert 'WB_BASE="https://github.com/AdminZachary/WatchBridge/releases/download"' in text
    # Every curl outside the test hook is https-only.
    assert text.count("curl -fsSL $SAFE") == 3 and 'SAFE="--proto =https --tlsv1.2"' in text


# --- runs again, --check, sudo --------------------------------------------------------------------------------------

def test_a_second_run_changes_nothing(mac):
    ipa = make_ipa(mac["tmp"] / "a.ipa")
    assert run(mac, "--yes", "--ipa", str(ipa)).returncode == 0
    before = tree(mac["apps"])
    mac["log"].write_text("")
    r = run(mac, "--ipa", str(ipa))  # no --yes: it must not ask again
    assert r.returncode == 0, r.stderr
    assert "WatchBridge: in" in r.stdout and "version 0.1.8; this script pins 0.1.8" in r.stdout
    assert tree(mac["apps"]) == before and "hdiutil" not in calls(mac)


def test_check_writes_nothing(mac):
    (mac["state"] / "gh_ok").write_text("")
    (mac["state"] / "gh_runs").write_text("300\n")
    (mac["state"] / "alive_300").write_text("9\n")
    home_before, apps_before = tree(mac["home"]), tree(mac["apps"])
    r = run(mac, "--check")
    assert r.returncode == 0, r.stderr
    assert "WatchBridge: not installed" in r.stdout
    assert "The app: from gh: run 300 would be downloaded." in r.stdout
    assert "iPhone: not on USB" in r.stdout and "Nothing was changed (--check)." in r.stdout
    assert tree(mac["home"]) == home_before and tree(mac["apps"]) == apps_before
    assert "open " not in calls(mac) and "launchctl" not in calls(mac) and "run download" not in calls(mac)


def test_sudo_is_refused(mac):
    (mac["state"] / "uid").write_text("0\n")
    r = run(mac, "--check")
    assert r.returncode == 1 and "not with sudo" in r.stderr


def test_not_a_mac_is_refused(mac):
    mac["env"]["AMIKA_TEST_OS"] = "Linux"
    r = run(mac, "--check")
    assert r.returncode == 1 and "This is for a Mac" in r.stderr


def test_macos_10_is_refused(mac):
    (mac["state"] / "macos").write_text("10.15.7\n")
    r = run(mac, "--check")
    assert r.returncode == 1 and "needs macOS 11 or newer" in r.stderr


# --- where the .ipa comes from, in order ----------------------------------------------------------------------------

def installed(mac):
    (mac["apps"] / "WatchBridge.app/Contents").mkdir(parents=True)


def test_ipa_option_comes_first_even_with_gh(mac):
    installed(mac)
    (mac["state"] / "gh_ok").write_text("")
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "mine.ipa")))
    assert r.returncode == 0, r.stderr
    assert "from the file you gave (--ipa)" in r.stdout and "gh " not in calls(mac)


def test_gh_takes_the_newest_green_run_whose_build_has_not_expired(mac):
    installed(mac)
    (mac["state"] / "gh_ok").write_text("")
    (mac["state"] / "gh_runs").write_text("500\n400\n")
    (mac["state"] / "alive_400").write_text("77\n")  # 500's artifact expired
    make_ipa(mac["state"] / "gh_ipa")
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert "from the newest green build, run 400, with gh" in r.stdout
    assert "branch=claude/epic-brown-wgr4lg" in calls(mac)
    assert (mac["home"] / "Library/Application Support/Amika/ipa/run-400/Amika-unsigned.ipa").exists()
    mac["log"].write_text("")
    r = run(mac)
    assert "run 400 (already downloaded)" in r.stdout and "run download" not in calls(mac)


def test_only_the_build_in_use_is_kept(mac):
    installed(mac)
    ipa_dir = mac["home"] / "Library/Application Support/Amika/ipa"
    for old in ("run-100", "run-200.partial", "public", "browser"):
        (ipa_dir / old).mkdir(parents=True)
        (ipa_dir / old / "Amika-unsigned.ipa").write_text("old")
    outside = mac["home"] / "Library/Application Support/Amika/last-install"
    outside.write_text("1\n")
    (mac["state"] / "gh_ok").write_text("")
    (mac["state"] / "gh_runs").write_text("300\n")
    (mac["state"] / "alive_300").write_text("9\n")
    make_ipa(mac["state"] / "gh_ipa")
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert "Removed 4 older build(s)" in r.stdout
    assert sorted(p.name for p in ipa_dir.iterdir()) == ["run-300"] and outside.exists()


def test_a_build_given_with_ipa_leaves_the_kept_builds_alone(mac):
    installed(mac)
    ipa_dir = mac["home"] / "Library/Application Support/Amika/ipa"
    (ipa_dir / "run-100").mkdir(parents=True)
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "a.ipa")))
    assert r.returncode == 0 and "Removed" not in r.stdout and (ipa_dir / "run-100").is_dir()


def test_without_gh_the_public_download_is_used_and_checked(mac):
    installed(mac)
    rel = mac["web"] / "gh/Nubi305/Amika-Watch/releases/download/amika-latest"
    rel.mkdir(parents=True)
    ipa = make_ipa(rel / "Amika-unsigned.ipa")
    (rel / "Amika-unsigned.ipa.sha256").write_text(hashlib.sha256(ipa.read_bytes()).hexdigest() + "  Amika-unsigned.ipa\n")
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert "from the public download (SHA-256 checked)" in r.stdout
    (rel / "Amika-unsigned.ipa.sha256").write_text("1" * 64 + "  Amika-unsigned.ipa\n")
    r = run(mac)
    assert r.returncode == 1 and "does not match its published SHA-256" in r.stderr
    assert not (mac["home"] / "Library/Application Support/Amika/ipa/public/Amika-unsigned.ipa.partial").exists()


def test_else_the_browser_and_the_zip_in_downloads(mac):
    installed(mac)
    with zipfile.ZipFile(mac["state"] / "browser_zip", "w") as z:
        z.write(make_ipa(mac["tmp"] / "Amika-unsigned.ipa"), "Amika-unsigned.ipa")
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert "from your browser download" in r.stdout and "needs your GitHub login" in r.stdout
    assert "open http://127.0.0.1" in calls(mac) and "actions/workflows/ipa.yml" in calls(mac)


# Waits for something that comes are bounded at 600 s and end when it comes (F-ci-113). Only a test of nothing coming
# shortens the wait, since that test waits it out whole.
NOTHING_COMES = "4"


def test_the_browser_wait_ends_with_a_plain_line(mac):
    installed(mac)
    mac["env"]["AMIKA_TEST_WAIT"] = NOTHING_COMES
    r = run(mac)
    assert r.returncode == 1 and "No new Amika-unsigned-ipa.zip or Amika-unsigned.ipa arrived in Downloads" in r.stderr


def browser_drops(mac, name, data):
    (mac["state"] / "browser_name").write_text(name)
    (mac["state"] / "browser_file").write_bytes(data)


def zipped_ipa(mac):
    path = mac["tmp"] / "artifact.zip"
    with zipfile.ZipFile(path, "w") as z:
        z.write(make_ipa(mac["tmp"] / "Amika-unsigned.ipa"), "Amika-unsigned.ipa")
    return path.read_bytes()


@pytest.mark.parametrize("name,kind", [
    ("Amika-unsigned-ipa (1).zip", "zip"),       # a second download next to an older zip
    ("Amika-unsigned-ipa-2.zip", "zip"),
    ("Amika-unsigned.ipa", "ipa"),               # Safari unzipped it and binned the zip
    ("Amika-unsigned 2.ipa", "ipa"),
    ("Amika-unsigned-ipa/Amika-unsigned.ipa", "ipa"),  # unzipped into a folder
])
def test_the_browser_takes_the_first_new_download_in_any_of_its_forms(mac, name, kind):
    installed(mac)
    downloads = mac["home"] / "Downloads"
    old = make_ipa(mac["tmp"] / "old.ipa", watch=False)  # an older, broken build: must not be taken
    shutil.copy(old, downloads / "Amika-unsigned-ipa.zip")
    if name != "Amika-unsigned.ipa":
        shutil.copy(old, downloads / "Amika-unsigned.ipa")
    os.utime(downloads / "Amika-unsigned-ipa.zip", (4_000_000_000, 4_000_000_000))  # "newer" by date: still old
    data = zipped_ipa(mac) if kind == "zip" else make_ipa(mac["tmp"] / "new.ipa").read_bytes()
    browser_drops(mac, name, data)
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert f"Found in Downloads: {name}" in r.stdout and "from your browser download" in r.stdout
    assert "it holds the iPhone app, the Watch app" in r.stdout
    assert not (mac["home"] / "Library/Application Support/Amika/.downloads-before").exists()


def test_an_old_download_alone_is_not_taken(mac):
    installed(mac)
    mac["env"]["AMIKA_TEST_WAIT"] = NOTHING_COMES
    shutil.copy(make_ipa(mac["tmp"] / "a.ipa"), mac["home"] / "Downloads/Amika-unsigned.ipa")
    r = run(mac)
    assert r.returncode == 1 and "No new" in r.stderr


@pytest.mark.parametrize("missing,line", [({"watch": False}, "no Watch app"), ({"widgets": False}, "no iPhone widgets"),
                                          ({"complication": False}, "no complication")])
def test_an_ipa_without_a_part_is_rejected(mac, missing, line):
    installed(mac)
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "bad.ipa", **missing)))
    assert r.returncode == 1 and line in r.stdout and "not a whole Amika build" in r.stderr
    assert "open " not in calls(mac)


# --- devices, hand-over ---------------------------------------------------------------------------------------------

def test_hand_over_opens_watchbridge_shows_the_ipa_and_prints_four_actions(mac):
    installed(mac)
    (mac["state"] / "usb").write_text("USB:\n    iPhone:\n      Product ID: 0x12a8\n")
    ipa = make_ipa(mac["tmp"] / "a.ipa")
    r = run(mac, "--ipa", str(ipa))
    assert r.returncode == 0, r.stderr
    assert "iPhone: on USB." in r.stdout
    assert f"open {mac['apps']}/WatchBridge.app" in calls(mac) and f"open -R {ipa}" in calls(mac)
    steps = [l for l in r.stdout.splitlines() if re.match(r"  \d\. ", l)]
    assert len(steps) == 4 and "spare Apple ID" in steps[0] and steps[3].startswith("  4. Open Amika on the iPhone")
    assert "Cmd-Shift-G" in steps[1] and (mac["state"] / "clipboard").read_text() == str(ipa)
    assert "turn on Developer Mode when asked, then" in steps[2] and steps[2].endswith("> Trust.")
    assert (mac["home"] / "Library/Application Support/Amika/last-install").read_text().strip().isdigit()
    lines = r.stdout.rstrip().splitlines()
    assert lines[-2].endswith("run again with --mac-brain.")
    assert lines[-1] == ("Step by step: https://github.com/Nubi305/Amika-Watch/blob/claude/epic-brown-wgr4lg/"
                         "docs/QUICKSTART.md")
    assert r.stdout.count("QUICKSTART.md") == 1


def test_the_quickstart_address_is_a_file_in_this_repo():
    text = SCRIPT.read_text()
    assert 'QUICKSTART_URL="https://github.com/$REPO/blob/$AMIKA_BRANCH/docs/QUICKSTART.md"' in text
    assert (ROOT / "docs/QUICKSTART.md").exists()


def test_the_test_switch_opens_nothing_and_says_what_it_would_open(mac):
    installed(mac)
    mac["env"]["AMIKA_TEST_NO_OPEN"] = "1"
    ipa = make_ipa(mac["tmp"] / "a.ipa")
    r = run(mac, "--ipa", str(ipa))
    assert r.returncode == 0, r.stderr
    assert "open " not in calls(mac)
    assert f"(test) would open: {mac['apps']}/WatchBridge.app" in r.stdout
    assert f"(test) would open: -R {ipa}" in r.stdout
    # Every `open` goes through show(), but the reminder's own (it runs later, from launchd, never in a test).
    commands = [l.strip() for l in SCRIPT.read_text().splitlines()
                if re.search(r'(^|[;&|]\s*|\bthen\s+|\belse\s+)open\s', l.strip()) and not l.strip().startswith("#")]
    assert commands == ['if [ "${AMIKA_TEST_NO_OPEN:-}" = 1 ]; then say "(test) would open: $*"; else open "$@" || true; fi',
                        "open -a WatchBridge || true"], commands


# --- the reminder ---------------------------------------------------------------------------------------------------

def test_remind_writes_the_agent_loads_it_once_and_no_remind_removes_it(mac):
    installed(mac)
    ipa = str(make_ipa(mac["tmp"] / "a.ipa"))
    r = run(mac, "--ipa", ipa, "--remind")
    assert r.returncode == 0, r.stderr
    plist = mac["home"] / "Library/LaunchAgents/com.amika.install-reminder.plist"
    text = plist.read_text()
    assert "<key>RunAtLoad</key><true/>" in text and "StartCalendarInterval" in text
    import plistlib
    loaded = plistlib.loads(plist.read_bytes())
    assert loaded["Label"] == "com.amika.install-reminder"
    tick = Path(loaded["ProgramArguments"][1])
    assert tick.name == "remind.sh" and "-ge 5" in tick.read_text()
    assert "launchctl load" in calls(mac)
    mac["log"].write_text("")
    r = run(mac, "--ipa", ipa, "--remind")
    assert "Reminder already in place" in r.stdout and "launchctl load" not in calls(mac)
    # The reminder itself: quiet before 5 days, then a notification and WatchBridge.
    support = mac["home"] / "Library/Application Support/Amika"
    subprocess.run(["bash", str(tick)], env=mac["env"], check=True)
    assert "osascript" not in calls(mac)
    (support / "last-install").write_text("1\n")
    subprocess.run(["bash", str(tick)], env=mac["env"], check=True)
    assert "osascript" in calls(mac) and "open -a WatchBridge" in calls(mac)
    # A newer install recorded since: quiet again.
    mac["log"].write_text("")
    run(mac, "--ipa", ipa)
    subprocess.run(["bash", str(tick)], env=mac["env"], check=True)
    assert "osascript" not in calls(mac)
    r = run(mac, "--no-remind")
    assert r.returncode == 0 and "Reminder removed." in r.stdout
    assert not plist.exists() and not tick.exists()
    assert "No reminder to remove." in run(mac, "--no-remind").stdout


# --- the Mac brain --------------------------------------------------------------------------------------------------

def test_mac_brain_runs_setup_mac_from_the_clone(mac, tmp_path):
    installed(mac)
    clone = tmp_path / "clone"
    clone.mkdir()
    shutil.copy(SCRIPT, clone / "install-amika.sh")
    (clone / "setup-mac.sh").write_text(f'#!/bin/sh\necho "setup-mac ran in $PWD" >> "{mac["log"]}"\necho "Pairing code: 123456"\n')
    (clone / "setup-mac.sh").chmod(0o755)
    r = subprocess.run(["bash", str(clone / "install-amika.sh"), "--ipa", str(make_ipa(tmp_path / "a.ipa")), "--mac-brain"],
                       env=mac["env"], capture_output=True, text=True, timeout=600)
    assert r.returncode == 0, r.stderr
    assert f"setup-mac ran in {clone}" in calls(mac)
    assert r.stdout.rstrip().splitlines()[-1] == "Pairing code: 123456"


def test_mac_brain_only_skips_watchbridge_and_the_app(mac, tmp_path):
    clone = tmp_path / "clone2"
    clone.mkdir()
    shutil.copy(SCRIPT, clone / "install-amika.sh")
    (clone / "setup-mac.sh").write_text('#!/bin/sh\necho "Pairing code: 654321"\n')
    (clone / "setup-mac.sh").chmod(0o755)
    r = subprocess.run(["bash", str(clone / "install-amika.sh"), "--mac-brain-only"], env=mac["env"],
                       capture_output=True, text=True, timeout=600)
    assert r.returncode == 0, r.stderr
    assert r.stdout.strip().splitlines()[-1] == "Pairing code: 654321"
    assert "WatchBridge" not in r.stdout and tree(mac["apps"]) == [] and calls(mac) == ""


def test_the_apps_add_my_mac_line_is_the_scripts_own():
    text = SCRIPT.read_text()
    branch = re.search(r'^AMIKA_BRANCH="([^"]+)"$', text, re.M).group(1)
    line = f"bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/{branch}/install-amika.sh) --mac-brain-only"
    assert "--mac-brain-only) BRAIN=only" in text
    swift = ROOT / "AmikaCore/Sources/AmikaCore/SetupStatus.swift"
    if swift.exists() and "MacSetupCommand" in swift.read_text():
        assert line in swift.read_text()  # easy-setup's constant (AmikaCore MacSetupCommand.line)


# --- the script itself ----------------------------------------------------------------------------------------------

@pytest.mark.skipif(shutil.which("shellcheck") is None, reason="shellcheck not installed (CI installs it)")
def test_shellcheck():
    r = subprocess.run(["shellcheck", "-s", "bash", str(SCRIPT)], capture_output=True, text=True)
    assert r.returncode == 0, r.stdout


def test_no_bash_4_syntax():
    code = "\n".join(l for l in SCRIPT.read_text().splitlines() if not l.lstrip().startswith("#"))
    for pattern in (r"declare -A", r"local -A", r"\$\{\w+,,\}", r"\$\{\w+\^\^\}", r"\bmapfile\b", r"\breadarray\b",
                    r"&>>", r"\|&", r"\bcoproc\b", r"local -n", r"declare -n", r"\$\{\w+@[QEPAa]\}", r"wait -n",
                    r"\bdeclare\b", r"\blocal\b"):
        assert not re.search(pattern, code), pattern
    assert SCRIPT.read_text().startswith("#!/bin/bash\n")


def test_it_stores_and_sends_nothing_of_the_users():
    text = SCRIPT.read_text()
    assert "password" not in text.lower().replace("its password never pass", "")
    for forbidden in ("security add", "keychain", "curl -X POST", "--data", "-d @", "defaults write"):
        assert forbidden not in text


def test_the_pasted_line_and_branch_match_the_quickstart():
    text = SCRIPT.read_text()
    branch = re.search(r'^AMIKA_BRANCH="([^"]+)"$', text, re.M).group(1)
    line = f"bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/{branch}/install-amika.sh)"
    assert line in text
    quick = (ROOT / "docs/QUICKSTART.md").read_text()
    assert line in quick
    assert re.search(r'^HANDOVER="(.+)"$', text, re.M).group(1) in quick


def test_the_pin_workflow_is_dispatch_only_reads_the_scripts_pins_and_never_launches():
    import yaml
    path = ROOT / ".github/workflows/watchbridge-pin.yml"
    data = yaml.safe_load(path.read_text())
    on = data[True] if True in data else data["on"]
    assert set(on) == {"workflow_dispatch"} and data["permissions"] == {"contents": "read"}
    run = data["jobs"]["pin"]["steps"][1]["run"]
    for name in ("WB_VERSION", "WB_SHA_$up", "WB_SIZE_$up"):
        assert f"pin {name}" in run or f'pin "{name}"' in run
    assert "hdiutil attach -nobrowse -readonly" in run and "hdiutil detach" in run
    assert "io.github.adminzachary.watchbridge" in run
    for launch in ("open ", "/Contents/MacOS/"):
        assert launch not in run
    # Its pin reader understands the script's lines.
    text = SCRIPT.read_text()
    for name in ("WB_VERSION", "WB_SHA_X86_64", "WB_SHA_ARM64", "WB_SIZE_X86_64", "WB_SIZE_ARM64"):
        out = subprocess.run(["sh", "-c", f'pin() {{ sed -n "s/^$1=\\"\\{{0,1\\}}\\([^\\"]*\\)\\"\\{{0,1\\}}$/\\1/p" "$2"; }}; pin {name} "{SCRIPT}"'],
                             capture_output=True, text=True).stdout.strip()
        assert out and out in text, name


def test_the_macos_check_script_runs_the_macs_own_bash_and_passes_shellcheck():
    check = ROOT / ".github/scripts/install_amika_macos_check.sh"
    text = check.read_text()
    assert text.count('/bin/bash "$S"') >= 5 and "hdiutil create" in text
    if shutil.which("shellcheck"):
        assert subprocess.run(["shellcheck", "-s", "bash", str(check)]).returncode == 0


# --- the bundle prefix ----------------------------------------------------------------------------------------------

def test_the_bundle_id_is_read_and_shown(mac):
    installed(mac)
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "a.ipa", bundle_id="com.amika26698.amikawatch")))
    assert r.returncode == 0, r.stderr
    assert "(bundle ID com.amika26698.amikawatch)." in r.stdout


def placeholder_refused(r):
    return r.returncode == 1 and r.stderr.strip() == (
        "This build has the placeholder bundle ID com.yourname.amikawatch (it was built without a bundle prefix), "
        "so it can't install. Use a newer build, or ask for one.")


def test_a_placeholder_build_given_with_ipa_is_refused(mac):
    installed(mac)
    r = run(mac, "--ipa", str(make_ipa(mac["tmp"] / "a.ipa", bundle_id="com.yourname.amikawatch")))
    assert placeholder_refused(r), r.stderr
    assert "open " not in calls(mac) and not (mac["home"] / "Library/Application Support/Amika/last-install").exists()


def test_a_placeholder_build_from_gh_or_the_browser_is_refused(mac):
    installed(mac)
    (mac["state"] / "gh_ok").write_text("")
    (mac["state"] / "gh_runs").write_text("300\n")
    (mac["state"] / "alive_300").write_text("9\n")
    make_ipa(mac["state"] / "gh_ipa", bundle_id="com.yourname.amikawatch")
    assert placeholder_refused(run(mac))
    (mac["state"] / "gh_ok").unlink()
    browser_drops(mac, "Amika-unsigned.ipa", make_ipa(mac["tmp"] / "b.ipa", bundle_id="com.yourname.amikawatch").read_bytes())
    assert placeholder_refused(run(mac))


def test_an_unreadable_bundle_id_is_not_a_refusal(mac):
    installed(mac)
    ipa = mac["tmp"] / "a.ipa"
    make_ipa(ipa)
    files = {n: zipfile.ZipFile(ipa).read(n) for n in zipfile.ZipFile(ipa).namelist()}
    files["Payload/Amika.app/Info.plist"] = b"<plist/>"
    with zipfile.ZipFile(ipa, "w") as z:
        for n, d in files.items():
            z.writestr(n, d)
    r = run(mac, "--ipa", str(ipa))
    assert r.returncode == 0 and "bundle ID" not in r.stdout, r.stderr


def test_an_empty_downloads_folder_still_finds_the_new_download(mac):
    installed(mac)
    assert list((mac["home"] / "Downloads").iterdir()) == []
    browser_drops(mac, "Amika-unsigned-ipa.zip", zipped_ipa(mac))
    r = run(mac)
    assert r.returncode == 0, r.stderr
    assert "Found in Downloads: Amika-unsigned-ipa.zip" in r.stdout


def test_the_installer_and_check_ipa_name_the_same_placeholder():
    import check_ipa
    assert check_ipa.PLACEHOLDER_PREFIX == "com.yourname."
    assert "com.yourname.*)" in SCRIPT.read_text()
    assert "AMIKA_BUNDLE_PREFIX = com.yourname" in (ROOT / "Config/Base.xcconfig").read_text()


# --- docs/QUICKSTART.md for someone who has never used Terminal ---------------------------------------------------

def quickstart_steps():
    quick = (ROOT / "docs/QUICKSTART.md").read_text()
    body = quick.split("## The steps, in order\n", 1)[1].split("\n## ", 1)[0]
    return quick, re.findall(r"^(\d+)\. ", body, re.M)


def test_quickstart_opens_on_the_line_then_the_count_of_steps_by_hand():
    quick, steps = quickstart_steps()
    lines = quick.splitlines()
    assert lines[2] == "```bash" and lines[3].startswith("bash <(curl -fsSL ") and lines[4] == "```"
    count = re.search(r"\*\*From nothing installed to her first reply on your Watch: (\d+) steps by hand, once\*\*",
                      quick)
    assert count and int(count.group(1)) == len(steps)
    assert steps == [str(i) for i in range(1, len(steps) + 1)]


def test_quickstart_hands_over_to_the_apps_setup_in_one_step_and_keeps_the_mac_last():
    quick, steps = quickstart_steps()
    text = SCRIPT.read_text()
    handover = re.search(r'^HANDOVER="(.+)"$', text, re.M).group(1)
    body = quick.split("## The steps, in order\n", 1)[1].split("\n## ", 1)[0]
    assert sum(handover in line for line in body.splitlines()) == 1
    for app_step in ("Notifications", "Microphone", "licence", "2.5 GB", "pairing code"):
        assert app_step not in body  # the app's own setup says these; the page does not repeat them
    headings = re.findall(r"^## (.+)$", quick, re.M)
    assert headings[-1] == "Optional: her bigger brain on your Mac"
    assert "--mac-brain" not in quick.split("## Optional: her bigger brain on your Mac", 1)[0]


def test_quickstart_links_point_at_its_own_headings():
    quick = (ROOT / "docs/QUICKSTART.md").read_text()
    anchors = {re.sub(r"[^a-z0-9 -]", "", h.lower()).replace(" ", "-") for h in re.findall(r"^#+ (.+)$", quick, re.M)}
    for link in re.findall(r"\]\(#([^)]+)\)", quick):
        assert link in anchors, link
